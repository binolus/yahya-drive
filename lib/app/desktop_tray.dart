import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitType;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../core/platform/app_platform.dart';
import '../core/platform/file_manager.dart';
import '../features/backup/data/watched_folders.dart';
import '../features/drive/data/drive_session.dart';
import '../features/mount/data/drive_mount_controller.dart';
import '../features/transfers/data/transfer_queue.dart';
import '../infrastructure/database/tables.dart';
import '../infrastructure/storage/preferences.dart';
import 'router.dart';
import '../core/l10n/app_strings.dart';

/// Telegrive in a Mac's menu bar, Windows' notification area or a Linux
/// tray, while Keep running in the background is on. Closing the window
/// then hides it, and the app goes on syncing folders and finishing
/// transfers until Quit in the icon's menu, which also opens the window
/// and pauses or resumes folder sync. A Mac drops the app from the Dock
/// while its window is hidden, as a menu bar app does.
///
/// With it off there is no icon, and closing the window quits, closing
/// TDLib on the way out as quitting from the menu does.
final desktopTrayProvider = Provider<void>((ref) {
  if (!AppPlatform.isDesktop) return;
  final keepRunning = ref.watch(preferencesProvider.select((p) => p.keepRunning));
  final tray = DesktopTray._(ref, keepRunning: keepRunning);
  ref.onDispose(tray._stop);
  ref.listen<bool>(watchedFoldersProvider.select((s) => s.paused), (_, _) => unawaited(tray._setMenu()));
  ref.listen<bool>(driveSessionProvider.select((s) => s != null), (_, _) => unawaited(tray._setMenu()));
  ref.listen<MountState>(driveMountProvider, (_, _) {
    unawaited(tray._setMenu());
    unawaited(tray._setTooltip());
  });
  ref.listen<TrayTransferSnapshot>(
    transferQueueProvider.select(DesktopTray.transferSnapshot),
    (_, _) => unawaited(tray._setTooltip()),
  );
  unawaited(tray._start());
});

typedef TrayTransferSnapshot = ({int uploads, int downloads, int percent, int paused});

class DesktopTray with TrayListener, WindowListener {
  DesktopTray._(this._ref, {required this.keepRunning});

  final Ref _ref;
  final bool keepRunning;
  bool _iconUp = false;
  bool _stopped = false;

  /// Where the icon is among the app's assets: a black template a Mac tints
  /// to suit its menu bar, an .ico for Windows, a PNG for Linux.
  static String get _icon {
    if (Platform.isMacOS) return 'assets/brand/tray_template.png';
    if (Platform.isWindows) return 'assets/brand/tray.ico';
    return 'assets/brand/tray.png';
  }

  Future<void> _start() async {
    windowManager.addListener(this);
    // Closing is always held, so either way it goes through [onWindowClose].
    await windowManager.setPreventClose(true);
    if (!keepRunning || _stopped) return;
    trayManager.addListener(this);
    try {
      await trayManager.setIcon(_icon, isTemplate: Platform.isMacOS);
      _iconUp = true;
      await _setTooltip();
      await _setMenu();
    } catch (e) {
      // A Linux desktop without a tray: closing then quits, so the app
      // can't be left running out of reach.
      debugPrint('[Tray] $e');
      _iconUp = false;
    }
  }

  void _stop() {
    _stopped = true;
    windowManager.removeListener(this);
    trayManager.removeListener(this);
    if (_iconUp) unawaited(trayManager.destroy());
    _iconUp = false;
  }

  /// Compact transfer summary for equality-based tooltip updates.
  static TrayTransferSnapshot transferSnapshot(TransfersState state) {
    final active = state.active;
    var uploads = 0;
    var downloads = 0;
    for (final item in active) {
      if (item.kind == TransferKind.upload) {
        uploads++;
      } else {
        downloads++;
      }
    }
    final percent = active.isEmpty ? 0 : (state.activeProgress.clamp(0.0, 1.0) * 100).round();
    return (uploads: uploads, downloads: downloads, percent: percent, paused: state.pausedCount);
  }

  /// Tray tooltip text, kept well under Windows' 127-character `szTip` limit.
  static String tooltipFor(TrayTransferSnapshot snapshot, {String? mountedPlace}) {
    final total = snapshot.uploads + snapshot.downloads;
    if (total > 0) {
      if (snapshot.uploads > 0 && snapshot.downloads > 0) {
        return 'Yahya Drive · ${snapshot.uploads} up, ${snapshot.downloads} down (${snapshot.percent}%)';
      }
      if (snapshot.uploads > 0) {
        final noun = snapshot.uploads == 1 ? 'file' : 'files';
        return 'Yahya Drive · Uploading ${snapshot.uploads} $noun (${snapshot.percent}%)';
      }
      final noun = snapshot.downloads == 1 ? 'file' : 'files';
      return 'Yahya Drive · Downloading ${snapshot.downloads} $noun (${snapshot.percent}%)';
    }
    if (snapshot.paused > 0) {
      final noun = snapshot.paused == 1 ? 'transfer' : 'transfers';
      return 'Yahya Drive · ${snapshot.paused} $noun paused';
    }
    if (mountedPlace != null && mountedPlace.isNotEmpty) {
      return 'Yahya Drive · Mounted at $mountedPlace';
    }
    return 'Yahya Drive';
  }

  Future<void> _setTooltip() async {
    if (!_iconUp || _stopped || Platform.isLinux) return;
    final snapshot = transferSnapshot(_ref.read(transferQueueProvider));
    final place = _ref.read(driveMountProvider).place;
    await trayManager.setToolTip(tooltipFor(snapshot, mountedPlace: place));
  }

  Future<void> _setMenu() async {
    if (!_iconUp || _stopped) return;
    final paused = _ref.read(watchedFoldersProvider).paused;
    final signedIn = _ref.read(driveSessionProvider) != null;
    final mount = _ref.read(driveMountProvider);
    await trayManager.setContextMenu(
      Menu(
        items: [
          MenuItem(key: 'open', label: 'Open Yahya Drive'),
          if (signedIn) ...[
            MenuItem.separator(),
            if (mount.place case final place?)
              MenuItem(key: 'open_drive', label: 'Open Drive ($place)'),
            MenuItem(
              key: 'toggle_mount',
              label: mount.busy
                  ? (mount.mounted ? 'Unmounting Drive…' : 'Mounting Drive…')
                  : (mount.mounted ? 'Unmount Drive' : 'Mount Drive'),
              disabled: mount.busy,
            ),
          ],
          MenuItem.separator(),
          MenuItem(key: 'pause', label: paused ? 'Resume folder sync' : 'Pause folder sync'),
          MenuItem.separator(),
          MenuItem(key: 'quit', label: 'Quit Yahya Drive'),
        ],
      ),
    );
  }

  /// Brings the window back, with the app in the Dock again on a Mac.
  static Future<void> show() async {
    if (Platform.isMacOS) await windowManager.setSkipTaskbar(false);
    await windowManager.show();
    await windowManager.focus();
  }

  Future<void> _hide() async {
    await windowManager.hide();
    if (Platform.isMacOS) await windowManager.setSkipTaskbar(true);
  }

  static bool _quitting = false;

  /// Quits the way the system's own Quit does, so TDLib closes first.
  /// Hides the window and clears the tray icon immediately so closing feels
  /// instant while unmount and TDLib flush finish quietly in the background.
  static Future<void> quit() async {
    if (_quitting) return;
    _quitting = true;
    try {
      await windowManager.hide();
    } catch (_) {}
    try {
      await trayManager.destroy();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
    } catch (_) {}
    await ServicesBinding.instance.exitApplication(AppExitType.cancelable);
  }

  @override
  void onWindowClose() => unawaited(_closed());

  /// Hides the window, or quits. The first time, the person is asked which
  /// they want, since a window that closes without the app quitting
  /// surprises; their answer is kept, and Settings changes it.
  Future<void> _closed() async {
    final prefs = _ref.read(preferencesProvider);
    if (keepRunning && _iconUp && !prefs.closeAsked) {
      final keep = await _askOnFirstClose();
      if (keep == null) return;
      await prefs.setCloseAsked();
      if (!keep) {
        await prefs.setKeepRunning(false);
        return quit();
      }
    }
    await (keepRunning && _iconUp ? _hide() : quit());
  }

  /// Keep running, quit, or null when the question is dismissed and the
  /// window stays.
  Future<bool?> _askOnFirstClose() async {
    final context = rootNavigatorKey.currentContext;
    if (context == null || !context.mounted) return true;
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Keep Yahya Drive running?')),
        content: Text(
          'Yahya Drive can stay in the ${AppPlatform.tray} with its window closed, syncing your '
          'folders and finishing transfers. You can change this in Settings.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.tr('Quit'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.tr('Keep running'))),
        ],
      ),
    );
  }

  @override
  void onTrayIconMouseDown() {
    // A Mac opens a menu bar icon's menu on a click; Windows opens the app.
    if (Platform.isMacOS) {
      unawaited(trayManager.popUpContextMenu());
    } else {
      unawaited(show());
    }
  }

  @override
  void onTrayIconRightMouseDown() {
    // On Windows, TrackPopupMenu requires SetForegroundWindow before showing
    // (bringAppToFront: true) so clicking outside dismisses the tray menu.
    // ignore: deprecated_member_use
    unawaited(trayManager.popUpContextMenu(bringAppToFront: Platform.isWindows));
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    final folders = _ref.read(watchedFoldersProvider.notifier);
    final mount = _ref.read(driveMountProvider);
    final mountController = _ref.read(driveMountProvider.notifier);
    switch (menuItem.key) {
      case 'open':
        unawaited(show());
      case 'open_drive':
        if (mount.place case final place?) {
          unawaited(FileManager.open(Platform.isWindows ? '$place\\' : place));
        }
      case 'toggle_mount':
        if (!mount.busy) {
          unawaited(
            (mount.mounted ? mountController.unmount() : mountController.mount()).then<void>(
              (_) {},
              onError: (Object e) => debugPrint('[Tray] Mount toggle failed: $e'),
            ),
          );
        }
      case 'pause':
        unawaited(_ref.read(watchedFoldersProvider).paused ? folders.resume() : folders.pause());
      case 'quit':
        unawaited(quit());
    }
  }
}

import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/theme/tokens.dart';
import '../../../core/config/app_config.dart';
import '../../../core/format/formatters.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/platform/app_platform.dart';
import '../../../core/platform/file_manager.dart';
import '../../../core/platform/open_at_login.dart';
import '../../../core/platform/portable_paths.dart';
import '../../../core/platform/windows_send_to.dart';
import '../../../core/widgets/adaptive_sheet.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/readable_width.dart';
import '../../../infrastructure/notifications/app_notifications.dart';
import '../../../infrastructure/storage/device_profile.dart';
import '../../../infrastructure/storage/device_storage.dart';
import '../../../infrastructure/storage/preferences.dart';
import '../../../infrastructure/telegram/message_number.dart';
import '../../auth/data/auth_controller.dart';
import '../../backup/data/backup_controller.dart';
import '../../checkup/data/drive_checkup.dart';
import '../../checkup/presentation/checkup_screen.dart';
import '../../drive/data/drive_repository.dart';
import '../../drive/data/drive_session.dart';
import '../../drive/data/drive_sync.dart';
import '../../drive/data/edit_outbox.dart';
import '../../files/data/browse_preferences.dart';
import '../../files/presentation/file_actions.dart';
import '../../lock/data/app_lock.dart';
import '../../mount/presentation/drive_mount_section.dart';
import '../../network/data/mobile_data.dart';
import '../../network/data/proxies.dart';
import '../../network/presentation/proxy_sheet.dart';
import '../../offline/data/offline_sync.dart';
import '../../picker/data/picker_access.dart';
import '../../search/data/content_indexer.dart';
import '../../trash/data/pending_deletes.dart';
import '../../update/presentation/release_notes_view.dart';
import '../../update/presentation/update_tile.dart';
import '../data/settings_providers.dart';
import 'data_limit_sheet.dart';

/// Whether Yahya Drive starts at login, as the computer has it.
final _openAtLoginProvider = FutureProvider.autoDispose<bool>((_) => OpenAtLogin.isOn());

/// Whether Windows File Explorer's Right-click -> Send to -> Yahya Drive entry exists.
final _windowsSendToProvider = FutureProvider.autoDispose<bool>((_) => WindowsSendTo.isOn());

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    // The account shows from the drive saved when it last opened while
    // Telegram starts; the phone number and the way into the channel come
    // once the session is open.
    final session = ref.watch(visibleSessionProvider);
    final openSession = ref.watch(driveSessionProvider);
    final backup = ref.watch(backupControllerProvider);
    final sync = ref.watch(driveSyncProvider);
    final summary = ref.watch(storageSummaryProvider).value;
    final themeMode = ref.watch(themeModeProvider);
    final preset = ref.watch(designPresetProvider);
    final language = ref.watch(languageProvider);
    final accent = ref.watch(accentColorProvider);
    final trueBlack = ref.watch(trueBlackProvider);
    final compact = ref.watch(compactDensityProvider);
    final viewMode = ref.watch(browsePreferencesProvider.select((p) => p.viewMode));
    final cache = ref.watch(cacheSizeProvider);
    final hidden = ref.watch(pendingDeletesProvider.select((s) => s.hiddenIds));
    final trashCount = ref.watch(trashProvider).value?.without(hidden).count ?? 0;
    final lock = ref.watch(appLockProvider);
    final offline = ref.watch(offlineUsageProvider);
    final indexer = ref.watch(contentIndexerProvider);
    final indexed = ref.watch(indexedCountProvider).value ?? 0;
    final prefs = ref.watch(preferencesProvider);
    final mobileData = ref.watch(mobileDataProvider);
    final proxy = ref.watch(enabledProxyProvider);
    final saveMemory = ref.watch(saveMemoryProvider);
    final profile = ref.watch(deviceProfileProvider);
    final currentSession = ref.watch(currentSessionProvider).value;
    final appVersion = ref.watch(appVersionProvider).value ?? '';
    final accountTtl = ref.watch(accountTtlProvider).value;
    final checkupLastRun = ref.watch(checkupLastRunProvider);
    final pickerSupported = ref.watch(pickerSupportedProvider);
    final picker = ref.watch(pickerEnabledProvider);
    // Said only while the phone, not the person, decides.
    final memoryReason =
        prefs.saveMemory == null && profile.suggestSaveMemory && profile.totalRamBytes > 0
        ? ' Turned on because this phone has ${Formatters.bytes(profile.totalRamBytes)} of memory.'
        : '';

    Text trailingValue(String value) => Text(
      value,
      style: context.text.bodyMedium?.copyWith(fontFeatures: tabularFigures),
    );

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Settings'))),
      body: ListView(
        padding: readableListPadding(context, bottom: Space.x4),
        children: [
          if (session != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.gutter, Space.s, Space.gutter, Space.s),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: colors.surface2,
                    child: Text(
                      session.initials,
                      style: context.text.titleSmall?.copyWith(color: colors.text),
                    ),
                  ),
                  const SizedBox(width: Space.l),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.displayName.isEmpty
                              ? 'Telegram account'
                              : session.displayName,
                          style: context.text.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          [
                            if (session.phoneNumber.isNotEmpty) '+${session.phoneNumber}',
                            if (session.username != null) '@${session.username}',
                            if (session.isPremium) 'Premium',
                          ].join(' · '),
                          style: context.text.bodyMedium?.copyWith(fontFeatures: tabularFigures),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          _NotificationsOff(),
          SectionHeader('Drive'),
          ListGroup(
            children: [
              if (AppPlatform.isMobile)
                ListTile(
                  title: Text(context.tr('Photo backup')),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      trailingValue(switch (backup.phase) {
                        BackupPhase.off => 'Off',
                        BackupPhase.upToDate => 'Up to date',
                        BackupPhase.uploading =>
                          '${Formatters.number(backup.remaining)} left',
                        BackupPhase.waitingForWifi => 'Waiting for Wi-Fi',
                        BackupPhase.waitingForBudget => 'Limit reached',
                        BackupPhase.paused => 'Paused',
                        BackupPhase.needsPermission => 'Needs access',
                        BackupPhase.stopped => 'Stopped',
                        _ => 'On',
                      }),
                      Icon(Icons.chevron_right_rounded, color: colors.text3),
                    ],
                  ),
                  onTap: () => context.push('/backup'),
                ),
              ListTile(
                title: Text(context.tr('Transfers')),
                trailing: Icon(Icons.chevron_right_rounded, color: colors.text3),
                onTap: () => context.push('/transfers'),
              ),
              ListTile(
                title: Text(context.tr('Trash')),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (trashCount > 0) trailingValue(Formatters.count(trashCount, 'item')),
                    Icon(Icons.chevron_right_rounded, color: colors.text3),
                  ],
                ),
                onTap: () => context.push('/trash'),
              ),
              ListTile(
                title: Text(context.tr('Stored in Telegram')),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    trailingValue(
                      summary == null
                          ? ''
                          : '${Formatters.bytes(summary.bytes)} · '
                                '${Formatters.count(summary.fileCount, 'file')}',
                    ),
                    Icon(Icons.chevron_right_rounded, color: colors.text3),
                  ],
                ),
                onTap: () => context.push('/space'),
              ),
              ListTile(
                title: Text(context.tr('Download everything')),
                subtitle: Text(context.tr('Every file, onto ${AppPlatform.thisDevice}')),
                trailing: Icon(Icons.download_rounded, size: 20, color: colors.text3),
                onTap: summary == null || summary.fileCount == 0
                    ? null
                    : () => FileActions.saveToDevice(
                        context,
                        ref,
                        everything: true,
                        preferGallery: true,
                      ),
              ),
              ListTile(
                title: Text(session?.channelTitle ?? 'Drive channel'),
                subtitle: Text(context.tr('The private channel that holds your files')),
                trailing: Icon(Icons.open_in_new_rounded, size: 20, color: colors.text3),
                onTap: openSession == null ? null : () => _openChannel(context, ref, openSession),
              ),
              ListTile(
                title: Text(context.tr('Rebuild index')),
                subtitle: Text(
                  sync.running
                      ? 'Reading the channel · ${Formatters.count(sync.scanned, 'item')}'
                      : sync.error ??
                            (sync.lastSynced == null
                                ? 'Read everything again from Telegram'
                                : 'Last checked ${Formatters.date(sync.lastSynced!)}'),
                ),
                trailing: sync.running
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
                onTap: sync.running
                    ? null
                    : () {
                        if (openSession == null) {
                          showSnack(context, stillConnecting);
                          return;
                        }
                        ref.read(driveSyncProvider.notifier).rebuildIndex();
                      },
              ),
              ListTile(
                title: Text(context.tr('Check my drive')),
                subtitle: Text(
                  checkupLastRun == null
                      ? 'Channel, index, backup and account'
                      : 'Last checked ${Formatters.date(checkupLastRun)}',
                  style: context.text.bodySmall?.copyWith(fontFeatures: tabularFigures),
                ),
                trailing: Icon(Icons.chevron_right_rounded, color: colors.text3),
                onTap: () => context.push('/checkup'),
              ),
            ],
          ),
          if (AppPlatform.isMobile) ...[
            const SectionHeader('Mobile data'),
            ListGroup(
              children: [
                _MonthlyLimit(data: mobileData),
                if (!mobileData.failed)
                  ListTile(
                    title: Text(
                      mobileData.renewDay == 1
                          ? 'This month'
                          : 'Since the ${Formatters.dayOfMonth(mobileData.renewDay)}',
                    ),
                    subtitle: Text(
                      mobileData.measured
                          ? '${Formatters.bytes(mobileData.mobileBytes)} on mobile data · '
                                '${Formatters.bytes(mobileData.wifiBytes)} on Wi-Fi'
                          : 'Measuring',
                      style: context.text.bodySmall?.copyWith(fontFeatures: tabularFigures),
                    ),
                  ),
                SwitchListTile(
                  title: Text(context.tr('Big transfers wait for Wi-Fi')),
                  // A non-breaking hyphen, so a wrapped line never ends in 'Wi-'.
                  subtitle: const Text(
                    'Uploads and downloads of 200 MB or more pause on mobile data and '
                    'carry on over Wi\u2011Fi. A phone\'s hotspot counts as mobile data.',
                  ),
                  value: prefs.bigTransfersWifiOnly,
                  onChanged: (on) async {
                    await prefs.setBigTransfersWifiOnly(on);
                    ref.invalidate(preferencesProvider);
                  },
                ),
              ],
            ),
          ],
          const SectionHeader('Appearance'),
          ListGroup(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(Space.gutter, Space.l, Space.gutter, Space.l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('Theme'), style: context.text.titleSmall),
                    SizedBox(height: Space.m),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        segments: [
                          ButtonSegment(value: ThemeMode.system, label: Text(context.tr('System'))),
                          ButtonSegment(value: ThemeMode.light, label: Text(context.tr('Light'))),
                          ButtonSegment(value: ThemeMode.dark, label: Text(context.tr('Dark'))),
                        ],
                        selected: {themeMode},
                        showSelectedIcon: false,
                        onSelectionChanged: (value) =>
                            ref.read(themeModeProvider.notifier).set(value.first),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(Space.gutter, Space.s, Space.gutter, Space.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('Design style'), style: context.text.titleSmall),
                    const SizedBox(height: Space.m),
                    Wrap(
                      spacing: Space.s,
                      runSpacing: Space.s,
                      children: [
                        for (final item in DesignPreset.values)
                          ChoiceChip(
                            label: Text(context.tr(item.label)),
                            selected: preset == item,
                            showCheckmark: false,
                            onSelected: (selected) {
                              if (selected) ref.read(designPresetProvider.notifier).set(item);
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(Space.gutter, Space.s, Space.gutter, Space.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('Accent color'), style: context.text.titleSmall),
                    const SizedBox(height: Space.m),
                    Wrap(
                      spacing: Space.m,
                      children: [
                        for (var i = 0; i < AppTheme.accents.length; i++)
                          Builder(
                            builder: (context) {
                              final isLight = themeMode == ThemeMode.light ||
                                  (themeMode == ThemeMode.system &&
                                      MediaQuery.platformBrightnessOf(context) == Brightness.light);
                              final swatch = AppTheme.accentAt(i, dark: !isLight, preset: preset);
                              final checkColor = swatch.computeLuminance() > 0.45
                                  ? const Color(0xFF111111)
                                  : Colors.white;
                              return Semantics(
                                label: ['Blue', 'Green', 'Purple', 'Amber', 'Red'][i],
                                child: GestureDetector(
                                  onTap: () => ref.read(accentColorProvider.notifier).set(i),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 150),
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: swatch,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: accent == i ? colors.text : colors.line,
                                        width: accent == i ? 2 : 1,
                                      ),
                                    ),
                                    child: accent == i
                                        ? Icon(Icons.check_rounded, size: 18, color: checkColor)
                                        : null,
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                title: Text(context.tr('True black in dark theme')),
                subtitle: Text(context.tr('Pure black background, easier on OLED screens')),
                value: trueBlack,
                onChanged: (on) => ref.read(trueBlackProvider.notifier).set(on),
              ),
              if (AppPlatform.isDesktop)
                Padding(
                  padding: EdgeInsets.fromLTRB(Space.gutter, Space.s, Space.gutter, Space.m),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('Language'), style: context.text.titleSmall),
                      SizedBox(height: Space.m),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          segments: [
                            ButtonSegment(value: 'system', label: Text(context.tr('System'))),
                            ButtonSegment(value: 'en', label: Text('English')),
                            ButtonSegment(value: 'id', label: Text('Bahasa Indonesia')),
                          ],
                          selected: {language},
                          showSelectedIcon: false,
                          onSelectionChanged: (value) =>
                              ref.read(languageProvider.notifier).set(value.first),
                        ),
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  title: Text(context.tr('Compact density')),
                  subtitle: Text(context.tr('Tighter rows in file lists')),
                  value: compact,
                  onChanged: (on) => ref.read(compactDensityProvider.notifier).set(on),
                ),
              SwitchListTile(
                title: Text(context.tr('Show files as a grid')),
                value: viewMode == ViewMode.grid,
                onChanged: (_) => ref.read(browsePreferencesProvider.notifier).toggleViewMode(),
              ),
              SwitchListTile(
                title: Text(context.tr('Show Recent on Home')),
                subtitle: Text(context.tr('Files you opened, shared or added lately, and what you were playing'),
                ),
                value: prefs.homeShowsRecent,
                onChanged: (on) async {
                  await prefs.setHomeShowsRecent(on);
                  ref.invalidate(preferencesProvider);
                },
              ),
            ],
          ),
          SectionHeader('Search'),
          ListGroup(
            children: [
              SwitchListTile(
                title: Text(context.tr('Search inside documents')),
                subtitle: Text(
                  indexer.running && indexer.left > 0
                      ? 'Reading · ${Formatters.count(indexer.left, 'file')} to go'
                      : 'Finds PDFs, scans included, and text files by the words '
                            // A computer's connection never counts as metered, so it
                            // reads on any.
                            'in them. Read on ${AppPlatform.thisDevice}${AppPlatform.isDesktop ? '' : ', on Wi-Fi'}. '
                            'Keeps no copies'
                            '${indexed > 0 ? ' · ${Formatters.count(indexed, 'file')} read' : ''}.',
                ),
                value: indexer.enabled,
                onChanged: (on) => ref.read(contentIndexerProvider.notifier).setEnabled(on),
              ),
            ],
          ),
          SectionHeader('Security'),
          ListGroup(
            children: [
              if (AppPlatform.canLock) ...[
                SwitchListTile(
                  title: Text(context.tr('App lock')),
                  subtitle: Text(context.tr('Ask for ${AppPlatform.unlockMethods} to open Yahya Drive')),
                  value: lock.enabled,
                  onChanged: (on) async {
                    final done = await ref.read(appLockProvider.notifier).setEnabled(on);
                    if (!done && on && context.mounted) {
                      showSnack(context, 'Set up a screen lock on ${AppPlatform.thisDevice} first, then try again.',
                      );
                    }
                  },
                ),
                if (lock.enabled)
                  ListTile(
                    title: Text(context.tr('Lock')),
                    trailing: PopupMenuButton<LockAfter>(
                      initialValue: lock.after,
                      onSelected: (after) => ref.read(appLockProvider.notifier).setAfter(after),
                      itemBuilder: (_) => [
                        for (final after in LockAfter.values)
                          PopupMenuItem(value: after, child: Text(after.label)),
                      ],
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          trailingValue(lock.after.label),
                          Icon(Icons.arrow_drop_down_rounded, color: colors.text3),
                        ],
                      ),
                    ),
                  ),
                ListTile(
                  title: Text(context.tr('Private')),
                  subtitle: Text(
                    context.tr('Folders and files that open only with ${AppPlatform.unlockMethods}'),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: colors.text3),
                  onTap: () => context.push('/private'),
                ),
              ],
              ListTile(
                title: Text(context.tr('This session')),
                subtitle: Text(
                  '${currentSession ?? '${AppConfig.appName} $appVersion'}. '
                  'Ending it in Telegram signs you out here; your files stay in the channel.',
                  style: context.text.bodySmall?.copyWith(fontFeatures: tabularFigures),
                ),
              ),
              ListTile(
                title: Text(context.tr('Delete account if away for')),
                subtitle: Text(context.tr('Your drive goes with it.')),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    trailingValue(
                      accountTtl == null ? '' : Formatters.period(Duration(days: accountTtl)),
                    ),
                    Icon(Icons.arrow_drop_down_rounded, color: colors.text3),
                  ],
                ),
                onTap: accountTtl == null
                    ? null
                    : () => showAccountTtlSheet(context, ref, accountTtl),
              ),
            ],
          ),
          SectionHeader('Connection'),
          ListGroup(
            children: [
              ListTile(
                title: Text(context.tr('Proxy')),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    trailingValue(proxy?.label ?? 'Off'),
                    Icon(Icons.chevron_right_rounded, color: colors.text3),
                  ],
                ),
                onTap: () => showProxySheet(context),
              ),
            ],
          ),
          SectionHeader('This ${AppPlatform.device}'),
          ListGroup(
            children: [
              if (AppPlatform.isDesktop)
                ListTile(
                  title: Text(context.tr('Download to')),
                  subtitle: Text(DeviceStorage.location),
                  trailing: IconButton(
                    onPressed: () async => FileManager.open((await DeviceStorage.desktopRoot()).path),
                    icon: Icon(Icons.folder_open_outlined, color: colors.text3),
                    tooltip: FileManager.showIn,
                  ),
                  onTap: () => _chooseDownloadFolder(ref),
                ),
              if (AppPlatform.isDesktop)
                SwitchListTile(
                  title: Text(context.tr('Keep running when the window closes')),
                  subtitle: Text(
                    prefs.keepRunning
                        ? 'In the ${AppPlatform.tray}, syncing folders and finishing transfers, '
                              'until you quit it there.'
                        : 'Closing the window quits Yahya Drive.',
                  ),
                  value: prefs.keepRunning,
                  onChanged: (on) async {
                    await prefs.setKeepRunning(on);
                    ref.invalidate(preferencesProvider);
                  },
                ),
              if (AppPlatform.isDesktop)
                SwitchListTile(
                  title: Text(context.tr('Open at login')),
                  subtitle: Text(
                    prefs.keepRunning
                        ? 'Starts in the ${AppPlatform.tray}, with no window, and syncs your folders.'
                        : 'Starts with its window open.',
                  ),
                  value: ref.watch(_openAtLoginProvider).value ?? false,
                  onChanged: (on) async {
                    try {
                      await OpenAtLogin.set(on);
                    } catch (e) {
                      debugPrint('[Login] $e');
                      if (context.mounted) {
                        showSnack(context, on ? 'Couldn\'t open Yahya Drive at login.' : 'Couldn\'t stop opening Yahya Drive at login.');
                      }
                    }
                    ref.invalidate(_openAtLoginProvider);
                  },
                ),
              if (Platform.isWindows && AppPlatform.isDesktop)
                SwitchListTile(
                  title: Text(context.tr('Show in Windows "Send to" menu')),
                  subtitle: Text(context.tr('Right-click files or folders in File Explorer › Send to › Yahya Drive to upload.'),
                  ),
                  value: ref.watch(_windowsSendToProvider).value ?? false,
                  onChanged: (on) async {
                    try {
                      await WindowsSendTo.set(on);
                    } catch (e) {
                      debugPrint('[SendTo] $e');
                      if (context.mounted) {
                        showSnack(
                          context,
                          on
                              ? 'Couldn\'t add Yahya Drive to Windows Send to menu.'
                              : 'Couldn\'t remove Yahya Drive from Windows Send to menu.',
                        );
                      }
                    }
                    ref.invalidate(_windowsSendToProvider);
                  },
                ),
              if (AppPlatform.isDesktop)
                SwitchListTile(
                  title: Text(context.tr('Stay awake for transfers')),
                  subtitle: Text(
                    'This computer doesn\'t go to sleep on its own while files go up or come down. '
                    'The screen still turns off.',
                  ),
                  value: prefs.keepAwake,
                  onChanged: (on) async {
                    await prefs.setKeepAwake(on);
                    ref.invalidate(preferencesProvider);
                  },
                ),
              if (pickerSupported)
                SwitchListTile(
                  title: Text(context.tr('Show the drive in other apps')),
                  subtitle: Text(
                    lock.enabled
                        ? 'Off while app lock is on.'
                        : picker
                        ? 'Files on this phone open at once. Others download while Yahya Drive is open.'
                        : 'Attach drive files in other apps, from Android\'s file picker.',
                  ),
                  // Off while app lock keeps the drive out of the picker, which
                  // can't ask for a fingerprint. The person's choice is kept and
                  // shows again once app lock is off.
                  value: picker && !lock.enabled,
                  onChanged: lock.enabled ? null : ref.read(pickerEnabledProvider.notifier).set,
                ),
              if (AppPlatform.isMobile)
                SwitchListTile(
                  title: Text(context.tr('Save memory')),
                  subtitle: Text(
                    context.tr(
                      'Fewer transfers at once, a smaller image cache and plain previews.$memoryReason',
                    ),
                    style: context.text.bodySmall?.copyWith(fontFeatures: tabularFigures),
                  ),
                  value: saveMemory,
                  onChanged: ref.read(saveMemoryProvider.notifier).set,
                ),
              ListTile(
                title: Text(context.tr('Available offline')),
                subtitle: Text(switch (offline) {
                  AsyncData(value: (final count, final bytes)) when count > 0 =>
                    '${Formatters.count(count, 'file')} · ${Formatters.bytes(bytes)}',
                  _ => 'Nothing yet. Choose files or folders from their menu.',
                }),
                trailing: Icon(Icons.chevron_right_rounded, color: colors.text3),
                onTap: () => context.push('/offline'),
              ),
              ListTile(
                title: Text(context.tr('Space on ${AppPlatform.thisDevice}')),
                subtitle: Text(switch (cache) {
                  AsyncData(:final value) =>
                    '${Formatters.bytes(value)} · What Yahya Drive keeps on ${AppPlatform.thisDevice}',
                  _ => 'Measuring',
                }),
                trailing: Icon(Icons.chevron_right_rounded, color: colors.text3),
                onTap: () => context.push('/space?focus=phone'),
              ),
            ],
          ),
          if (AppPlatform.isDesktop) DriveMountSection(),
          SectionHeader('About'),
          ListGroup(
            children: [
              ListTile(
                title: Text('Yahya Drive'),
                subtitle: Text(context.tr('Fork of Telegrive by Binolus')),
              ),
              ListTile(
                title: Text(context.tr('How Yahya Drive works')),
                trailing: Icon(Icons.chevron_right_rounded, color: colors.text3),
                onTap: () => _showHowItWorks(context),
              ),
              ListTile(
                title: Text(context.tr('Version')),
                subtitle: Text(context.tr('Independent, not affiliated with Telegram')),
                trailing: trailingValue(appVersion),
              ),
              if (Platform.isWindows && AppPlatform.isDesktop)
                UpdateTile(currentVersion: appVersion),
              if (AppPlatform.isDesktop)
                ListTile(
                  title: Text(context.tr('Keyboard shortcuts')),
                  subtitle: Text(context.tr('View shortcuts for navigation and file actions')),
                  trailing: Icon(Icons.keyboard_outlined, color: colors.text3),
                  onTap: () => _showShortcutsDialog(context),
                ),
              if (AppPlatform.isDesktop)
                ListTile(
                  title: Text(context.tr('Open app folder')),
                  subtitle: Text(context.tr('Where Yahya Drive keeps its settings and files')),
                  trailing: Icon(Icons.folder_open_outlined, color: colors.text3),
                  onTap: () => unawaited(FileManager.open(PortablePaths.home)),
                ),
              ListTile(
                title: Text(context.tr('Changelog')),
                subtitle: Text(context.tr('What\'s new in each release')),
                trailing: Icon(Icons.chevron_right_rounded, color: colors.text3),
                onTap: () => showChangelogDialog(context, currentVersion: appVersion),
              ),
              ListTile(
                title: Text(context.tr('Open-source licenses')),
                subtitle: Text(context.tr('What Yahya Drive is built with')),
                trailing: Icon(Icons.chevron_right_rounded, color: colors.text3),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: AppConfig.appName,
                  applicationVersion: appVersion,
                  applicationLegalese: AppConfig.legalNotice,
                  applicationIcon: const Padding(
                    padding: EdgeInsets.all(Space.m),
                    child: BrandMark(),
                  ),
                  useRootNavigator: true,
                ),
              ),
              ListTile(
                title: Text(context.tr('Source code')),
                subtitle: Text(context.tr('Upstream Telegrive on GitHub')),
                trailing: Icon(Icons.open_in_new_rounded, size: 20, color: colors.text3),
                onTap: () => launchUrl(AppConfig.sourceCode, mode: LaunchMode.externalApplication),
              ),
              ListTile(
                title: Text(context.tr('Report a problem')),
                subtitle: Text(context.tr('On GitHub, with this version filled in')),
                trailing: Icon(Icons.open_in_new_rounded, size: 20, color: colors.text3),
                onTap: () => launchUrl(
                  AppConfig.problemReport(appVersion),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ],
          ),
          SizedBox(height: Space.xxl),
          ListGroup(
            children: [
              ListTile(
                title: Text(context.tr('Sign out'),
                  style: context.text.bodyLarge?.copyWith(color: colors.danger),
                ),
                onTap: () async {
                  // Changes still waiting on this phone go with the rest of
                  // what it keeps of the drive.
                  final waiting = ref.read(editOutboxProvider).waiting;
                  final lost = waiting == 0
                      ? ''
                      : ' ${Formatters.count(waiting, 'change')} '
                            '${waiting == 1 ? 'hasn\'t' : 'haven\'t'} reached '
                            'Telegram yet and will be lost.';
                  final ok = await showConfirmDialog(
                    context,
                    title: 'Sign out?',
                    message:
                        'Your files stay in your Telegram channel. Sign in '
                        'again any time to see them.$lost',
                    confirmLabel: 'Sign out',
                    destructive: true,
                  );
                  if (ok) await ref.read(authControllerProvider.notifier).signOut();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Private channels only have post links; the newest indexed post lands
  /// on the latest files.
  static void _openChannel(BuildContext context, WidgetRef ref, DriveSession session) {
    final latest = ref.read(preferencesProvider).lastSyncedMessageId(session.chatId);
    FileActions.openInTelegram(context, ref, latest > 0 ? latest : MessageNumber.idOf(1));
  }

  /// Picks the folder downloads go to on a computer.
  static Future<void> _chooseDownloadFolder(WidgetRef ref) async {
    final chosen = await FilePicker.getDirectoryPath(
      dialogTitle: 'Download to',
      initialDirectory: (await DeviceStorage.desktopRoot()).path,
    );
    if (chosen == null) return;
    await ref.read(preferencesProvider).setDownloadFolder(chosen);
    DeviceStorage.desktopFolder = chosen;
    ref.invalidate(preferencesProvider);
  }

  void _showShortcutsDialog(BuildContext context) {
    final mod = Platform.isMacOS ? 'Cmd' : 'Ctrl';
    final back = Platform.isMacOS ? 'Cmd+Up' : 'Alt+Up / Backspace';
    final trash = Platform.isMacOS ? 'Del / Cmd+Backspace' : 'Del';
    showDialog<void>(
      context: context,
      builder: (context) {
        final colors = context.colors;
        Widget section(String title, List<(String, String)> rows) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr(title), style: context.text.titleSmall),
            const SizedBox(height: Space.s),
            for (final (keys, label) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(context.tr(label), style: context.text.bodyMedium),
                    ),
                    const SizedBox(width: Space.m),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: colors.surface2,
                        borderRadius: BorderRadius.circular(context.radii.thumb),
                        border: Border.all(color: colors.line),
                      ),
                      child: Text(
                        keys,
                        style: context.text.labelSmall?.copyWith(
                          color: colors.text,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
        return AlertDialog(
          title: Text(context.tr('Keyboard shortcuts')),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  section('Navigation', [
                    ('$mod+1 / 2 / 3', 'Home / Files / Photos'),
                    ('$mod+,', 'Open Settings'),
                    ('$mod+F', 'Search'),
                    ('$mod+Shift+G', 'Toggle list or grid view'),
                    ('$mod+R / F5', 'Refresh'),
                    (back, 'Go up one folder'),
                  ]),
                  const SizedBox(height: Space.l),
                  section('File actions', [
                    ('$mod+O', 'Upload files (active folder)'),
                    ('$mod+Shift+O', 'Upload folder (active folder)'),
                    ('$mod+Shift+N', 'New folder'),
                    ('$mod+V', 'Paste'),
                    ('$mod+A', 'Select all'),
                    ('$mod+D', 'Download selected'),
                    ('F2', 'Rename'),
                    (trash, 'Move to Trash'),
                    ('Esc', 'Clear selection / Close dialog'),
                  ]),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.tr('Close')),
            ),
          ],
        );
      },
    );
  }

  void _showHowItWorks(BuildContext context) {
    showAdaptiveSheet<void>(
      kind: SheetKind.dialog,
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (context) {
        Widget point(String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.titleSmall),
              const SizedBox(height: 2),
              Text(body, style: context.text.bodyMedium),
            ],
          ),
        );
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, Space.xxl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('How Yahya Drive works'), style: context.text.titleMedium),
                const SizedBox(height: Space.l),
                point(
                  'Your drive is a private channel',
                  'Each file is a message in a channel only you can see. '
                      'Telegram stores it, and there is no total limit.',
                ),
                point(
                  'Names and folders live in captions',
                  'So the whole drive can be rebuilt from Telegram on any phone '
                      'you sign in on.',
                ),
                point(
                  'Big files are stored in parts',
                  'Telegram takes up to 2 GB per message (4 GB with Premium). '
                      'Larger files go up as numbered parts and are joined '
                      'again when you download them.',
                ),
                point(
                  'Forwarding adds files',
                  'Forward any file to the channel in Telegram and it appears '
                      'here, without uploading it again. Write a folder name '
                      'as the comment, like Wedding or #Taxes/2026, and it '
                      'goes straight into that folder. A # makes the folder '
                      'if it isn\'t there.',
                ),
                point(
                  'Saving from chats',
                  'Files you already have in Telegram are copied into your drive '
                      'by Telegram itself, so nothing is downloaded or uploaded.',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The monthly mobile data limit and how much of it this period has used,
/// with a bar that turns red once it is used up. It opens the sheet that
/// sets the limit.
class _MonthlyLimit extends ConsumerWidget {
  const _MonthlyLimit({required this.data});

  final MobileDataState data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final limit = data.limit;
    final figures = context.text.bodySmall?.copyWith(fontFeatures: tabularFigures);
    return ListTile(
      title: Text(context.tr('Monthly limit')),
      subtitle: limit == null
          ? Text(context.tr('None. Set one to keep backup inside your data plan.'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${Formatters.bytes(data.mobileBytes)} of '
                  '${Formatters.bytes(limit, decimals: 0)} used · '
                  'renews on the ${Formatters.dayOfMonth(data.renewDay)}',
                  style: figures,
                ),
                const SizedBox(height: Space.s),
                Padding(
                  padding: const EdgeInsets.only(right: Space.s),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: (data.mobileBytes / limit).clamp(0.0, 1.0)),
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    builder: (context, value, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: value,
                        minHeight: 4,
                        color: data.mobileBytes >= limit ? colors.danger : colors.accent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (limit == null)
            Text(context.tr('Off'), style: context.text.bodyMedium?.copyWith(fontFeatures: tabularFigures)),
          Icon(Icons.chevron_right_rounded, color: colors.text3),
        ],
      ),
      onTap: () => showDataLimitSheet(context, ref),
    );
  }
}

/// 'Notifications are off', with Turn on, while Android won't let
/// Telegrive post them; nothing otherwise. Coming back from the system's
/// settings looks again, so the row goes once they are on.
class _NotificationsOff extends ConsumerStatefulWidget {
  const _NotificationsOff();

  @override
  ConsumerState<_NotificationsOff> createState() => _NotificationsOffState();
}

class _NotificationsOffState extends ConsumerState<_NotificationsOff> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(notificationsEnabledProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(notificationsEnabledProvider).value ?? true;
    if (enabled) return SizedBox.shrink();
    return ListGroup(
      margin: EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, 0),
      children: [
        ListTile(
          leading: Icon(Icons.notifications_off_outlined, color: context.colors.text2),
          title: Text(context.tr('Notifications are off')),
          subtitle: Text(
            'Turn them on to see upload progress and when new photos are waiting '
            'to be backed up.',
          ),
          trailing: TextButton(
            onPressed: AppNotifications.openSettings,
            child: Text(context.tr('Turn on')),
          ),
        ),
      ],
    );
  }
}

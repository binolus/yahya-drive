import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../infrastructure/storage/device_storage.dart';
import '../../drive/data/drive_repository.dart';
import '../../drive/domain/drive_models.dart';
import '../../mount/data/dav_tree.dart';
import '../../offline/data/offline_sync.dart';
import '../../player/data/stream_server.dart';

/// Drags files and folders out of Yahya Drive into Windows File Explorer (and
/// other OLE drop targets) via native Win32 `DoDragDrop` using
/// `CFSTR_FILEDESCRIPTORW` + `CFSTR_FILECONTENTS` + `IDataObjectAsyncCapability`.
///
/// Files already stored in the local offline cache stream directly from disk;
/// all other files stream on demand from [StreamServer] over loopback HTTP so
/// Explorer shows its native copy progress dialog without pre-downloading or
/// hitting Windows' 50 MB WebDAV limit.
abstract final class DragOut {
  static const _channel = MethodChannel('telegrive/drag_out');

  static bool _inProgress = false;

  /// Whether outbound drag-and-drop to the OS file manager is supported here.
  static bool get supported => !kIsWeb && Platform.isWindows;

  /// True while a native drag-out session is active, so [DropToUpload] can
  /// ignore the user dragging back over Yahya Drive's own window.
  static bool get inProgress => _inProgress;

  /// Builds the platform-channel payload for [files] and [folders], deduplicating
  /// Windows-safe names and expanding subfolders via [listFolder].
  @visibleForTesting
  static Future<List<Map<String, Object>>> buildPayload({
    required List<DriveFile> files,
    required List<DriveFolder> folders,
    required Future<FolderContents> Function(String folderId) listFolder,
    required Future<Uri> Function(DriveFile file) urlFor,
    Map<String, String> offlineCopies = const {},
    bool Function(String path)? fileExists,
  }) async {
    final checkExists = fileExists ?? _defaultExists;
    final out = <Map<String, Object>>[];
    final rootTaken = <String>{};

    String claimRoot(String wanted, {required bool folder}) {
      var name = davName(wanted);
      for (var n = 2; !rootTaken.add(name.toLowerCase()); n++) {
        name = folder ? '$name ($n)' : DeviceStorage.numbered(name, n);
      }
      return name;
    }

    Future<void> addFile(DriveFile file, String relativeName) async {
      final cached = offlineCopies[file.id];
      final localPath = cached != null && checkExists(cached) ? cached : '';
      final url = localPath.isEmpty ? (await urlFor(file)).toString() : '';
      out.add({
        'name': relativeName,
        'isDir': false,
        'size': file.size,
        'modifiedMs': file.modifiedAt.millisecondsSinceEpoch,
        'url': url,
        'localPath': localPath,
      });
    }

    Future<void> addFolder(DriveFolder folder, String relativePrefix) async {
      out.add({
        'name': relativePrefix,
        'isDir': true,
        'size': 0,
        'modifiedMs': folder.modifiedAt.millisecondsSinceEpoch,
        'url': '',
        'localPath': '',
      });
      final contents = await listFolder(folder.id);
      for (final entry in davEntries(contents.folders, contents.files)) {
        final childPath = '$relativePrefix\\${entry.name}';
        if (entry.folder case final sub?) {
          await addFolder(sub, childPath);
        } else if (entry.file case final file?) {
          await addFile(file, childPath);
        }
      }
    }

    for (final folder in folders) {
      await addFolder(folder, claimRoot(folder.name, folder: true));
    }
    for (final file in files) {
      await addFile(file, claimRoot(file.name, folder: false));
    }
    return out;
  }

  /// Starts a native drag-out operation for [files] and [folders].
  /// Returns `'copied'`, `'cancelled'`, or `'error'`.
  static Future<String> start(
    WidgetRef ref, {
    required List<DriveFile> files,
    List<DriveFolder> folders = const [],
  }) async {
    if (!supported || _inProgress || (files.isEmpty && folders.isEmpty)) {
      return 'cancelled';
    }
    _inProgress = true;
    try {
      final repo = ref.read(driveRepositoryProvider);
      final stream = ref.read(streamServerProvider);
      final offlineCopies = ref.read(offlineCopiesProvider).value ?? const <String, String>{};
      final payload = await buildPayload(
        files: files,
        folders: folders,
        listFolder: (folderId) => repo.watchFolder(folderId).first,
        urlFor: stream.urlFor,
        offlineCopies: offlineCopies,
      );
      if (payload.isEmpty) return 'cancelled';
      final result = await _channel.invokeMethod<String>('startDrag', payload);
      return result ?? 'cancelled';
    } catch (e) {
      debugPrint('[DragOut] $e');
      return 'error';
    } finally {
      _inProgress = false;
    }
  }

  static bool _defaultExists(String path) {
    try {
      return File(path).existsSync();
    } catch (_) {
      return false;
    }
  }
}

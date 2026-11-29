import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Keeps a second copy of the app on a computer away from TDLib's database.
///
/// On a computer no background job shares the app's process, so a lock
/// file does what [TdOwnership]'s socket does on a phone: the system holds
/// it for the process that took it and lets go when that process ends,
/// however it ends. It works on Windows too, which has no Unix sockets for
/// Dart. The lock is kept for the life of the process.
///
/// The copy that holds it also listens on the loopback address, on a port
/// it writes beside the lock, so opening Telegrive again while it runs
/// hidden in the tray brings its window back ([wakeHolder]) rather than
/// saying it is already open.
abstract final class InstanceLock {
  static RandomAccessFile? _held;

  /// What a second copy asking this one to show itself does.
  static void Function()? onWake;

  /// What a second copy passing local file/folder paths (e.g. Windows Send to)
  /// hands to the running instance.
  static void Function(List<String> paths)? onUploadPaths;

  /// Takes the lock in [dir], and says whether this process holds it.
  static Future<bool> tryAcquire(Directory dir) async {
    if (_held != null) return true;
    await dir.create(recursive: true);
    final file = await File('${dir.path}/instance.lock').open(mode: FileMode.append);
    try {
      await file.lock(FileLock.exclusive);
    } on FileSystemException {
      await file.close();
      return false;
    }
    _held = file;
    await _listen(dir);
    return true;
  }

  /// Encodes a single-line wake message for the running instance.
  @visibleForTesting
  static String encodeWakeMessage([List<String> uploadPaths = const []]) {
    if (uploadPaths.isEmpty) return 'show';
    return jsonEncode({'action': 'upload', 'paths': uploadPaths});
  }

  /// Decodes a single-line wake message received from another instance.
  /// Returns `null` for unrecognised lines, or a record indicating whether
  /// to wake the window and any upload paths passed along.
  @visibleForTesting
  static ({bool show, List<String> paths})? parseWakeMessage(String raw) {
    final line = raw.trim();
    if (line.isEmpty) return null;
    if (line == 'show') return (show: true, paths: const []);
    try {
      final decoded = jsonDecode(line);
      if (decoded is Map<String, dynamic> && decoded['action'] == 'upload') {
        final rawPaths = decoded['paths'];
        final paths = <String>[
          if (rawPaths is List)
            for (final item in rawPaths)
              if (item is String && item.trim().isNotEmpty) item.trim(),
        ];
        return (show: true, paths: paths);
      }
    } catch (_) {}
    return null;
  }

  static Future<void> _listen(Directory dir) async {
    try {
      final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      await File('${dir.path}/instance.port').writeAsString('${listener.port}', flush: true);
      listener.listen((socket) {
        socket
            .cast<List<int>>()
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(
              (line) {
                final parsed = parseWakeMessage(line);
                if (parsed == null) return;
                if (parsed.show) onWake?.call();
                if (parsed.paths.isNotEmpty) onUploadPaths?.call(parsed.paths);
              },
              onDone: socket.destroy,
              onError: (_) => socket.destroy(),
            );
      });
    } catch (e) {
      debugPrint('[Instance] Not listening for a second copy: $e');
    }
  }

  /// Asks the copy holding the lock in [dir] to show its window (and upload
  /// [uploadPaths], when provided), and says whether it was reached.
  static Future<bool> wakeHolder(
    Directory dir, {
    List<String> uploadPaths = const [],
  }) async {
    try {
      final port = int.parse((await File('${dir.path}/instance.port').readAsString()).trim());
      final socket = await Socket.connect(InternetAddress.loopbackIPv4, port, timeout: const Duration(seconds: 2));
      socket.write('${encodeWakeMessage(uploadPaths)}\n');
      await socket.flush();
      await socket.close();
      return true;
    } catch (e) {
      debugPrint('[Instance] Could not reach the copy already open: $e');
      return false;
    }
  }
}

/// Another copy of the app holds [InstanceLock].
class AlreadyOpen implements Exception {
  const AlreadyOpen();

  String get message => 'Yahya Drive is already open on this computer. Close the other window first.';

  @override
  String toString() => 'AlreadyOpen';
}

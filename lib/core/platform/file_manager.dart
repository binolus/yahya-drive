import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'app_platform.dart';

/// The computer's own file manager: Finder, File Explorer, or the one a
/// Linux desktop has.
abstract final class FileManager {
  /// "Show in Finder", "Show in File Explorer", "Show in Files".
  static String get showIn => 'Show in ${AppPlatform.fileManager}';

  /// Opens the file manager at [path], with the file selected where it can
  /// do that: Finder and File Explorer always, a Linux file manager through
  /// the FileManager1 interface, or else the folder the file is in.
  static Future<void> reveal(String path) async {
    try {
      if (Platform.isMacOS) {
        await Process.run('open', ['-R', path]);
      } else if (Platform.isWindows) {
        if (!_revealOnWindows(p.normalize(path))) {
          await Process.start('explorer.exe', ['/select,', path], mode: ProcessStartMode.detached);
        }
      } else if (Platform.isLinux) {
        final shown = await Process.run('dbus-send', [
          '--session',
          '--print-reply',
          '--dest=org.freedesktop.FileManager1',
          '--type=method_call',
          '/org/freedesktop/FileManager1',
          'org.freedesktop.FileManager1.ShowItems',
          'array:string:${Uri.file(path)}',
          'string:',
        ]);
        if (shown.exitCode != 0) await Process.run('xdg-open', [p.dirname(path)]);
      }
    } catch (e) {
      debugPrint('[FileManager] Could not show $path: $e');
    }
  }

  /// Opens the file manager at the folder [path].
  static Future<void> open(String path) async {
    try {
      if (Platform.isMacOS) {
        await Process.run('open', [path]);
      } else if (Platform.isWindows) {
        // Ask the existing shell via ShellExecuteW instead of spawning a new
        // explorer.exe process, which third-party shell extensions can crash or
        // stall for a minute.
        if (!_openOnWindows(p.normalize(path))) {
          await Process.start('explorer.exe', [path], mode: ProcessStartMode.detached);
        }
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [path]);
      }
    } catch (e) {
      debugPrint('[FileManager] Could not open $path: $e');
    }
  }

  static bool _openOnWindows(String path) {
    return using((arena) {
      final verb = 'open'.toNativeUtf16(allocator: arena);
      final target = path.toNativeUtf16(allocator: arena);
      return _shellExecute(0, verb, target, nullptr, nullptr, _swShowNormal) > 32;
    });
  }

  static bool _revealOnWindows(String path) {
    return using((arena) {
      final pidlOut = arena<Pointer<Void>>();
      final target = path.toNativeUtf16(allocator: arena);
      final parsed = _shParseDisplayName(target, nullptr, pidlOut, 0, nullptr);
      if (parsed != 0 || pidlOut.value == nullptr) return false;
      try {
        return _shOpenFolderAndSelectItems(pidlOut.value, 0, nullptr, 0) == 0;
      } finally {
        _coTaskMemFree(pidlOut.value);
      }
    });
  }

  static const int _swShowNormal = 1;

  static final DynamicLibrary _shell32 = DynamicLibrary.open('shell32.dll');
  static final DynamicLibrary _ole32 = DynamicLibrary.open('ole32.dll');

  static final int Function(
    int hwnd,
    Pointer<Utf16> lpOperation,
    Pointer<Utf16> lpFile,
    Pointer<Utf16> lpParameters,
    Pointer<Utf16> lpDirectory,
    int nShowCmd,
  ) _shellExecute = _shell32.lookupFunction<
      IntPtr Function(IntPtr, Pointer<Utf16>, Pointer<Utf16>, Pointer<Utf16>, Pointer<Utf16>, Int32),
      int Function(int, Pointer<Utf16>, Pointer<Utf16>, Pointer<Utf16>, Pointer<Utf16>, int)>('ShellExecuteW');

  static final int Function(
    Pointer<Utf16> pszName,
    Pointer<Void> pbc,
    Pointer<Pointer<Void>> ppidl,
    int sfgaoIn,
    Pointer<Uint32> psfgaoOut,
  ) _shParseDisplayName = _shell32.lookupFunction<
      Int32 Function(Pointer<Utf16>, Pointer<Void>, Pointer<Pointer<Void>>, Uint32, Pointer<Uint32>),
      int Function(Pointer<Utf16>, Pointer<Void>, Pointer<Pointer<Void>>, int, Pointer<Uint32>)>('SHParseDisplayName');

  static final int Function(
    Pointer<Void> pidlFolder,
    int cidl,
    Pointer<Pointer<Void>> apidl,
    int dwFlags,
  ) _shOpenFolderAndSelectItems = _shell32.lookupFunction<
      Int32 Function(Pointer<Void>, Uint32, Pointer<Pointer<Void>>, Uint32),
      int Function(Pointer<Void>, int, Pointer<Pointer<Void>>, int)>('SHOpenFolderAndSelectItems');

  static final void Function(Pointer<Void> pv) _coTaskMemFree =
      _ole32.lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>('CoTaskMemFree');
}

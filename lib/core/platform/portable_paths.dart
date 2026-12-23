import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:path_provider_windows/path_provider_windows.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

/// Yahya Drive on Windows is portable: everything it keeps lives in one
/// folder beside the launcher, never in AppData or the shared temp folder.
///
/// The launcher (`YahyaDrive.exe`) unpacks the app into `runtime\` and
/// passes that folder as [homeVariable], and itself as [launcherVariable].
/// Started without the launcher, the folder holding the app is used.
abstract final class PortablePaths {
  static const String homeVariable = 'YAHYA_DRIVE_HOME';
  static const String launcherVariable = 'YAHYA_DRIVE_LAUNCHER';

  static bool get enabled => Platform.isWindows;
  static final _PortablePathProvider _provider = _PortablePathProvider();
  static final PortableSharedPreferencesStore _prefsStore = PortableSharedPreferencesStore();

  static String get home {
    final fromLauncher = Platform.environment[homeVariable];
    if (fromLauncher != null && fromLauncher.isNotEmpty) return fromLauncher;
    return p.dirname(Platform.resolvedExecutable);
  }

  /// What Open at login should start: the launcher, not the unpacked app
  /// whose folder changes with each version.
  static String get executable {
    final launcher = Platform.environment[launcherVariable];
    if (launcher != null && launcher.isNotEmpty) return launcher;
    return Platform.resolvedExecutable;
  }

  static String get data => p.join(home, 'data');
  static String get cache => p.join(home, 'cache');
  static String get temp => p.join(home, 'cache', 'temp');
  static String get downloads => p.join(home, 'downloads');

  /// Points path_provider and shared_preferences at the portable folder.
  /// Called before and after binding init, since plugin registration resets
  /// PathProviderPlatform.instance and SharedPreferencesStorePlatform.instance.
  static void install() {
    if (!enabled) return;
    if (!identical(PathProviderPlatform.instance, _provider)) {
      PathProviderPlatform.instance = _provider;
    }
    if (!identical(SharedPreferencesStorePlatform.instance, _prefsStore)) {
      SharedPreferencesStorePlatform.instance = _prefsStore;
    }
  }
}

/// File-backed [SharedPreferencesStorePlatform] writing to `shared_preferences.json`
/// inside [PortablePaths.data], compatible with `shared_preferences_windows`
/// without accessing its `@visibleForTesting` `pathProvider` member.
class PortableSharedPreferencesStore extends SharedPreferencesStorePlatform {
  PortableSharedPreferencesStore([this._filePath]);

  static const String _defaultPrefix = 'flutter.';

  final String Function()? _filePath;
  Map<String, Object>? _cache;

  File _file() => File(_filePath?.call() ?? p.join(PortablePaths.data, 'shared_preferences.json'));

  Map<String, Object> _readSync() {
    if (_cache case final cached?) return cached;
    final loaded = <String, Object>{};
    try {
      final file = _file();
      if (file.existsSync()) {
        final raw = file.readAsStringSync();
        if (raw.isNotEmpty) {
          final decoded = json.decode(raw);
          if (decoded is Map) {
            for (final entry in decoded.entries) {
              if (entry.key is String && entry.value != null) {
                loaded[entry.key as String] = entry.value as Object;
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[PortablePaths] Failed to read preferences: $e');
    }
    _cache = loaded;
    return loaded;
  }

  bool _writeSync(Map<String, Object> data) {
    final file = _file();
    final tmp = File('${file.path}.tmp');
    try {
      file.parent.createSync(recursive: true);
      tmp.writeAsStringSync(json.encode(data), flush: true);
      tmp.renameSync(file.path);
      return true;
    } catch (e) {
      debugPrint('[PortablePaths] Failed to write preferences: $e');
      try {
        if (tmp.existsSync()) tmp.deleteSync();
      } catch (_) {}
      return false;
    }
  }

  @override
  Future<bool> clear() => clearWithParameters(
    ClearParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
  );

  @override
  Future<bool> clearWithParameters(ClearParameters parameters) async {
    final filter = parameters.filter;
    final data = _readSync();
    data.removeWhere(
      (key, _) =>
          key.startsWith(filter.prefix) &&
          (filter.allowList == null || filter.allowList!.contains(key)),
    );
    return _writeSync(data);
  }

  @override
  Future<Map<String, Object>> getAll() => getAllWithParameters(
    GetAllParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
  );

  @override
  Future<Map<String, Object>> getAllWithParameters(GetAllParameters parameters) async {
    final filter = parameters.filter;
    final copy = Map<String, Object>.from(_readSync());
    copy.removeWhere(
      (key, _) =>
          !(key.startsWith(filter.prefix) &&
              (filter.allowList?.contains(key) ?? true)),
    );
    return copy;
  }

  @override
  Future<bool> remove(String key) async {
    final data = _readSync();
    data.remove(key);
    return _writeSync(data);
  }

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    final data = _readSync();
    data[key] = value;
    return _writeSync(data);
  }
}

class _PortablePathProvider extends PathProviderWindows {
  Future<String> _dir(String path) async {
    await Directory(path).create(recursive: true);
    return path;
  }

  @override
  Future<String?> getTemporaryPath() => _dir(PortablePaths.temp);

  @override
  Future<String?> getApplicationSupportPath() => _dir(PortablePaths.data);

  @override
  Future<String?> getApplicationDocumentsPath() => _dir(PortablePaths.data);

  @override
  Future<String?> getApplicationCachePath() => _dir(PortablePaths.cache);

  @override
  Future<String?> getDownloadsPath() => _dir(PortablePaths.downloads);

  @override
  Future<String> getPath(String folderID) async {
    throw UnimplementedError('PortablePaths overrides every path method directly');
  }
}

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:path_provider_windows/path_provider_windows.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_windows/shared_preferences_windows.dart';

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

  /// Points path_provider and shared_preferences_windows at the portable
  /// folder. Called before and after binding init, since plugin registration
  /// resets PathProviderPlatform.instance and shared_preferences creates its
  /// own PathProviderWindows instance.
  static void install() {
    if (!enabled) return;
    if (!identical(PathProviderPlatform.instance, _provider)) {
      PathProviderPlatform.instance = _provider;
    }
    final legacyPrefs = SharedPreferencesStorePlatform.instance;
    if (legacyPrefs is SharedPreferencesWindows && !identical(legacyPrefs.pathProvider, _provider)) {
      legacyPrefs.pathProvider = _provider;
    }
    final asyncPrefs = SharedPreferencesAsyncPlatform.instance;
    if (asyncPrefs is SharedPreferencesAsyncWindows && !identical(asyncPrefs.pathProvider, _provider)) {
      asyncPrefs.pathProvider = _provider;
    }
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

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'portable_paths.dart';

/// Adds or removes a "Yahya Drive" shortcut in Windows' `shell:sendto`
/// folder so right-clicking any file or folder in File Explorer -> Send to ->
/// Yahya Drive uploads it straight into the drive.
abstract final class WindowsSendTo {
  static const String shortcutName = 'Yahya Drive.lnk';

  static String? get _shortcutPath {
    if (!Platform.isWindows) return null;
    final appData = Platform.environment['APPDATA'];
    if (appData == null || appData.isEmpty) return null;
    return shortcutPathFor(appData);
  }

  /// Path to the SendTo shortcut under [appData].
  @visibleForTesting
  static String shortcutPathFor(String appData) =>
      p.join(appData, 'Microsoft', 'Windows', 'SendTo', shortcutName);

  /// Whether the "Yahya Drive" Send to entry currently exists.
  static Future<bool> isOn() async {
    final path = _shortcutPath;
    if (path == null) return false;
    try {
      return await File(path).exists();
    } catch (e) {
      debugPrint('[SendTo] $e');
      return false;
    }
  }

  /// Creates or removes the Windows Send to shortcut pointing at the portable
  /// launcher (or running executable in dev builds).
  static Future<void> set(bool on) async {
    final path = _shortcutPath;
    if (path == null) return;
    final file = File(path);
    if (!on) {
      if (await file.exists()) await file.delete();
      return;
    }
    final app = PortablePaths.executable;
    await file.parent.create(recursive: true);
    final result = await Process.run(
      'powershell',
      ['-NoProfile', '-NonInteractive', '-Command', powershellCreateScript(path, app)],
    );
    if (result.exitCode != 0) {
      throw ProcessException('powershell', const [], '${result.stderr}'.trim(), result.exitCode);
    }
  }

  /// Updates the Send to shortcut when already enabled so moving or updating
  /// YahyaDrive.exe keeps the shortcut target valid.
  static Future<void> refresh() async {
    if (!Platform.isWindows) return;
    try {
      if (await isOn()) await set(true);
    } catch (e) {
      debugPrint('[SendTo] $e');
    }
  }

  /// PowerShell snippet that creates or updates [shortcutPath] targeting [targetPath].
  @visibleForTesting
  static String powershellCreateScript(String shortcutPath, String targetPath) {
    String q(String value) => value.replaceAll("'", "''");
    final workDir = p.dirname(targetPath);
    return "\$ws = New-Object -ComObject WScript.Shell; "
        "\$sc = \$ws.CreateShortcut('${q(shortcutPath)}'); "
        "\$sc.TargetPath = '${q(targetPath)}'; "
        "\$sc.WorkingDirectory = '${q(workDir)}'; "
        "\$sc.IconLocation = '${q(targetPath)},0'; "
        "\$sc.Description = 'Upload to Yahya Drive'; "
        "\$sc.Save()";
  }
}

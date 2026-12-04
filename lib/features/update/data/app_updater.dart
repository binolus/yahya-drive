import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/desktop_tray.dart';
import '../../../core/config/app_config.dart';
import '../../../core/platform/portable_paths.dart';

/// A published Yahya Drive Windows release on GitHub.
@immutable
class UpdateRelease {
  const UpdateRelease({
    required this.version,
    required this.tagName,
    required this.downloadUrl,
    required this.htmlUrl,
    this.size,
    this.checksumsUrl,
    this.notes = '',
  });

  /// Semantic version without leading `v`, e.g. `1.1.0`.
  final String version;
  final String tagName;
  final Uri downloadUrl;
  final Uri htmlUrl;
  final int? size;
  final Uri? checksumsUrl;
  final String notes;
}

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

enum UpdateStatus {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  verifying,
  restarting,
  error,
}

@immutable
class UpdateState {
  const UpdateState({
    this.status = UpdateStatus.idle,
    this.release,
    this.receivedBytes = 0,
    this.totalBytes,
    this.error,
  });

  final UpdateStatus status;
  final UpdateRelease? release;
  final int receivedBytes;
  final int? totalBytes;
  final String? error;

  double? get progress {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return (receivedBytes / total).clamp(0.0, 1.0);
  }
}

/// Checks GitHub Releases for a newer portable Windows build of Yahya Drive,
/// downloads it to `YahyaDrive.exe.new`, verifies the `YDPAYLD1` trailer and
/// optional `SHA256SUMS.txt` digest, swaps it over the launcher, and restarts
/// with `--wait-pid` so the running app exits cleanly first.
abstract final class AppUpdater {
  static const String assetName = 'YahyaDrive.exe';
  static const String checksumsAssetName = 'SHA256SUMS.txt';
  static const String _magic = 'YDPAYLD1';
  static const int _versionLen = 16;
  static const int _trailerLen = _versionLen + 8 + 8;

  /// Path to the portable launcher (`YahyaDrive.exe`), or null when running
  /// outside the portable launcher (for example a `flutter run` dev build).
  static String? get launcherPath {
    if (!Platform.isWindows) return null;
    final path = Platform.environment[PortablePaths.launcherVariable];
    if (path == null || path.isEmpty) return null;
    return File(path).existsSync() ? path : null;
  }

  static bool get canSelfUpdate => launcherPath != null;

  /// Strips a leading `v` and build metadata (`+...`).
  static String normalizeVersion(String raw) {
    var v = raw.trim();
    if (v.startsWith('v') || v.startsWith('V')) v = v.substring(1);
    final plus = v.indexOf('+');
    if (plus != -1) v = v.substring(0, plus);
    return v;
  }

  /// Whether [candidate] is strictly newer than [current].
  static bool isNewerVersion(String current, String candidate) {
    final cur = _parseVersion(current);
    final next = _parseVersion(candidate);
    if (cur == null || next == null) return false;
    for (var i = 0; i < 3; i++) {
      if (next.parts[i] != cur.parts[i]) return next.parts[i] > cur.parts[i];
    }
    if (cur.preRelease == null && next.preRelease == null) return false;
    if (cur.preRelease != null && next.preRelease == null) return true;
    if (cur.preRelease == null && next.preRelease != null) return false;
    return next.preRelease!.compareTo(cur.preRelease!) > 0;
  }

  static ({List<int> parts, String? preRelease})? _parseVersion(String raw) {
    final clean = normalizeVersion(raw);
    if (clean.isEmpty) return null;
    final dash = clean.indexOf('-');
    final core = dash == -1 ? clean : clean.substring(0, dash);
    final pre = dash == -1 ? null : clean.substring(dash + 1);
    final pieces = core.split('.');
    if (pieces.isEmpty || pieces.length > 3) return null;
    final parts = <int>[];
    for (final piece in pieces) {
      final value = int.tryParse(piece);
      if (value == null || value < 0) return null;
      parts.add(value);
    }
    while (parts.length < 3) {
      parts.add(0);
    }
    return (parts: parts, preRelease: pre);
  }

  /// Extracts a Windows portable release from a GitHub Releases API JSON map.
  static UpdateRelease? parseReleaseJson(Map<String, dynamic> json) {
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final tagName = json['tag_name'];
    if (tagName is! String || tagName.trim().isEmpty) return null;
    final version = normalizeVersion(tagName);
    if (_parseVersion(version) == null) return null;

    final assets = json['assets'];
    if (assets is! List) return null;

    Uri? downloadUrl;
    int? size;
    Uri? checksumsUrl;
    for (final entry in assets) {
      if (entry is! Map) continue;
      final name = entry['name'];
      final rawUrl = entry['browser_download_url'];
      if (name is! String || rawUrl is! String) continue;
      final uri = Uri.tryParse(rawUrl);
      if (uri == null || uri.scheme != 'https') continue;
      if (name.toLowerCase() == assetName.toLowerCase()) {
        downloadUrl = uri;
        final rawSize = entry['size'];
        if (rawSize is int && rawSize > 0) size = rawSize;
      } else if (name.toLowerCase() == checksumsAssetName.toLowerCase()) {
        checksumsUrl = uri;
      }
    }
    if (downloadUrl == null) return null;

    final rawHtml = json['html_url'];
    final htmlUrl = (rawHtml is String ? Uri.tryParse(rawHtml) : null) ?? AppConfig.releasesPage;
    final notes = json['body'] is String ? (json['body'] as String).trim() : '';
    return UpdateRelease(
      version: version,
      tagName: tagName.trim(),
      downloadUrl: downloadUrl,
      htmlUrl: htmlUrl,
      size: size,
      checksumsUrl: checksumsUrl,
      notes: notes,
    );
  }

  /// Finds the SHA-256 hex digest for [fileName] inside a `SHA256SUMS.txt` file.
  static String? parseSha256Sums(String content, String fileName) {
    final wanted = fileName.toLowerCase();
    final linePattern = RegExp(r'^\s*([0-9a-fA-F]{64})\s+\*?(.+?)\s*$');
    for (final line in content.split(RegExp(r'\r?\n'))) {
      final match = linePattern.firstMatch(line);
      if (match == null) continue;
      final digest = match.group(1)!.toLowerCase();
      final candidate = match.group(2)!.trim().replaceAll('\\', '/');
      final baseName = candidate.split('/').last.toLowerCase();
      if (baseName == wanted) return digest;
    }
    return null;
  }

  /// Verifies that [file] is a valid PE executable carrying a well-formed
  /// `YDPAYLD1` portable payload trailer, and optionally checks its SHA-256.
  static Future<String> verifyPortableExe(File file, {String? expectedSha256}) async {
    if (!await file.exists()) {
      throw const UpdateException('Downloaded update file is missing.');
    }
    final length = await file.length();
    if (length < _trailerLen + 64) {
      throw const UpdateException('Downloaded file is too small to be Yahya Drive.');
    }

    final raf = await file.open();
    try {
      final header = await raf.read(2);
      if (header.length != 2 || header[0] != 0x4D || header[1] != 0x5A) {
        throw const UpdateException('Downloaded file is not a valid Windows executable.');
      }
      await raf.setPosition(length - _trailerLen);
      final trailer = await raf.read(_trailerLen);
      if (trailer.length != _trailerLen) {
        throw const UpdateException('Could not read the update payload trailer.');
      }
      final magic = ascii.decode(trailer.sublist(_versionLen + 8), allowInvalid: true);
      if (magic != _magic) {
        throw const UpdateException('Downloaded file is missing the Yahya Drive payload signature.');
      }
      for (var i = 0; i < _versionLen; i++) {
        final c = trailer[i];
        final isHex = (c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x66);
        if (!isHex) {
          throw const UpdateException('Downloaded file has a corrupted payload version.');
        }
      }
      final byteData = ByteData.sublistView(trailer, _versionLen, _versionLen + 8);
      final payloadSize = byteData.getUint64(0, Endian.little);
      if (payloadSize <= 0 || payloadSize + _trailerLen > length) {
        throw const UpdateException('Downloaded file has an invalid payload size.');
      }
    } finally {
      await raf.close();
    }

    final actualSha = (await sha256.bind(file.openRead()).first).toString().toLowerCase();
    if (expectedSha256 != null && actualSha != expectedSha256.toLowerCase()) {
      throw const UpdateException('SHA-256 verification failed; the download may be corrupted.');
    }
    return actualSha;
  }

  /// Atomically replaces [targetPath] with [stagedPath], keeping a `.old`
  /// backup for rollback if the second rename fails.
  static Future<void> swapExecutable(String targetPath, String stagedPath) async {
    final target = File(targetPath);
    final staged = File(stagedPath);
    final backup = File('$targetPath.old');
    if (!await staged.exists()) {
      throw const UpdateException('Staged update file is missing.');
    }
    if (await backup.exists()) {
      try {
        await backup.delete();
      } catch (_) {}
    }

    final hadTarget = await target.exists();
    if (hadTarget) {
      await target.rename(backup.path);
    }
    try {
      await staged.rename(target.path);
    } catch (e) {
      if (hadTarget && await backup.exists() && !await target.exists()) {
        try {
          await backup.rename(target.path);
        } catch (err) {
          debugPrint('[Updater] Rollback gagal: $err');
        }
      }
      throw UpdateException('Could not replace YahyaDrive.exe: $e');
    }
  }

  /// Checks GitHub Releases and returns the latest [UpdateRelease] if it is
  /// newer than [currentVersion], or null when already up to date.
  static Future<UpdateRelease?> checkLatest({String? currentVersion}) async {
    final current = currentVersion ?? await AppConfig.appVersion();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(AppConfig.releasesApi);
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      request.headers.set(HttpHeaders.userAgentHeader, 'YahyaDrive/$current');
      final response = await request.close().timeout(const Duration(seconds: 15));
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw UpdateException('GitHub returned HTTP ${response.statusCode}.');
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const UpdateException('Unexpected response from GitHub Releases.');
      }
      final release = parseReleaseJson(decoded);
      if (release == null) return null;
      return isNewerVersion(current, release.version) ? release : null;
    } on TimeoutException {
      throw const UpdateException('Timed out while checking GitHub Releases.');
    } on SocketException catch (e) {
      throw UpdateException('No internet connection: ${e.message}');
    } finally {
      client.close(force: true);
    }
  }

  static Future<String?> _fetchExpectedSha256(Uri checksumsUrl, String userAgent) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(checksumsUrl);
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      final response = await request.close().timeout(const Duration(seconds: 15));
      if (response.statusCode != HttpStatus.ok) {
        throw UpdateException('Could not download SHA256SUMS.txt (HTTP ${response.statusCode}).');
      }
      final content = await response.transform(utf8.decoder).join();
      return parseSha256Sums(content, assetName);
    } finally {
      client.close(force: true);
    }
  }

  /// Downloads [release] beside the launcher as `YahyaDrive.exe.new`, verifies
  /// it, swaps it into place, launches the new copy with `--wait-pid`, and
  /// calls [onBeforeExit] so this process exits cleanly.
  static Future<void> downloadAndInstall(
    UpdateRelease release, {
    void Function(int received, int? total)? onProgress,
    void Function()? onVerifying,
    void Function()? onRestarting,
    Future<void> Function()? onBeforeExit,
  }) async {
    final targetPath = launcherPath;
    if (targetPath == null) {
      throw const UpdateException('Auto-update is only available when running the portable YahyaDrive.exe.');
    }

    final current = await AppConfig.appVersion();
    final userAgent = 'YahyaDrive/$current';
    final expectedSha = release.checksumsUrl == null
        ? null
        : await _fetchExpectedSha256(release.checksumsUrl!, userAgent);

    final stagedPath = '$targetPath.new';
    final stagedFile = File(stagedPath);
    if (await stagedFile.exists()) {
      await stagedFile.delete();
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.getUrl(release.downloadUrl);
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      final response = await request.close().timeout(const Duration(seconds: 30));
      if (response.statusCode != HttpStatus.ok) {
        throw UpdateException('Download failed with HTTP ${response.statusCode}.');
      }
      final total = response.contentLength > 0 ? response.contentLength : release.size;
      var received = 0;
      onProgress?.call(0, total);

      final sink = stagedFile.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(received, total);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      onVerifying?.call();
      await verifyPortableExe(stagedFile, expectedSha256: expectedSha);
      await swapExecutable(targetPath, stagedPath);
    } catch (_) {
      if (await stagedFile.exists()) {
        try {
          await stagedFile.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close(force: true);
    }

    onRestarting?.call();
    await Process.start(
      targetPath,
      ['--wait-pid', '$pid'],
      mode: ProcessStartMode.detached,
    );
    await (onBeforeExit ?? DesktopTray.quit)();
  }
}

class AppUpdateController extends Notifier<UpdateState> {
  @override
  UpdateState build() => const UpdateState();

  Future<void> check() async {
    if (state.status == UpdateStatus.checking ||
        state.status == UpdateStatus.downloading ||
        state.status == UpdateStatus.verifying ||
        state.status == UpdateStatus.restarting) {
      return;
    }
    state = const UpdateState(status: UpdateStatus.checking);
    try {
      final release = await AppUpdater.checkLatest();
      state = release == null
          ? const UpdateState(status: UpdateStatus.upToDate)
          : UpdateState(status: UpdateStatus.available, release: release);
    } catch (e) {
      debugPrint('[Update] Check failed: $e');
      state = UpdateState(status: UpdateStatus.error, error: '$e');
    }
  }

  Future<void> install() async {
    final release = state.release;
    if (release == null) return;
    if (state.status == UpdateStatus.downloading ||
        state.status == UpdateStatus.verifying ||
        state.status == UpdateStatus.restarting) {
      return;
    }
    state = UpdateState(
      status: UpdateStatus.downloading,
      release: release,
      totalBytes: release.size,
    );
    var lastReport = DateTime.fromMillisecondsSinceEpoch(0);
    try {
      await AppUpdater.downloadAndInstall(
        release,
        onProgress: (received, total) {
          final now = DateTime.now();
          if (received == total || now.difference(lastReport) >= const Duration(milliseconds: 120)) {
            lastReport = now;
            state = UpdateState(
              status: UpdateStatus.downloading,
              release: release,
              receivedBytes: received,
              totalBytes: total,
            );
          }
        },
        onVerifying: () {
          state = UpdateState(
            status: UpdateStatus.verifying,
            release: release,
            receivedBytes: state.receivedBytes,
            totalBytes: state.totalBytes,
          );
        },
        onRestarting: () {
          state = UpdateState(
            status: UpdateStatus.restarting,
            release: release,
            receivedBytes: state.receivedBytes,
            totalBytes: state.totalBytes,
          );
        },
      );
    } catch (e) {
      debugPrint('[Update] Install failed: $e');
      state = UpdateState(
        status: UpdateStatus.error,
        release: release,
        error: '$e',
      );
    }
  }
}

final appUpdateProvider = NotifierProvider<AppUpdateController, UpdateState>(
  AppUpdateController.new,
);

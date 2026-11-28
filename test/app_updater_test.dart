import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:telegrive/features/update/data/app_updater.dart';

Uint8List _fakePortableExe({
  String versionHex = '0123456789abcdef',
  int payloadBytes = 128,
  String magic = 'YDPAYLD1',
  bool peHeader = true,
}) {
  final header = Uint8List(64);
  if (peHeader) {
    header[0] = 0x4D; // 'M'
    header[1] = 0x5A; // 'Z'
  }
  final payload = Uint8List(payloadBytes);
  for (var i = 0; i < payload.length; i++) {
    payload[i] = i & 0xFF;
  }
  final sizeBytes = ByteData(8)..setUint64(0, payloadBytes, Endian.little);
  final out = BytesBuilder()
    ..add(header)
    ..add(payload)
    ..add(ascii.encode(versionHex))
    ..add(sizeBytes.buffer.asUint8List())
    ..add(ascii.encode(magic));
  return out.toBytes();
}

void main() {
  group('AppUpdater version comparison', () {
    test('detects newer semver releases and ignores prefixes/build metadata', () {
      expect(AppUpdater.isNewerVersion('1.0.0', '1.1.0'), isTrue);
      expect(AppUpdater.isNewerVersion('1.0.0+1', 'v1.0.1'), isTrue);
      expect(AppUpdater.isNewerVersion('1.1.0', '2.0.0'), isTrue);
      expect(AppUpdater.isNewerVersion('1.1.0', '1.1.0'), isFalse);
      expect(AppUpdater.isNewerVersion('1.1.0', '1.0.9'), isFalse);
      expect(AppUpdater.isNewerVersion('1.1.0-beta.1', '1.1.0'), isTrue);
      expect(AppUpdater.isNewerVersion('1.1.0', '1.1.0-beta.1'), isFalse);
      expect(AppUpdater.isNewerVersion('unknown', '1.1.0'), isFalse);
    });
  });

  group('AppUpdater release & checksum parsing', () {
    test('parses valid GitHub Release JSON with YahyaDrive.exe and SHA256SUMS.txt', () {
      final release = AppUpdater.parseReleaseJson({
        'tag_name': 'v1.1.0',
        'draft': false,
        'prerelease': false,
        'html_url': 'https://github.com/binolus/yahya-drive/releases/tag/v1.1.0',
        'body': '- Auto-update\n- Ctrl+V paste',
        'assets': [
          {
            'name': 'YahyaDrive.exe',
            'size': 52000000,
            'browser_download_url':
                'https://github.com/binolus/yahya-drive/releases/download/v1.1.0/YahyaDrive.exe',
          },
          {
            'name': 'SHA256SUMS.txt',
            'size': 82,
            'browser_download_url':
                'https://github.com/binolus/yahya-drive/releases/download/v1.1.0/SHA256SUMS.txt',
          },
        ],
      });

      expect(release, isNotNull);
      expect(release!.version, '1.1.0');
      expect(release.size, 52000000);
      expect(release.checksumsUrl, isNotNull);
      expect(release.notes, contains('Auto-update'));
    });

    test('ignores drafts, prereleases, and non-HTTPS download URLs', () {
      expect(
        AppUpdater.parseReleaseJson({
          'tag_name': 'v1.2.0',
          'prerelease': true,
          'assets': [
            {
              'name': 'YahyaDrive.exe',
              'browser_download_url': 'https://example.com/YahyaDrive.exe',
            },
          ],
        }),
        isNull,
      );
      expect(
        AppUpdater.parseReleaseJson({
          'tag_name': 'v1.2.0',
          'assets': [
            {
              'name': 'YahyaDrive.exe',
              'browser_download_url': 'http://example.com/YahyaDrive.exe',
            },
          ],
        }),
        isNull,
      );
    });

    test('parses SHA256SUMS.txt entries with or without asterisk and path prefix', () {
      final digest = 'a' * 64;
      final other = 'b' * 64;
      final sums = '$other  other.zip\n$digest *dist/YahyaDrive.exe\n';
      expect(AppUpdater.parseSha256Sums(sums, 'YahyaDrive.exe'), digest);
      expect(AppUpdater.parseSha256Sums(sums, 'missing.exe'), isNull);
    });
  });

  group('AppUpdater verification and atomic swap', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('yahya_update_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('accepts valid PE + YDPAYLD1 trailer + matching SHA-256', () async {
      final bytes = _fakePortableExe();
      final file = File(p.join(tempDir.path, 'YahyaDrive.exe.new'));
      await file.writeAsBytes(bytes);
      final expected = sha256.convert(bytes).toString();

      final actual = await AppUpdater.verifyPortableExe(file, expectedSha256: expected);
      expect(actual, expected);
    });

    test('rejects wrong magic, non-PE header, and mismatched SHA-256', () async {
      final badMagic = File(p.join(tempDir.path, 'bad_magic.exe'));
      await badMagic.writeAsBytes(_fakePortableExe(magic: 'NOPE1234'));
      await expectLater(
        AppUpdater.verifyPortableExe(badMagic),
        throwsA(isA<UpdateException>()),
      );

      final notPe = File(p.join(tempDir.path, 'not_pe.exe'));
      await notPe.writeAsBytes(_fakePortableExe(peHeader: false));
      await expectLater(
        AppUpdater.verifyPortableExe(notPe),
        throwsA(isA<UpdateException>()),
      );

      final valid = File(p.join(tempDir.path, 'valid.exe'));
      await valid.writeAsBytes(_fakePortableExe());
      await expectLater(
        AppUpdater.verifyPortableExe(valid, expectedSha256: '0' * 64),
        throwsA(isA<UpdateException>()),
      );
    });

    test('swaps staged exe over target and leaves .old backup', () async {
      final target = File(p.join(tempDir.path, 'YahyaDrive.exe'));
      final staged = File(p.join(tempDir.path, 'YahyaDrive.exe.new'));
      await target.writeAsString('old-binary');
      await staged.writeAsString('new-binary');

      await AppUpdater.swapExecutable(target.path, staged.path);

      expect(await target.readAsString(), 'new-binary');
      expect(await File('${target.path}.old').readAsString(), 'old-binary');
      expect(await staged.exists(), isFalse);
    });
  });
}

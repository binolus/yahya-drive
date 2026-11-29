import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telegrive/core/platform/windows_send_to.dart';
import 'package:telegrive/features/files/data/desktop_upload_intake.dart';
import 'package:telegrive/infrastructure/telegram/instance_lock.dart';

void main() {
  group('WindowsSendTo', () {
    test('builds SendTo shortcut path under APPDATA', () {
      final path = WindowsSendTo.shortcutPathFor(r'C:\Users\demo\AppData\Roaming');
      expect(path, endsWith(r'Microsoft\Windows\SendTo\Yahya Drive.lnk'));
    });

    test('escapes single quotes in PowerShell shortcut script', () {
      final script = WindowsSendTo.powershellCreateScript(
        r"C:\Users\O'Brien\AppData\Roaming\Microsoft\Windows\SendTo\Yahya Drive.lnk",
        r"D:\Apps\Yahya's Drive\YahyaDrive.exe",
      );
      expect(script, contains("O''Brien"));
      expect(script, contains("Yahya''s Drive"));
      expect(script, contains("WScript.Shell"));
      expect(script, contains("CreateShortcut"));
    });
  });

  group('DesktopUploadIntake', () {
    test('extractPaths filters flags and non-existent paths', () {
      final existing = {r'C:\a.txt', r'D:\folder'};
      final paths = DesktopUploadIntake.extractPaths(
        ['--hidden', '--wait-pid', '1234', r'C:\a.txt', r'C:\missing.txt', r'D:\folder'],
        exists: existing.contains,
      );
      expect(paths, [r'C:\a.txt', r'D:\folder']);
    });

    test('provider queues and drains paths', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(desktopUploadIntakeProvider.notifier).add([r'C:\a.txt', '  ', r'C:\b.pdf']);
      expect(container.read(desktopUploadIntakeProvider), [r'C:\a.txt', r'C:\b.pdf']);

      final taken = container.read(desktopUploadIntakeProvider.notifier).take();
      expect(taken, [r'C:\a.txt', r'C:\b.pdf']);
      expect(container.read(desktopUploadIntakeProvider), isEmpty);
    });
  });

  group('InstanceLock wake protocol', () {
    test('round-trips plain show message', () {
      final raw = InstanceLock.encodeWakeMessage();
      expect(raw, 'show');
      final parsed = InstanceLock.parseWakeMessage(raw);
      expect(parsed, (show: true, paths: const <String>[]));
    });

    test('round-trips upload paths payload', () {
      final raw = InstanceLock.encodeWakeMessage([r'C:\foo bar.txt', r'D:\Photos']);
      final parsed = InstanceLock.parseWakeMessage(raw);
      expect(parsed?.show, isTrue);
      expect(parsed?.paths, [r'C:\foo bar.txt', r'D:\Photos']);
    });

    test('ignores invalid lines', () {
      expect(InstanceLock.parseWakeMessage(''), isNull);
      expect(InstanceLock.parseWakeMessage('not-json'), isNull);
      expect(InstanceLock.parseWakeMessage('{"action":"other"}'), isNull);
    });
  });
}

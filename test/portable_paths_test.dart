import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences_platform_interface/types.dart';
import 'package:telegrive/core/platform/portable_paths.dart';

void main() {
  test('PortableSharedPreferencesStore persists values to JSON file and reloads', () async {
    final dir = await Directory.systemTemp.createTemp('yahya_drive_prefs_');
    addTearDown(() => dir.delete(recursive: true));
    final prefsPath = p.join(dir.path, 'shared_preferences.json');

    final store = PortableSharedPreferencesStore(() => prefsPath);
    expect(await store.getAll(), isEmpty);

    await store.setValue('String', 'flutter.language', 'id');
    await store.setValue('Int', 'flutter.accent_color', 2);
    await store.setValue('Bool', 'flutter.true_black', true);
    await store.setValue('StringList', 'flutter.recent', ['a', 'b']);

    final raw = json.decode(File(prefsPath).readAsStringSync()) as Map<String, dynamic>;
    expect(raw['flutter.language'], 'id');
    expect(raw['flutter.accent_color'], 2);
    expect(File('$prefsPath.tmp').existsSync(), isFalse);

    // Reload via a fresh store instance backed by the same file.
    final reopened = PortableSharedPreferencesStore(() => prefsPath);
    final loaded = await reopened.getAll();
    expect(loaded['flutter.language'], 'id');
    expect(loaded['flutter.accent_color'], 2);
    expect(loaded['flutter.true_black'], isTrue);
    expect(loaded['flutter.recent'], ['a', 'b']);

    await reopened.remove('flutter.accent_color');
    expect((await reopened.getAll()).containsKey('flutter.accent_color'), isFalse);

    await reopened.clearWithParameters(
      ClearParameters(
        filter: PreferencesFilter(prefix: 'flutter.', allowList: {'flutter.language'}),
      ),
    );
    final afterAllowClear = await reopened.getAll();
    expect(afterAllowClear.containsKey('flutter.language'), isFalse);
    expect(afterAllowClear.containsKey('flutter.true_black'), isTrue);

    await reopened.clear();
    expect(await reopened.getAll(), isEmpty);
  });
}

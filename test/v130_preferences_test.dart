import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telegrive/app/theme/app_theme.dart';
import 'package:telegrive/app/theme/tokens.dart';
import 'package:telegrive/core/l10n/app_strings.dart';
import 'package:telegrive/features/settings/data/settings_providers.dart';
import 'package:telegrive/infrastructure/storage/preferences.dart';

void main() {
  test('appearance and language preferences persist', () async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final shared = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(shared)],
    );
    addTearDown(container.dispose);

    final prefs = container.read(preferencesProvider);
    expect(prefs.accentColor, 0);
    expect(prefs.trueBlack, isFalse);
    expect(prefs.language, 'system');

    await prefs.setAccentColor(2);
    await prefs.setTrueBlack(true);
    await prefs.setCompactDensity(true);
    await prefs.setLanguage('id');

    final reread = Preferences(await SharedPreferences.getInstance());
    expect(reread.accentColor, 2);
    expect(reread.trueBlack, isTrue);
    expect(reread.compactDensity, isTrue);
    expect(reread.language, 'id');
  });

  test('providers reflect preferences', () async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({'language': 'id', 'accent_color': 3});
    final shared = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(shared)],
    );
    addTearDown(container.dispose);

    expect(container.read(languageProvider), 'id');
    expect(container.read(accentColorProvider), 3);
    expect(container.read(trueBlackProvider), isFalse);

    container.read(languageProvider.notifier).set('en');
    expect(container.read(languageProvider), 'en');
    container.read(accentColorProvider.notifier).set(1);
    expect(container.read(accentColorProvider), 1);
  });

  test('AppStrings translates known strings and falls back to source text', () {
    expect(AppStrings(AppStrings.indonesian).translate('Home'), 'Beranda');
    expect(AppStrings(AppStrings.indonesian).translate('Changelog'), 'Catatan perubahan');
    expect(AppStrings(AppStrings.english).translate('Home'), 'Home');
    expect(AppStrings(AppStrings.indonesian).translate('a string never seen'), 'a string never seen');
  });

  test('AppTheme applies accent, OLED and compact choices', () {
    final light = AppTheme.light(accentIndex: 1, compact: true);
    expect(light.extension<AppColors>()!.accent, AppTheme.accents[1]);
    expect(light.visualDensity, VisualDensity.compact);

    final dark = AppTheme.dark(accentIndex: 2, trueBlack: true, compact: false);
    expect(dark.extension<AppColors>()!.accent, AppTheme.darkAccents[2]);
    expect(dark.extension<AppColors>()!.bg, Colors.black);
    expect(dark.visualDensity, VisualDensity.standard);
  });
}

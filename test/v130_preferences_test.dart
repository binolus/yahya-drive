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
    expect(prefs.designPreset, DesignPreset.yahya);
    expect(prefs.language, 'system');

    await prefs.setAccentColor(2);
    await prefs.setTrueBlack(true);
    await prefs.setCompactDensity(true);
    await prefs.setDesignPreset(DesignPreset.linear);
    await prefs.setLanguage('id');

    final reread = Preferences(await SharedPreferences.getInstance());
    expect(reread.accentColor, 2);
    expect(reread.trueBlack, isTrue);
    expect(reread.compactDensity, isTrue);
    expect(reread.designPreset, DesignPreset.linear);
    expect(reread.language, 'id');
  });

  test('providers reflect preferences', () async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({
      'language': 'id',
      'accent_color': 3,
      'design_preset': 'ibm',
    });
    final shared = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(shared)],
    );
    addTearDown(container.dispose);

    expect(container.read(languageProvider), 'id');
    expect(container.read(accentColorProvider), 3);
    expect(container.read(trueBlackProvider), isFalse);
    expect(container.read(designPresetProvider), DesignPreset.ibm);

    container.read(languageProvider.notifier).set('en');
    expect(container.read(languageProvider), 'en');
    container.read(accentColorProvider.notifier).set(1);
    expect(container.read(accentColorProvider), 1);
    container.read(designPresetProvider.notifier).set(DesignPreset.cal);
    expect(container.read(designPresetProvider), DesignPreset.cal);
  });

  test('AppStrings translates static, dynamic and missing strings', () {
    final id = AppStrings(AppStrings.indonesian);
    expect(id.translate('Home'), 'Beranda');
    expect(id.translate('Changelog'), 'Catatan perubahan');
    expect(id.translate('Design style'), 'Gaya desain');
    expect(id.translate('Upstream Telegrive on GitHub'), 'Telegrive upstream di GitHub');
    expect(
      id.translate('Version 1.4.0 is the latest · Tap to check again'),
      'Versi 1.4.0 adalah yang terbaru · Ketuk untuk memeriksa lagi',
    );
    expect(id.translate('"Budget.xlsx" is already in Home'), '"Budget.xlsx" sudah ada di Home');
    expect(id.translate('Downloading v1.4.0…'), 'Mengunduh v1.4.0…');
    expect(id.translate('Update available: v1.4.0'), 'Pembaruan tersedia: v1.4.0');
    expect(id.translate('Current version: v1.4.0'), 'Versi saat ini: v1.4.0');
    expect(id.translate('Applying v1.4.1'), 'Menerapkan v1.4.1');
    expect(id.translate('3 of 10'), '3 dari 10');
    expect(id.translate('12 MB of 50 MB'), '12 MB dari 50 MB');
    expect(
      id.translate("You're on mobile data. This uses 12 MB of it."),
      'Anda menggunakan data seluler. Ini memakai 12 MB.',
    );
    expect(
      id.translate('Couldn\'t move "Vacation" to the top of Albums: offline'),
      'Tidak dapat memindahkan "Vacation" ke atas Album: offline',
    );
    expect(id.translate('A list of things'), 'A list of things');
    expect(AppStrings(AppStrings.english).translate('Home'), 'Home');
    expect(id.translate('a string never seen'), 'a string never seen');
    for (final entry in AppStrings.indonesianStrings.entries) {
      expect(entry.key.contains(r'$'), isFalse, reason: 'Unresolved key: ${entry.key}');
    }
  });

  test('AppTheme applies accent, OLED, compact and all 4 design presets', () {
    final light = AppTheme.light(accentIndex: 1, compact: true);
    expect(light.extension<AppColors>()!.accent, AppTheme.accents[1]);
    expect(light.visualDensity, VisualDensity.compact);

    final dark = AppTheme.dark(accentIndex: 2, trueBlack: true, compact: false);
    expect(dark.extension<AppColors>()!.accent, AppTheme.darkAccents[2]);
    expect(dark.extension<AppColors>()!.bg, Colors.black);
    expect(dark.visualDensity, VisualDensity.standard);

    for (final preset in DesignPreset.values) {
      final l = AppTheme.light(preset: preset);
      final d = AppTheme.dark(preset: preset);
      final oled = AppTheme.dark(preset: preset, trueBlack: true);
      expect(l.extension<AppRadii>(), AppRadii.forPreset(preset));
      expect(d.extension<AppRadii>(), AppRadii.forPreset(preset));
      expect(oled.extension<AppColors>()!.bg, Colors.black);
      // Primary foreground must stay legible against primary background.
      expect(
        (d.colorScheme.primary.computeLuminance() - d.colorScheme.onPrimary.computeLuminance()).abs(),
        greaterThan(0.4),
      );
      // Cal.com monochrome preset must not leak hardcoded blue into container/inverse tokens.
      if (preset == DesignPreset.cal) {
        expect(l.colorScheme.onPrimaryContainer, isNot(const Color(0xFF12307F)));
        expect(l.colorScheme.inversePrimary, isNot(const Color(0xFF8FA9FF)));
        expect(d.colorScheme.inversePrimary, isNot(const Color(0xFF2356E0)));
      }
    }
  });
}

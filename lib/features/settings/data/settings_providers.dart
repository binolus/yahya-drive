import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/config/app_config.dart';
import '../../../infrastructure/notifications/app_notifications.dart';
import '../../../infrastructure/storage/preferences.dart';
import '../../space/data/phone_usage.dart';

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(preferencesProvider).themeMode;

  void set(ThemeMode mode) {
    state = mode;
    ref.read(preferencesProvider).setThemeMode(mode);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class LanguageNotifier extends Notifier<String> {
  @override
  String build() => ref.watch(preferencesProvider).language;

  void set(String value) {
    state = value;
    ref.read(preferencesProvider).setLanguage(value);
  }
}

final languageProvider = NotifierProvider<LanguageNotifier, String>(
  LanguageNotifier.new,
);

class AccentColorNotifier extends Notifier<int> {
  @override
  int build() => ref.watch(preferencesProvider).accentColor;

  void set(int index) {
    state = index;
    ref.read(preferencesProvider).setAccentColor(index);
  }
}

final accentColorProvider = NotifierProvider<AccentColorNotifier, int>(
  AccentColorNotifier.new,
);

class TrueBlackNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(preferencesProvider).trueBlack;

  void set(bool on) {
    state = on;
    ref.read(preferencesProvider).setTrueBlack(on);
  }
}

final trueBlackProvider = NotifierProvider<TrueBlackNotifier, bool>(
  TrueBlackNotifier.new,
);

class CompactDensityNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(preferencesProvider).compactDensity;

  void set(bool on) {
    state = on;
    ref.read(preferencesProvider).setCompactDensity(on);
  }
}

final compactDensityProvider = NotifierProvider<CompactDensityNotifier, bool>(
  CompactDensityNotifier.new,
);

class DesignPresetNotifier extends Notifier<DesignPreset> {
  @override
  DesignPreset build() => ref.watch(preferencesProvider).designPreset;

  void set(DesignPreset preset) {
    state = preset;
    ref.read(preferencesProvider).setDesignPreset(preset);
  }
}

final designPresetProvider = NotifierProvider<DesignPresetNotifier, DesignPreset>(
  DesignPresetNotifier.new,
);

/// Everything Telegrive keeps on this phone, as Space adds it up.
final cacheSizeProvider = FutureProvider.autoDispose<int>(
  (ref) async => (await ref.watch(phoneUsageProvider.future)).total,
);

/// Whether Telegrive may post notifications. Settings reads it again each
/// time the app comes back, since it is changed in the system's settings.
final notificationsEnabledProvider = FutureProvider.autoDispose<bool>(
  (ref) => AppNotifications.enabled(),
);

/// This build's version, as About shows it.
final appVersionProvider = FutureProvider<String>((ref) => AppConfig.appVersion());

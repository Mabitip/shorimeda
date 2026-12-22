import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/localization/app_localizations.dart';
import 'core_providers.dart';

final localeProvider = NotifierProvider<LocaleNotifier, AppLanguage>(
  LocaleNotifier.new,
);

class LocaleNotifier extends Notifier<AppLanguage> {
  @override
  AppLanguage build() {
    final saved = ref.read(localCacheServiceProvider).getLanguageCode();
    return AppLanguage.fromCode(saved);
  }

  Future<void> setLanguage(AppLanguage language) async {
    state = language;
    await ref.read(localCacheServiceProvider).setLanguageCode(language.code);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final saved = ref.read(localCacheServiceProvider).getThemeMode();
    return switch (saved) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await ref.read(localCacheServiceProvider).setThemeMode(raw);
  }
}

final selectedCityProvider = NotifierProvider<SelectedCityNotifier, String>(
  SelectedCityNotifier.new,
);

class SelectedCityNotifier extends Notifier<String> {
  @override
  String build() {
    return ref.read(localCacheServiceProvider).getSelectedCity();
  }

  Future<void> setCity(String city) async {
    state = city;
    await ref.read(localCacheServiceProvider).setSelectedCity(city);
  }
}

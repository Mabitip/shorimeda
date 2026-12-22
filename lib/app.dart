import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'config/app_router.dart';
import 'core/localization/app_localizations.dart';
import 'core/theme/shiromeda_theme.dart';
import 'providers/locale_provider.dart';

class ShiromedaApp extends ConsumerWidget {
  const ShiromedaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final language = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);

    // MaterialLocalizations supports 'en' and 'am' natively; map 'om' and 'ti'
    // to 'en' for Material widgets while AppStrings renders localized copy.
    final materialLocale = language == AppLanguage.amharic
        ? const Locale('am')
        : const Locale('en');

    return MaterialApp.router(
      title: 'Shiromeda',
      debugShowCheckedModeBanner: false,
      theme: ShiromedaTheme.light,
      darkTheme: ShiromedaTheme.dark,
      themeMode: themeMode,
      locale: materialLocale,
      supportedLocales: const [Locale('en'), Locale('am')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}

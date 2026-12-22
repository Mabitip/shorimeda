import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../providers/settings_providers.dart';
import '../widgets/settings_section.dart';

class LanguageSettingsScreen extends ConsumerWidget {
  const LanguageSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeLang = ref.watch(localeProvider);
    final strings = AppStrings(activeLang);
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;
    final userSettings = ref.watch(settingsProvider).settings;
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(title: Text(strings.languageTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SettingsSection(
            title: 'Select Application Language',
            children: [
              RadioGroup<AppLanguage>(
                groupValue: activeLang,
                onChanged: (val) async {
                  if (val == null) return;
                  await ref.read(localeProvider.notifier).setLanguage(val);
                  if (isAuthenticated) {
                    await ref.read(settingsProvider.notifier).update(
                          userSettings.copyWith(preferredLanguage: val.code),
                        );
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Language changed to ${val.label}'),
                      ),
                    );
                  }
                },
                child: Column(
                  children: [
                    for (var i = 0; i < AppLanguage.values.length; i++) ...[
                      if (i > 0) const Divider(),
                      RadioListTile<AppLanguage>(
                        value: AppLanguage.values[i],
                        title: Text(
                          AppLanguage.values[i].label,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        subtitle: Text(
                          _nativeSubtitle(AppLanguage.values[i]),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Language changes take effect across the entire app immediately and are saved on your device.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.secondaryText,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  String _nativeSubtitle(AppLanguage lang) => switch (lang) {
        AppLanguage.english => 'Default interface language',
        AppLanguage.amharic => 'Amharic (አማርኛ)',
        AppLanguage.afaanOromoo => 'Afaan Oromo',
        AppLanguage.tigrinya => 'Tigrinya (ትግርኛ)',
      };
}

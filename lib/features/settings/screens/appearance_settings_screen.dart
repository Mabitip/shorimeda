import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../providers/settings_providers.dart';
import '../widgets/settings_section.dart';

class AppearanceSettingsScreen extends ConsumerWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final strings = AppStrings(ref.watch(localeProvider));
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(title: Text(strings.themeTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SettingsSection(
            title: 'Theme Preference',
            children: [
              RadioGroup<ThemeMode>(
                groupValue: themeMode,
                onChanged: (val) async {
                  if (val == null) return;
                  await ref.read(themeModeProvider.notifier).setThemeMode(val);
                },
                child: Column(
                  children: [
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.light,
                      title: const Text(
                        'Light Theme (Default)',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        'Clean white background with Deep Green & Gold identity',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const Divider(),
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.dark,
                      title: const Text(
                        'Dark Theme',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        'Low-glare dark surfaces for night browsing',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const Divider(),
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.system,
                      title: const Text(
                        'System Default',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        'Match your Android device display setting',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Your appearance preference is saved locally on your device.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.secondaryText,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

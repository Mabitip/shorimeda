import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../config/api_config.dart';
import '../../../core/localization/app_localizations.dart';
import '../providers/settings_providers.dart';
import '../widgets/settings_header.dart';
import '../widgets/settings_section.dart';
import '../widgets/settings_tile.dart';

class GuestSettingsScreen extends ConsumerWidget {
  const GuestSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeLang = ref.watch(localeProvider);
    final strings = AppStrings(activeLang);
    final themeMode = ref.watch(themeModeProvider);

    final themeLabel = switch (themeMode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'System Default',
    };

    return Scaffold(
      appBar: AppBar(title: Text(strings.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const GuestSettingsHeader(),
          const SizedBox(height: 18),

          SettingsSection(
            title: 'General App Settings',
            children: [
              SettingsTile(
                icon: Icons.language_rounded,
                title: strings.languageTitle,
                subtitle: 'English, Amharic, Afaan Oromo, Tigrinya',
                trailingText: activeLang.label,
                onTap: () => context.push('/settings/language'),
              ),
              SettingsTile(
                icon: Icons.palette_outlined,
                title: strings.themeTitle,
                subtitle: 'Light theme, Dark theme, or System default',
                trailingText: themeLabel,
                onTap: () => context.push('/settings/appearance'),
              ),
              SettingsTile(
                icon: Icons.notifications_none_rounded,
                title: 'Notification Preferences',
                subtitle: 'Promotional alerts and general announcements',
                onTap: () => context.push('/settings/notifications'),
              ),
            ],
          ),
          const SizedBox(height: 18),

          SettingsSection(
            title: 'Support',
            children: [
              SettingsTile(
                icon: Icons.support_agent_rounded,
                title: 'Contact Customer Support',
                subtitle: 'Reach our Addis Ababa support team',
                onTap: () => context.push('/support'),
              ),
              SettingsTile(
                icon: Icons.feedback_outlined,
                title: 'Submit General Feedback',
                subtitle: 'Share suggestions to improve Shiromeda',
                onTap: () => context.push('/support'),
              ),
              SettingsTile(
                icon: Icons.bug_report_outlined,
                title: 'Report Application Issue',
                subtitle: 'Let us know if something is not working',
                onTap: () => context.push('/support'),
              ),
              SettingsTile(
                icon: Icons.help_outline_rounded,
                title: 'Frequently Asked Questions',
                onTap: () => context.push('/support'),
              ),
            ],
          ),
          const SizedBox(height: 18),

          SettingsSection(
            title: 'App Information',
            children: [
              SettingsTile(
                icon: Icons.info_outline_rounded,
                title: strings.aboutShiromeda,
                onTap: () => context.push('/settings/about'),
              ),
              const SettingsTile(
                icon: Icons.verified_outlined,
                title: 'App Version',
                trailingText: 'v1.0.0',
              ),
              SettingsTile(
                icon: Icons.privacy_tip_outlined,
                title: strings.privacyPolicy,
                onTap: () => context.push('/info/privacy'),
              ),
              SettingsTile(
                icon: Icons.description_outlined,
                title: strings.termsAndConditions,
                onTap: () => context.push('/info/terms'),
              ),
              SettingsTile(
                icon: Icons.help_center_outlined,
                title: 'Help Center',
                onTap: () => context.push('/support'),
              ),
              SettingsTile(
                icon: Icons.share_outlined,
                title: 'Share Shiromeda App',
                onTap: () => SharePlus.instance.share(
                  ShareParams(
                    text:
                        'Discover authentic Ethiopian cultural fashion on Shiromeda: ${ApiConfig.baseUrl}',
                  ),
                ),
              ),
              SettingsTile(
                icon: Icons.star_outline_rounded,
                title: 'Rate Shiromeda',
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Thank you for rating Shiromeda!'),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

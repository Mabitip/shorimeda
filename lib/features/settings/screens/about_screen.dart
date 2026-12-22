import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../config/api_config.dart';
import '../../../widgets/shiromeda_logo.dart';
import '../widgets/settings_section.dart';
import '../widgets/settings_tile.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About Shiromeda')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const ShiromedaLogo(size: 64, showWordmark: false),
                  const SizedBox(height: 12),
                  Text(
                    'Shiromeda',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ethiopian Cultural Fashion Marketplace',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Shiromeda connects artisans, boutiques, and shoppers across Ethiopia for authentic Habesha Kemis, traditional attire, filigree jewelry, and handcrafted cultural goods.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SettingsSection(
            title: 'Application Details',
            children: [
              const SettingsTile(
                icon: Icons.info_outline_rounded,
                title: 'App Version',
                trailingText: 'v1.0.0',
              ),
              SettingsTile(
                icon: Icons.share_outlined,
                title: 'Share Shiromeda App',
                subtitle: 'Invite friends and artisans to Shiromeda',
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
                subtitle: 'Share your experience with our marketplace',
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Thank you for supporting Shiromeda!',
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsSection(
            title: 'Legal & Licenses',
            children: [
              SettingsTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy Policy',
                onTap: () => context.push('/info/privacy'),
              ),
              SettingsTile(
                icon: Icons.description_outlined,
                title: 'Terms & Conditions',
                onTap: () => context.push('/info/terms'),
              ),
              SettingsTile(
                icon: Icons.article_outlined,
                title: 'Open-Source Licenses',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Shiromeda',
                  applicationVersion: '1.0.0',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

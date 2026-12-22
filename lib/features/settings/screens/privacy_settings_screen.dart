import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/settings_providers.dart';
import '../widgets/settings_section.dart';
import '../widgets/settings_tile.dart';

class PrivacySettingsScreen extends ConsumerWidget {
  const PrivacySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final s = state.settings;

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (state.isLoading)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(),
            ),
          SettingsSection(
            title: 'Profile Visibility',
            children: [
              RadioGroup<String>(
                groupValue: s.profileVisibility,
                onChanged: (val) {
                  if (val != null) {
                    notifier.update(s.copyWith(profileVisibility: val));
                  }
                },
                child: Column(
                  children: [
                    RadioListTile<String>(
                      value: 'public',
                      title: const Text('Public Marketplace Profile'),
                      subtitle: Text(
                        'Shoppers can view your boutique name and active listings',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const Divider(),
                    RadioListTile<String>(
                      value: 'buyers_only',
                      title: const Text('Verified Shoppers Only'),
                      subtitle: Text(
                        'Limit profile details to signed-in Shiromeda users',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const Divider(),
                    RadioListTile<String>(
                      value: 'private',
                      title: const Text('Private Profile'),
                      subtitle: Text(
                        'Hide profile stats while keeping active product listings visible',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsSection(
            title: 'Seller & Location Privacy',
            children: [
              SettingsSwitchTile(
                icon: Icons.phone_outlined,
                title: 'Show Phone on Listings',
                subtitle: 'Allow buyers to call or message you on active listings',
                value: s.showPhoneOnListings,
                onChanged: (v) =>
                    notifier.update(s.copyWith(showPhoneOnListings: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.location_on_outlined,
                title: 'Location Visibility',
                subtitle: 'Display city/sub-city on your seller profile (never exact home GPS)',
                value: s.showLocationOnProfile,
                onChanged: (v) =>
                    notifier.update(s.copyWith(showLocationOnProfile: v)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsSection(
            title: 'Notifications & Personalization',
            children: [
              SettingsSwitchTile(
                icon: Icons.visibility_off_outlined,
                title: 'Notification Privacy',
                subtitle: 'Hide wallet amounts and order details on lock-screen alerts',
                value: s.notificationPrivacy,
                onChanged: (v) =>
                    notifier.update(s.copyWith(notificationPrivacy: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.auto_awesome_outlined,
                title: 'Personalized Recommendations',
                subtitle: 'Tailor Habesha cultural fashion recommendations',
                value: s.allowPersonalizedRecommendations,
                onChanged: (v) => notifier.update(
                  s.copyWith(allowPersonalizedRecommendations: v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

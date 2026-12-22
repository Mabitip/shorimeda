import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/formatters.dart';
import '../providers/settings_providers.dart';
import '../widgets/settings_section.dart';
import '../widgets/settings_tile.dart';

class AccountSecurityScreen extends ConsumerWidget {
  const AccountSecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final settingsState = ref.watch(settingsProvider);
    final sessions = settingsState.activeSessions;
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(title: const Text('Account Security')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SettingsSection(
            title: 'Credentials & Verification',
            children: [
              SettingsTile(
                icon: Icons.lock_outline_rounded,
                title: 'Change Password',
                subtitle: 'Update your account password regularly',
                onTap: () => context.push('/profile/change-password'),
              ),
              SettingsTile(
                icon: Icons.verified_user_outlined,
                title: 'Account Verification',
                subtitle: user?.isVerified == true
                    ? 'Your Shiromeda account is verified'
                    : 'Verify your phone or email via OTP',
                trailingText: user?.isVerified == true ? 'Verified' : 'Verify',
                onTap: user?.isVerified == true
                    ? null
                    : () => context.push(
                          '/otp',
                          extra: {
                            'identifier': user?.phone ?? user?.email,
                            'purpose': 'registration',
                          },
                        ),
              ),
              SettingsTile(
                icon: Icons.email_outlined,
                title: 'Change Email',
                trailingText: user?.email,
                onTap: () => context.push('/profile/edit'),
              ),
              SettingsTile(
                icon: Icons.phone_outlined,
                title: 'Change Phone Number',
                trailingText: user?.phone,
                onTap: () => context.push('/profile/edit'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsSection(
            title: 'Active Sessions',
            children: sessions.isEmpty
                ? [
                    const SettingsTile(
                      icon: Icons.devices_outlined,
                      title: 'Current Device Session',
                      subtitle:
                          'Encrypted token storage active on this device',
                      trailingText: 'Active',
                    ),
                  ]
                : sessions.map((session) {
                    return ListTile(
                      leading: Icon(
                        Icons.smartphone_outlined,
                        color: palette.primaryGreen,
                      ),
                      title: Text(
                        session.deviceName,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        [
                          if (session.location != null) session.location!,
                          if (session.lastActiveAt != null)
                            Formatters.dateTimeShort(session.lastActiveAt),
                        ].join(' • '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      trailing: session.isCurrent
                          ? Text(
                              'This device',
                              style: TextStyle(
                                color: palette.success,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            )
                          : TextButton(
                              onPressed: () => ref
                                  .read(settingsProvider.notifier)
                                  .revokeSession(session.id),
                              child: const Text('Revoke'),
                            ),
                    );
                  }).toList(),
          ),
          const SizedBox(height: 16),
          SettingsSection(
            title: 'Danger Zone',
            children: [
              SettingsTile(
                icon: Icons.delete_forever_outlined,
                title: 'Delete Account',
                subtitle: 'Permanently remove your account and listings',
                isDestructive: true,
                onTap: () => context.push('/profile/delete-account'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

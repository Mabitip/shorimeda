import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/posting_provider.dart';
import '../providers/settings_providers.dart';
import '../widgets/settings_header.dart';
import '../widgets/settings_section.dart';
import '../widgets/settings_tile.dart';

class UserSettingsScreen extends ConsumerStatefulWidget {
  const UserSettingsScreen({super.key});

  @override
  ConsumerState<UserSettingsScreen> createState() => _UserSettingsScreenState();
}

class _UserSettingsScreenState extends ConsumerState<UserSettingsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (ref.read(authProvider).isAuthenticated) {
        ref.read(postingProvider.notifier).fetchAllowance();
        ref.read(settingsProvider.notifier).load();
      }
    });
  }

  Future<void> _confirmLogout() async {
    final palette = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text(
          'Are you sure you want to log out of your Shiromeda account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: palette.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(authProvider.notifier).logout();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Logged out. You are now browsing as a guest.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    final activeLang = ref.watch(localeProvider);
    final strings = AppStrings(activeLang);
    final themeMode = ref.watch(themeModeProvider);
    final allowance = ref.watch(postingProvider).allowance;

    final themeLabel = switch (themeMode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'System Default',
    };

    return Scaffold(
      appBar: AppBar(title: Text(strings.settings)),
      body: RefreshIndicator(
        color: context.palette.primaryGreen,
        onRefresh: () async {
          await ref.read(authProvider.notifier).refreshUser();
          await ref.read(settingsProvider.notifier).load();
          await ref.read(postingProvider.notifier).fetchAllowance();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            UserSettingsHeader(
              user: user,
              onEditProfile: () => context.push('/profile/edit'),
            ),
            const SizedBox(height: 18),

            SettingsSection(
              title: 'Account Management',
              children: [
                SettingsTile(
                  icon: Icons.person_outline_rounded,
                  title: 'My Profile',
                  onTap: () => context.go('/account'),
                ),
                SettingsTile(
                  icon: Icons.badge_outlined,
                  title: 'Edit Personal Information',
                  onTap: () => context.push('/profile/edit'),
                ),
                SettingsTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'Change Password',
                  onTap: () => context.push('/profile/change-password'),
                ),
                SettingsTile(
                  icon: Icons.email_outlined,
                  title: 'Change Email',
                  trailingText: user.email,
                  onTap: () => context.push('/profile/edit'),
                ),
                SettingsTile(
                  icon: Icons.phone_outlined,
                  title: 'Change Phone Number',
                  trailingText: user.phone,
                  onTap: () => context.push('/profile/edit'),
                ),
                SettingsTile(
                  icon: Icons.verified_user_outlined,
                  title: 'Account Verification',
                  trailingText: user.isVerified ? 'Verified' : 'Verify',
                  onTap: user.isVerified
                      ? null
                      : () => context.push(
                            '/otp',
                            extra: {
                              'identifier': user.phone.isNotEmpty
                                  ? user.phone
                                  : user.email,
                              'purpose': 'registration',
                            },
                          ),
                ),
                SettingsTile(
                  icon: Icons.security_rounded,
                  title: 'Account Security & Active Sessions',
                  onTap: () => context.push('/settings/security'),
                ),
                SettingsTile(
                  icon: Icons.delete_forever_outlined,
                  title: 'Delete Account',
                  isDestructive: true,
                  onTap: () => context.push('/profile/delete-account'),
                ),
              ],
            ),
            const SizedBox(height: 18),

            SettingsSection(
              title: 'Wallet Settings',
              children: [
                SettingsTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'My Wallet',
                  subtitle: 'Available Balance',
                  trailingText: Formatters.etb(user.walletBalance),
                  onTap: () => context.push('/wallet'),
                ),
                SettingsTile(
                  icon: Icons.add_card_rounded,
                  title: 'Top Up Wallet',
                  onTap: () => context.push('/wallet/top-up'),
                ),
                SettingsTile(
                  icon: Icons.receipt_long_outlined,
                  title: 'Transaction History',
                  onTap: () => context.push('/wallet/transactions'),
                ),
                SettingsTile(
                  icon: Icons.payments_outlined,
                  title: 'Payment Methods',
                  subtitle: 'Telebirr & Ethiopian gateways',
                  onTap: () => context.push('/wallet/top-up'),
                ),
                SettingsTile(
                  icon: Icons.help_outline_rounded,
                  title: 'Wallet Support',
                  onTap: () => context.push('/support'),
                ),
              ],
            ),
            const SizedBox(height: 18),

            SettingsSection(
              title: 'Shopping Settings',
              children: [
                SettingsTile(
                  icon: Icons.shopping_bag_outlined,
                  title: 'My Orders',
                  onTap: () => context.push('/orders'),
                ),
                SettingsTile(
                  icon: Icons.local_shipping_outlined,
                  title: 'Order History & Tracking',
                  onTap: () => context.push('/orders?tab=tracking'),
                ),
                SettingsTile(
                  icon: Icons.favorite_border_rounded,
                  title: 'Wishlist',
                  onTap: () => context.go('/saved'),
                ),
                SettingsTile(
                  icon: Icons.bookmark_border_rounded,
                  title: 'Saved Products',
                  onTap: () => context.go('/saved'),
                ),
                SettingsTile(
                  icon: Icons.history_rounded,
                  title: 'Recently Viewed Products',
                  onTap: () => context.push('/recently-viewed'),
                ),
                SettingsTile(
                  icon: Icons.tune_rounded,
                  title: 'Shopping Preferences',
                  onTap: () => context.push('/settings/privacy'),
                ),
              ],
            ),
            const SizedBox(height: 18),

            SettingsSection(
              title: 'Selling Settings',
              children: [
                SettingsTile(
                  icon: Icons.inventory_2_outlined,
                  title: 'My Products',
                  onTap: () => context.push('/my-products'),
                ),
                SettingsTile(
                  icon: Icons.add_box_outlined,
                  title: 'Add New Product',
                  onTap: () => context.push('/sell'),
                ),
                SettingsTile(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'Active Products',
                  onTap: () => context.push('/my-products?status=active'),
                ),
                SettingsTile(
                  icon: Icons.hourglass_top_rounded,
                  title: 'Pending Products',
                  onTap: () => context.push('/my-products?status=pending'),
                ),
                SettingsTile(
                  icon: Icons.sell_outlined,
                  title: 'Sold Products',
                  onTap: () => context.push('/my-products/sold'),
                ),
                SettingsTile(
                  icon: Icons.event_busy_outlined,
                  title: 'Expired Products',
                  onTap: () => context.push('/my-products?status=expired'),
                ),
                SettingsTile(
                  icon: Icons.campaign_outlined,
                  title: 'Product Posting Allowance',
                  subtitle:
                      '${strings.freePostsRemaining}: ${allowance?.remainingFreeToday ?? 2}/${allowance?.dailyFreeLimit ?? 2}',
                  onTap: () => context.push('/sell'),
                ),
              ],
            ),
            const SizedBox(height: 18),

            SettingsSection(
              title: 'Notification & Application Preferences',
              children: [
                SettingsTile(
                  icon: Icons.notifications_none_rounded,
                  title: 'Notification Settings',
                  subtitle: 'Orders, wallet, product approvals & announcements',
                  onTap: () => context.push('/settings/notifications'),
                ),
                SettingsTile(
                  icon: Icons.language_rounded,
                  title: strings.languageTitle,
                  trailingText: activeLang.label,
                  onTap: () => context.push('/settings/language'),
                ),
                SettingsTile(
                  icon: Icons.palette_outlined,
                  title: strings.themeTitle,
                  trailingText: themeLabel,
                  onTap: () => context.push('/settings/appearance'),
                ),
                SettingsTile(
                  icon: Icons.shield_outlined,
                  title: 'Privacy Settings',
                  subtitle: 'Profile, phone & location visibility',
                  onTap: () => context.push('/settings/privacy'),
                ),
              ],
            ),
            const SizedBox(height: 18),

            SettingsSection(
              title: 'Help & Support',
              children: [
                SettingsTile(
                  icon: Icons.support_agent_rounded,
                  title: 'Help Center & FAQs',
                  subtitle:
                      'Payment, product posting, and account support',
                  onTap: () => context.push('/support'),
                ),
                SettingsTile(
                  icon: Icons.report_problem_outlined,
                  title: 'Report a Problem',
                  onTap: () => context.push('/support'),
                ),
              ],
            ),
            const SizedBox(height: 18),

            SettingsSection(
              title: 'Legal & Information',
              children: [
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
                  icon: Icons.info_outline_rounded,
                  title: strings.aboutShiromeda,
                  trailingText: 'v1.0.0',
                  onTap: () => context.push('/settings/about'),
                ),
              ],
            ),
            const SizedBox(height: 18),

            SettingsSection(
              title: 'Session',
              children: [
                SettingsTile(
                  icon: Icons.logout_rounded,
                  title: 'Log Out',
                  subtitle: 'Return to guest browsing on this device',
                  isDestructive: true,
                  onTap: _confirmLogout,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

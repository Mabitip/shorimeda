import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../providers/settings_providers.dart';
import '../widgets/settings_section.dart';
import '../widgets/settings_tile.dart';

/// Auth-aware notification settings screen:
/// - Guests see ONLY general promotional & announcement preferences (saved locally).
/// - Registered users see full order, wallet, product moderation, and general preferences (synced with backend).
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;
    final state = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    if (!isAuthenticated) {
      final guestPrefs = state.guestPreferences;
      return Scaffold(
        appBar: AppBar(title: const Text('Notification Preferences')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SettingsSection(
              title: 'General Preferences',
              children: [
                SettingsSwitchTile(
                  icon: Icons.local_offer_outlined,
                  title: 'Promotional Notifications',
                  subtitle: 'Seasonal cultural collections and holiday highlights',
                  value: guestPrefs.promotionalNotifications,
                  onChanged: (v) => notifier.updateGuestPreferences(
                    guestPrefs.copyWith(promotionalNotifications: v),
                  ),
                ),
                SettingsSwitchTile(
                  icon: Icons.campaign_outlined,
                  title: 'General Announcements',
                  subtitle: 'Marketplace updates and Ethiopian festival events',
                  value: guestPrefs.generalAnnouncements,
                  onChanged: (v) => notifier.updateGuestPreferences(
                    guestPrefs.copyWith(generalAnnouncements: v),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final s = state.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Notification Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (state.isLoading)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(),
            ),
          SettingsSection(
            title: 'Messages & Orders',
            children: [
              SettingsSwitchTile(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'Message Notifications',
                subtitle: 'New inquiries and replies from buyers, renters, or vendors',
                value: s.messageNotifications,
                onChanged: (v) =>
                    notifier.update(s.copyWith(messageNotifications: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.event_available_rounded,
                title: 'Rental Requests & Updates',
                subtitle: 'Rental availability, inquiries, and confirmations',
                value: s.rentalNotifications,
                onChanged: (v) =>
                    notifier.update(s.copyWith(rentalNotifications: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.local_shipping_outlined,
                title: 'Order Notifications',
                subtitle: 'Confirmations, shipping updates, and deliveries',
                value: s.orderNotifications,
                onChanged: (v) =>
                    notifier.update(s.copyWith(orderNotifications: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Wallet Notifications',
                subtitle: 'Top-up verifications, credits, and posting deductions',
                value: s.walletNotifications,
                onChanged: (v) =>
                    notifier.update(s.copyWith(walletNotifications: v)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsSection(
            title: 'Selling & Products',
            children: [
              SettingsSwitchTile(
                icon: Icons.check_circle_outline_rounded,
                title: 'Product Approval Notifications',
                subtitle: 'When your listings are approved by moderators',
                value: s.productApprovedNotifications,
                onChanged: (v) => notifier
                    .update(s.copyWith(productApprovedNotifications: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.cancel_outlined,
                title: 'Product Rejection Notifications',
                subtitle: 'Alerts with moderation reasons when edits are needed',
                value: s.productRejectedNotifications,
                onChanged: (v) => notifier
                    .update(s.copyWith(productRejectedNotifications: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.inventory_2_outlined,
                title: 'Product Status Updates',
                subtitle: 'Sold-out, stock, and expiration reminders',
                value: s.productStatusNotifications,
                onChanged: (v) =>
                    notifier.update(s.copyWith(productStatusNotifications: v)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsSection(
            title: 'Marketplace & Announcements',
            children: [
              SettingsSwitchTile(
                icon: Icons.notifications_active_outlined,
                title: 'Push Notifications',
                subtitle: 'Deliver alerts to this device and lock screen',
                value: s.pushNotifications,
                onChanged: (v) =>
                    notifier.update(s.copyWith(pushNotifications: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.mark_chat_unread_outlined,
                title: 'In-App Notifications',
                subtitle: 'Show live alerts inside Notification Center',
                value: s.inAppNotifications,
                onChanged: (v) =>
                    notifier.update(s.copyWith(inAppNotifications: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.email_outlined,
                title: 'Email Notifications',
                subtitle: 'Receive important order, wallet & message emails',
                value: s.emailNotifications,
                onChanged: (v) =>
                    notifier.update(s.copyWith(emailNotifications: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.local_offer_outlined,
                title: 'Promotional Notifications',
                subtitle: 'Curated collections and holiday sales',
                value: s.promotionalNotifications,
                onChanged: (v) =>
                    notifier.update(s.copyWith(promotionalNotifications: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.campaign_outlined,
                title: 'General Announcements',
                subtitle: 'Platform news and feature announcements',
                value: s.generalAnnouncements,
                onChanged: (v) =>
                    notifier.update(s.copyWith(generalAnnouncements: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.shield_outlined,
                title: 'System & Security Alerts',
                subtitle: 'Account security and essential platform notices',
                value: s.systemNotifications,
                onChanged: (v) =>
                    notifier.update(s.copyWith(systemNotifications: v)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsSection(
            title: 'Sound, Privacy & Quiet Hours',
            children: [
              SettingsSwitchTile(
                icon: Icons.volume_up_outlined,
                title: 'Notification Sound',
                subtitle: 'Play alert tone for incoming messages and updates',
                value: s.soundEnabled,
                onChanged: (v) =>
                    notifier.update(s.copyWith(soundEnabled: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.vibration_rounded,
                title: 'Vibration',
                subtitle: 'Vibrate on high-priority wallet, order, and chat alerts',
                value: s.vibrationEnabled,
                onChanged: (v) =>
                    notifier.update(s.copyWith(vibrationEnabled: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.visibility_off_outlined,
                title: 'Hide Message Previews',
                subtitle: 'Mask chat text on lock-screen push notifications',
                value: s.notificationPrivacy,
                onChanged: (v) =>
                    notifier.update(s.copyWith(notificationPrivacy: v)),
              ),
              SettingsSwitchTile(
                icon: Icons.bedtime_outlined,
                title: 'Quiet Hours (${s.quietHoursStart} – ${s.quietHoursEnd})',
                subtitle: 'Silence optional non-urgent pushes overnight',
                value: s.quietHoursEnabled,
                onChanged: (v) =>
                    notifier.update(s.copyWith(quietHoursEnabled: v)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.palette.secondaryBackground,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.palette.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: context.palette.primaryGreen,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Critical wallet ledger confirmations and account security alerts are always recorded in your In-App Notification Center even when optional push settings are paused.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

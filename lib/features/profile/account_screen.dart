import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/product_model.dart';
import '../../providers/chat_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/posting_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/shiromeda_logo.dart';
import '../../widgets/tibeb_pattern.dart';
import '../settings/providers/settings_providers.dart';
import '../settings/widgets/guest_login_prompt.dart';
import '../settings/widgets/settings_header.dart';
import '../settings/widgets/settings_section.dart';
import '../settings/widgets/settings_tile.dart';
import '../shell/main_shell.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (ref.read(authProvider).isAuthenticated) {
        ref.read(authProvider.notifier).refreshUser();
        ref.read(myProductsProvider.notifier).load(clearStatus: true);
        ref.read(postingProvider.notifier).fetchAllowance();
        ref.read(inboxProvider.notifier).refreshUnreadCount();
      }
    });
  }

  Future<void> _confirmLogout() async {
    final palette = context.palette;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text(
          'Are you sure you want to sign out of your Shiromeda account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: palette.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await ref.read(authProvider.notifier).logout();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Logged out. Browsing as guest.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final lang = ref.watch(localeProvider);
    final strings = AppStrings(lang);
    final palette = context.palette;

    if (!auth.isAuthenticated) {
      final themeMode = ref.watch(themeModeProvider);
      final themeLabel = switch (themeMode) {
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
        ThemeMode.system => 'System Default',
      };

      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => openShiromedaDrawer(context),
          ),
          titleSpacing: 4,
          title: const ShiromedaLogo(size: 28, wordmarkSize: 19),
          actions: [
            IconButton(
              tooltip: strings.settings,
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => context.push('/settings'),
            ),
          ],
        ),
        body: TibebCulturalBackground(
          patternOpacity: 0.045,
          child: Column(
            children: [
              const TibebWovenStrip(height: 5),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            const GuestSettingsHeader(),
            const SizedBox(height: 18),
            SettingsSection(
              title: 'General Preferences',
              children: [
                SettingsTile(
                  icon: Icons.language_rounded,
                  title: strings.languageTitle,
                  trailingText: lang.label,
                  onTap: () => context.push('/settings/language'),
                ),
                SettingsTile(
                  icon: Icons.palette_outlined,
                  title: strings.themeTitle,
                  trailingText: themeLabel,
                  onTap: () => context.push('/settings/appearance'),
                ),
                SettingsTile(
                  icon: Icons.notifications_none_rounded,
                  title: 'Notification Preferences',
                  onTap: () => context.push('/settings/notifications'),
                ),
                SettingsTile(
                  icon: Icons.support_agent_rounded,
                  title: strings.helpAndSupport,
                  onTap: () => context.push('/support'),
                ),
                SettingsTile(
                  icon: Icons.info_outline_rounded,
                  title: strings.aboutShiromeda,
                  onTap: () => context.push('/settings/about'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SettingsSection(
              title: 'Member Features',
              children: [
                SettingsTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: strings.myWallet,
                  subtitle: 'Sign in to view ETB balance and top up',
                  onTap: () => GuestLoginPrompt.show(
                    context,
                    featureName: strings.myWallet,
                  ),
                ),
                SettingsTile(
                  icon: Icons.shopping_bag_outlined,
                  title: strings.myOrders,
                  subtitle: 'Sign in to track your orders',
                  onTap: () => GuestLoginPrompt.show(
                    context,
                    featureName: strings.myOrders,
                  ),
                ),
                SettingsTile(
                  icon: Icons.inventory_2_outlined,
                  title: strings.myProducts,
                  subtitle: 'Sign in to publish and manage products',
                  onTap: () => GuestLoginPrompt.show(
                    context,
                    featureName: strings.myProducts,
                  ),
                ),
              ],
            ),
          ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final user = auth.user!;
    final allowance = ref.watch(postingProvider).allowance;
    final unreadNotifications = ref.watch(notificationsProvider).unreadCount;
    final unreadMessages = ref.watch(inboxProvider).unreadTotal;

    return Scaffold(
      backgroundColor: palette.secondaryBackground,
      appBar: AppBar(
        backgroundColor:
            palette.isDark ? palette.elevatedSurface : ShiromedaColors.deepGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Menu',
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () => openShiromedaDrawer(context),
        ),
        titleSpacing: 4,
        title: const Text(
          'My Profile',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Public Storefront',
            icon: const Icon(Icons.storefront_outlined, color: Colors.white),
            onPressed: () => context.push(
              '/seller/${user.id}',
              extra: ProductSeller(
                id: user.id,
                fullName: user.fullName,
                avatarUrl: user.avatarUrl,
                location: user.location,
                phone: user.phone,
                isVerified: user.isVerified,
              ),
            ),
          ),
          IconButton(
            tooltip: strings.settings,
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
            onPressed: () => context.push('/settings'),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                tooltip: 'Messages',
                icon: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: Colors.white,
                ),
                onPressed: () => context.push('/messages'),
              ),
              if (unreadMessages > 0)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: palette.goldAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                tooltip: strings.notifications,
                icon: const Icon(
                  Icons.notifications_none_rounded,
                  color: Colors.white,
                ),
                onPressed: () => context.push('/notifications'),
              ),
              if (unreadNotifications > 0)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: palette.goldAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        color: palette.primaryGreen,
        onRefresh: () async {
          await ref.read(authProvider.notifier).refreshUser();
          await ref.read(postingProvider.notifier).fetchAllowance();
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            // Ethiopian Tibeb geometric banner + overlapping white profile card
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 88,
                  width: double.infinity,
                  color: palette.isDark
                      ? palette.elevatedSurface
                      : ShiromedaColors.deepGreen,
                  child: const Stack(
                    fit: StackFit.expand,
                    children: [
                      TibebPattern(
                        color: ShiromedaColors.ethiopianGold,
                        opacity: 0.42,
                        cellSize: 28,
                        vertical: false,
                      ),
                      TibebPattern(
                        color: Colors.white,
                        opacity: 0.14,
                        cellSize: 56,
                        vertical: false,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 40, 16, 0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: palette.cardBackground,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.border),
                      boxShadow: palette.isDark
                          ? null
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: palette.cardBackground,
                                  width: 3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: 34,
                                backgroundColor: palette.greenSoft,
                                backgroundImage: user.avatarUrl != null &&
                                        user.avatarUrl!.isNotEmpty
                                    ? CachedNetworkImageProvider(user.avatarUrl!)
                                    : null,
                                child: user.avatarUrl == null ||
                                        user.avatarUrl!.isEmpty
                                    ? Text(
                                        user.fullName.isNotEmpty
                                            ? user.fullName[0].toUpperCase()
                                            : 'S',
                                        style: TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w700,
                                          color: palette.primaryGreen,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          user.fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      if (user.isVerified) ...[
                                        const SizedBox(width: 6),
                                        Icon(
                                          Icons.verified_rounded,
                                          size: 18,
                                          color: palette.goldAccent,
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (user.phone.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      user.phone,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                  if (user.email.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      user.email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                  if (user.createdAt != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      'Member since ${Formatters.dateShort(user.createdAt)}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: palette.primaryGreen,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (auth.isOfflineProfile) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: palette.warningSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.cloud_off_rounded,
                                  size: 15,
                                  color: palette.primaryText,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    auth.profileLastUpdated != null
                                        ? 'Cached profile • Updated ${Formatters.dateTimeShort(auth.profileLastUpdated)}'
                                        : 'Showing cached profile offline',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _AccountPill(
                              icon: Icons.campaign_outlined,
                              label: allowance != null
                                  ? '${strings.freePostsRemaining}: ${allowance.remainingFreeToday}/${allowance.dailyFreeLimit}'
                                  : '${strings.freePostsRemaining}: 2/2',
                              bgColor: palette.greenSoft,
                              fgColor: palette.primaryGreen,
                            ),
                            if (user.isVerified)
                              _AccountPill(
                                icon: Icons.verified_user_outlined,
                                label: 'Verified Member',
                                bgColor: ShiromedaColors.info.withValues(alpha: 0.1),
                                fgColor: ShiromedaColors.info,
                              ),
                            _AccountPill(
                              icon: Icons.storefront_outlined,
                              label: 'Storefront Ready',
                              bgColor: palette.warningSoft,
                              fgColor: palette.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Divider(),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _ProfileMetric(
                              value: '${user.listingsCount}',
                              label: 'Listings',
                            ),
                            _VerticalDivider(),
                            _ProfileMetric(
                              value: '${user.salesAndRentalsCount}',
                              label: 'Rentals & Sales',
                            ),
                            _VerticalDivider(),
                            _ProfileMetric(
                              value: Formatters.etb(user.walletBalance),
                              label: 'Wallet',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ShiromedaColors.deepGreen,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 44),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () => context.push('/profile/edit'),
                                icon: const Icon(Icons.edit_outlined, size: 17),
                                label: Text(
                                  strings.editProfile,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ShiromedaColors.ethiopianGold,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 44),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () => context.push('/sell'),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: Text(
                                  strings.postNewItem,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  _SectionCard(
                    title: strings.myShopping,
              items: [
                _SectionItem(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'Messages',
                  trailingText:
                      unreadMessages > 0 ? '$unreadMessages unread' : null,
                  onTap: () => context.push('/messages'),
                ),
                _SectionItem(
                  icon: Icons.shopping_bag_outlined,
                  title: strings.myOrders,
                  onTap: () => context.push('/orders'),
                ),
                _SectionItem(
                  icon: Icons.local_shipping_outlined,
                  title: strings.orderTracking,
                  onTap: () => context.push('/orders?tab=tracking'),
                ),
                _SectionItem(
                  icon: Icons.favorite_border_rounded,
                  title: strings.wishlist,
                  onTap: () => context.go('/saved'),
                ),
                _SectionItem(
                  icon: Icons.history_rounded,
                  title: strings.recentlyViewed,
                  onTap: () => context.push('/recently-viewed'),
                ),
                _SectionItem(
                  icon: Icons.bookmark_border_rounded,
                  title: strings.savedProducts,
                  onTap: () => context.go('/saved'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: strings.mySelling,
              items: [
                _SectionItem(
                  icon: Icons.inventory_2_outlined,
                  title: strings.myProducts,
                  onTap: () => context.push('/my-products'),
                ),
                _SectionItem(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'Active Products',
                  onTap: () => context.push('/my-products?status=active'),
                ),
                _SectionItem(
                  icon: Icons.hourglass_top_rounded,
                  title: 'Pending Products',
                  onTap: () => context.push('/my-products?status=pending'),
                ),
                _SectionItem(
                  icon: Icons.cancel_outlined,
                  title: 'Rejected Products',
                  onTap: () => context.push('/my-products?status=rejected'),
                ),
                _SectionItem(
                  icon: Icons.sell_outlined,
                  title: 'Sold Products',
                  onTap: () => context.push('/my-products/sold'),
                ),
                _SectionItem(
                  icon: Icons.event_busy_outlined,
                  title: 'Expired Products',
                  onTap: () => context.push('/my-products?status=expired'),
                ),
                _SectionItem(
                  icon: Icons.add_box_outlined,
                  title: 'Create New Product',
                  onTap: () => context.push('/sell'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: strings.myWallet,
              items: [
                _SectionItem(
                  icon: Icons.account_balance_wallet_outlined,
                  title: strings.walletBalance,
                  trailingText: Formatters.etb(user.walletBalance),
                  onTap: () => context.push('/wallet'),
                ),
                _SectionItem(
                  icon: Icons.add_card_rounded,
                  title: strings.topUpWallet,
                  onTap: () => context.push('/wallet/top-up'),
                ),
                _SectionItem(
                  icon: Icons.receipt_long_outlined,
                  title: strings.transactionHistory,
                  onTap: () => context.push('/wallet/transactions'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: strings.accountSection,
              items: [
                _SectionItem(
                  icon: Icons.person_outline_rounded,
                  title: strings.editProfile,
                  onTap: () => context.push('/profile/edit'),
                ),
                _SectionItem(
                  icon: Icons.lock_outline_rounded,
                  title: strings.changePassword,
                  onTap: () => context.push('/profile/change-password'),
                ),
                _SectionItem(
                  icon: Icons.notifications_outlined,
                  title: 'Notification Settings',
                  onTap: () => context.push('/settings/notifications'),
                ),
                _SectionItem(
                  icon: Icons.language_rounded,
                  title: 'Language Settings',
                  trailingText: lang.label,
                  onTap: () => context.push('/settings/language'),
                ),
                _SectionItem(
                  icon: Icons.shield_outlined,
                  title: 'Privacy Settings',
                  onTap: () => context.push('/settings/privacy'),
                ),
                _SectionItem(
                  icon: Icons.security_rounded,
                  title: 'Account Security',
                  onTap: () => context.push('/settings/security'),
                ),
                _SectionItem(
                  icon: Icons.support_agent_rounded,
                  title: strings.helpAndSupport,
                  onTap: () => context.push('/support'),
                ),
                _SectionItem(
                  icon: Icons.info_outline_rounded,
                  title: strings.aboutShiromeda,
                  onTap: () => context.push('/settings/about'),
                ),
                _SectionItem(
                  icon: Icons.description_outlined,
                  title: strings.termsAndConditions,
                  onTap: () => context.push('/info/terms'),
                ),
                _SectionItem(
                  icon: Icons.privacy_tip_outlined,
                  title: strings.privacyPolicy,
                  onTap: () => context.push('/info/privacy'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: strings.accountActions,
              items: [
                _SectionItem(
                  icon: Icons.logout_rounded,
                  title: strings.logout,
                  isDestructive: true,
                  onTap: _confirmLogout,
                ),
                _SectionItem(
                  icon: Icons.delete_forever_outlined,
                  title: strings.deleteAccount,
                  isDestructive: true,
                  onTap: () => context.push('/profile/delete-account'),
                ),
              ],
            ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountPill extends StatelessWidget {
  const _AccountPill({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.fgColor,
  });

  final IconData icon;
  final String label;
  final Color bgColor;
  final Color fgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fgColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMetric extends StatelessWidget {
  const _ProfileMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: context.palette.divider,
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.items});

  final String title;
  final List<_SectionItem> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(),
                items[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionItem extends StatelessWidget {
  const _SectionItem({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailingText,
    this.isDestructive = false,
  });

  final IconData icon;
  final String title;
  final String? trailingText;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textColor = isDestructive ? palette.error : palette.primaryText;
    final iconColor = isDestructive ? palette.error : palette.primaryGreen;

    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: iconColor, size: 22),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          color: textColor,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingText != null)
            Text(
              trailingText!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
            ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            color: palette.disabledText,
          ),
        ],
      ),
    );
  }
}

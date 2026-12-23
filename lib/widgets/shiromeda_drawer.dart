import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/shiromeda_palette.dart';
import '../core/utils/formatters.dart';
import '../features/settings/widgets/guest_login_prompt.dart';
import '../models/product_model.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/home_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/posting_provider.dart';
import '../providers/wallet_provider.dart';
import 'shiromeda_image.dart';
import 'shiromeda_logo.dart';
import 'tibeb_pattern.dart';

/// Auth-aware navigation drawer providing distinct, structured experiences
/// for Guest visitors and Registered Shiromeda members across Light & Dark themes.
class ShiromedaDrawer extends ConsumerWidget {
  const ShiromedaDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final auth = ref.watch(authProvider);
    final lang = ref.watch(localeProvider);
    final strings = AppStrings(lang);
    final themeMode = ref.watch(themeModeProvider);
    final selectedMode = ref.watch(homeProvider.select((s) => s.selectedMode));
    final currentLocation =
        GoRouter.maybeOf(context)?.routeInformationProvider.value.uri.path ??
            '/';

    final isAuthenticated = auth.isAuthenticated && auth.user != null;
    final user = auth.user;

    final walletBalance = ref.watch(
      walletProvider.select((s) => s.summary?.balance),
    );
    final allowance = ref.watch(
      postingProvider.select((s) => s.allowance),
    );
    final unreadMessages = ref.watch(
      inboxProvider.select((s) => s.unreadTotal),
    );
    final unreadNotifications = ref.watch(
      notificationsProvider.select((s) => s.unreadCount),
    );

    final drawerWidth = math.min(MediaQuery.sizeOf(context).width * 0.85, 340.0);

    return Drawer(
      width: drawerWidth,
      backgroundColor: palette.background,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: Column(
        children: [
          _DrawerHeader(
            palette: palette,
            isAuthenticated: isAuthenticated,
            user: user,
            walletBalance: walletBalance ?? user?.walletBalance ?? 0,
            freePostsRemaining: allowance?.remainingFreeToday,
            freePostsLimit: allowance?.dailyFreeLimit ?? 2,
            strings: strings,
            onNavigate: (route, {Object? extra}) {
              Navigator.of(context).pop();
              context.push(route, extra: extra);
            },
          ),
          TibebWovenStrip(height: 5, dark: palette.isDark),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
              children: [
                // Quick Appearance + Language Strip (always unlocked)
                _QuickPreferencesCard(
                  palette: palette,
                  themeMode: themeMode,
                  language: lang,
                  onThemeSelected: (mode) {
                    ref.read(themeModeProvider.notifier).setThemeMode(mode);
                  },
                  onLanguageTap: () {
                    Navigator.of(context).pop();
                    context.push('/settings/language');
                  },
                ),
                const SizedBox(height: 14),

                // Section 1: Marketplace Discovery
                const _DrawerSectionLabel(title: 'Marketplace'),
                _DrawerTile(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  title: strings.navHome,
                  selected: currentLocation == '/home',
                  onTap: () {
                    Navigator.of(context).pop();
                    context.go('/home');
                  },
                ),
                _DrawerTile(
                  icon: Icons.calendar_today_outlined,
                  activeIcon: Icons.calendar_month_rounded,
                  title: 'Rent Cultural Attire',
                  subtitle: 'Daily, weekly & ceremonial wear',
                  badgeText: 'RENT',
                  badgeColor: palette.primaryAction,
                  badgeSoftColor: palette.greenSoft,
                  selected: currentLocation == '/home' &&
                      selectedMode == ListingType.rent,
                  onTap: () {
                    Navigator.of(context).pop();
                    ref.read(homeProvider.notifier).setMode(ListingType.rent);
                    context.go('/home');
                  },
                ),
                _DrawerTile(
                  icon: Icons.shopping_bag_outlined,
                  activeIcon: Icons.shopping_bag_rounded,
                  title: 'Buy Cultural Attire',
                  subtitle: 'Handwoven Kemis, Netela & crafts',
                  badgeText: 'BUY',
                  badgeColor: palette.goldAccent,
                  badgeSoftColor: palette.warningSoft,
                  selected: currentLocation == '/home' &&
                      selectedMode == ListingType.buy,
                  onTap: () {
                    Navigator.of(context).pop();
                    ref.read(homeProvider.notifier).setMode(ListingType.buy);
                    context.go('/home');
                  },
                ),
                _DrawerTile(
                  icon: Icons.grid_view_outlined,
                  activeIcon: Icons.grid_view_rounded,
                  title: strings.navDiscover,
                  selected: currentLocation == '/discover',
                  onTap: () {
                    Navigator.of(context).pop();
                    context.go('/discover');
                  },
                ),
                _DrawerTile(
                  icon: Icons.search_rounded,
                  title: strings.searchHint,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/search');
                  },
                ),

                const SizedBox(height: 10),
                Divider(height: 1, color: palette.divider),
                const SizedBox(height: 10),

                // Section 2: Selling & Storefront
                const _DrawerSectionLabel(title: 'Selling Hub'),
                _DrawerTile(
                  icon: Icons.add_circle_outline_rounded,
                  title: 'Sell or Rent an Item',
                  subtitle: isAuthenticated && allowance != null
                      ? '${allowance.remainingFreeToday}/${allowance.dailyFreeLimit} free posts left today'
                      : 'List handwoven attire & crafts',
                  lockedForGuest: !isAuthenticated,
                  onTap: () => _openProtected(
                    context,
                    isAuthenticated: isAuthenticated,
                    featureName: 'Sell Products',
                    route: '/sell',
                  ),
                ),
                _DrawerTile(
                  icon: Icons.inventory_2_outlined,
                  title: 'My Products',
                  subtitle: 'Manage active, pending & rejected',
                  lockedForGuest: !isAuthenticated,
                  onTap: () => _openProtected(
                    context,
                    isAuthenticated: isAuthenticated,
                    featureName: 'My Products',
                    route: '/my-products',
                  ),
                ),
                _DrawerTile(
                  icon: Icons.sell_outlined,
                  title: 'Sold Products',
                  lockedForGuest: !isAuthenticated,
                  onTap: () => _openProtected(
                    context,
                    isAuthenticated: isAuthenticated,
                    featureName: 'Sold Products',
                    route: '/my-products/sold',
                  ),
                ),
                if (isAuthenticated && user != null)
                  _DrawerTile(
                    icon: Icons.storefront_outlined,
                    title: 'My Public Storefront',
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(
                        '/seller/${user.id}',
                        extra: ProductSeller(
                          id: user.id,
                          fullName: user.fullName,
                          avatarUrl: user.avatarUrl,
                          location: user.location,
                          phone: user.phone,
                          isVerified: user.isVerified,
                        ),
                      );
                    },
                  ),

                const SizedBox(height: 10),
                Divider(height: 1, color: palette.divider),
                const SizedBox(height: 10),

                // Section 3: Wallet & Shopping
                const _DrawerSectionLabel(title: 'Wallet & Shopping'),
                _DrawerTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Shiromeda Wallet',
                  badgeText: isAuthenticated
                      ? Formatters.etb(walletBalance ?? user?.walletBalance ?? 0)
                      : null,
                  badgeColor: palette.primaryGreen,
                  badgeSoftColor: palette.greenSoft,
                  lockedForGuest: !isAuthenticated,
                  onTap: () => _openProtected(
                    context,
                    isAuthenticated: isAuthenticated,
                    featureName: 'Shiromeda Wallet',
                    route: '/wallet',
                  ),
                ),
                _DrawerTile(
                  icon: Icons.add_card_outlined,
                  title: 'Top Up Wallet',
                  lockedForGuest: !isAuthenticated,
                  onTap: () => _openProtected(
                    context,
                    isAuthenticated: isAuthenticated,
                    featureName: 'Wallet Top-Up',
                    route: '/wallet/top-up',
                  ),
                ),
                _DrawerTile(
                  icon: Icons.receipt_long_outlined,
                  title: 'My Orders',
                  lockedForGuest: !isAuthenticated,
                  onTap: () => _openProtected(
                    context,
                    isAuthenticated: isAuthenticated,
                    featureName: 'My Orders',
                    route: '/orders',
                  ),
                ),
                _DrawerTile(
                  icon: Icons.local_shipping_outlined,
                  title: 'Order Tracking',
                  lockedForGuest: !isAuthenticated,
                  onTap: () => _openProtected(
                    context,
                    isAuthenticated: isAuthenticated,
                    featureName: 'Order Tracking',
                    route: '/orders?tab=tracking',
                  ),
                ),
                _DrawerTile(
                  icon: Icons.favorite_border_rounded,
                  activeIcon: Icons.favorite_rounded,
                  title: strings.navSaved,
                  selected: currentLocation == '/saved',
                  onTap: () {
                    Navigator.of(context).pop();
                    context.go('/saved');
                  },
                ),
                _DrawerTile(
                  icon: Icons.history_rounded,
                  title: 'Recently Viewed',
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/recently-viewed');
                  },
                ),

                const SizedBox(height: 10),
                Divider(height: 1, color: palette.divider),
                const SizedBox(height: 10),

                // Section 4: Communication
                const _DrawerSectionLabel(title: 'Messages & Alerts'),
                _DrawerTile(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'Messages',
                  badgeText:
                      isAuthenticated && unreadMessages > 0 ? '$unreadMessages' : null,
                  badgeColor: palette.primaryAction,
                  badgeSoftColor: palette.greenSoft,
                  lockedForGuest: !isAuthenticated,
                  onTap: () => _openProtected(
                    context,
                    isAuthenticated: isAuthenticated,
                    featureName: 'Messages',
                    route: '/messages',
                  ),
                ),
                _DrawerTile(
                  icon: Icons.notifications_none_rounded,
                  title: strings.notifications,
                  badgeText: isAuthenticated && unreadNotifications > 0
                      ? '$unreadNotifications'
                      : null,
                  badgeColor: palette.goldAccent,
                  badgeSoftColor: palette.warningSoft,
                  lockedForGuest: !isAuthenticated,
                  onTap: () => _openProtected(
                    context,
                    isAuthenticated: isAuthenticated,
                    featureName: 'Notifications',
                    route: '/notifications',
                  ),
                ),

                const SizedBox(height: 10),
                Divider(height: 1, color: palette.divider),
                const SizedBox(height: 10),

                // Section 5: Preferences, Legal & Support
                const _DrawerSectionLabel(title: 'Preferences & Support'),
                _DrawerTile(
                  icon: Icons.settings_outlined,
                  title: strings.settings,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/settings');
                  },
                ),
                if (isAuthenticated)
                  _DrawerTile(
                    icon: Icons.shield_outlined,
                    title: 'Account Security',
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push('/settings/security');
                    },
                  ),
                _DrawerTile(
                  icon: Icons.support_agent_rounded,
                  title: strings.helpAndSupport,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/support');
                  },
                ),
                _DrawerTile(
                  icon: Icons.share_outlined,
                  title: 'Share Shiromeda',
                  onTap: () {
                    Navigator.of(context).pop();
                    SharePlus.instance.share(
                      ShareParams(
                        text:
                            'Discover authentic Ethiopian cultural fashion, Habesha Kemis & crafts on Shiromeda!',
                      ),
                    );
                  },
                ),
                _DrawerTile(
                  icon: Icons.info_outline_rounded,
                  title: strings.aboutShiromeda,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/settings/about');
                  },
                ),
                _DrawerTile(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Privacy & Terms',
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/info/privacy');
                  },
                ),

                if (isAuthenticated) ...[
                  const SizedBox(height: 14),
                  _DrawerLogoutButton(
                    palette: palette,
                    label: strings.logout,
                    onTap: () => _confirmLogout(context, ref),
                  ),
                ],

                const SizedBox(height: 18),
                Center(
                  child: Text(
                    'Shiromeda Marketplace • v1.0.0',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.mutedText,
                          fontSize: 11.5,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openProtected(
    BuildContext context, {
    required bool isAuthenticated,
    required String featureName,
    required String route,
  }) {
    final navigator = Navigator.of(context);
    final outerContext = navigator.context;
    final router = GoRouter.maybeOf(context);
    navigator.pop();
    if (!isAuthenticated) {
      GuestLoginPrompt.show(outerContext, featureName: featureName);
      return;
    }
    router?.push(route);
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final palette = context.palette;
    final messenger = ScaffoldMessenger.of(context);
    final drawerNav = Navigator.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text(
          'Are you sure you want to log out of your Shiromeda account? Your theme and language preferences will be preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: palette.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authProvider.notifier).logout();
      if (drawerNav.canPop()) {
        drawerNav.pop();
      }
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Logged out. Continuing as Guest.'),
        ),
      );
    }
  }
}

class _DrawerHeader extends StatelessWidget {
  const _DrawerHeader({
    required this.palette,
    required this.isAuthenticated,
    required this.user,
    required this.walletBalance,
    required this.freePostsRemaining,
    required this.freePostsLimit,
    required this.strings,
    required this.onNavigate,
  });

  final ShiromedaPalette palette;
  final bool isAuthenticated;
  final UserModel? user;
  final double walletBalance;
  final int? freePostsRemaining;
  final int freePostsLimit;
  final AppStrings strings;
  final void Function(String route, {Object? extra}) onNavigate;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: palette.secondaryBackground,
          ),
        ),
        Positioned.fill(
          child: TibebPattern(
            opacity: palette.isDark ? 0.06 : 0.07,
            cellSize: 22,
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Brand & Close Row
                Row(
                  children: [
                    const Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: ShiromedaLogo(size: 26, wordmarkSize: 17),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isAuthenticated
                            ? palette.greenSoft
                            : palette.warningSoft,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isAuthenticated
                              ? palette.primaryGreen.withValues(alpha: 0.25)
                              : palette.goldAccent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        isAuthenticated ? 'Member' : 'Guest',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isAuthenticated
                              ? palette.primaryGreen
                              : palette.warning,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Close menu',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: palette.secondaryText,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!isAuthenticated || user == null)
                  _GuestHeaderCard(
                    palette: palette,
                    onLogin: () => onNavigate('/login'),
                    onRegister: () => onNavigate('/register'),
                  )
                else
                  _RegisteredHeaderCard(
                    palette: palette,
                    user: user!,
                    walletBalance: walletBalance,
                    freePostsRemaining: freePostsRemaining,
                    freePostsLimit: freePostsLimit,
                    onEditProfile: () => onNavigate('/profile/edit'),
                    onWalletTap: () => onNavigate('/wallet'),
                    onTopUpTap: () => onNavigate('/wallet/top-up'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GuestHeaderCard extends StatelessWidget {
  const _GuestHeaderCard({
    required this.palette,
    required this.onLogin,
    required this.onRegister,
  });

  final ShiromedaPalette palette;
  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: palette.greenSoft,
                child: Icon(
                  Icons.person_outline_rounded,
                  color: palette.primaryGreen,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome to Shiromeda',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: palette.primaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Explore Ethiopian cultural fashion & crafts.',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.secondaryText,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.primaryAction,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: onLogin,
                    child: const Text(
                      'Log In',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.primaryGreen,
                      side: BorderSide(color: palette.primaryGreen),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: onRegister,
                    child: const Text(
                      'Create Account',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RegisteredHeaderCard extends StatelessWidget {
  const _RegisteredHeaderCard({
    required this.palette,
    required this.user,
    required this.walletBalance,
    required this.freePostsRemaining,
    required this.freePostsLimit,
    required this.onEditProfile,
    required this.onWalletTap,
    required this.onTopUpTap,
  });

  final ShiromedaPalette palette;
  final UserModel user;
  final double walletBalance;
  final int? freePostsRemaining;
  final int freePostsLimit;
  final VoidCallback onEditProfile;
  final VoidCallback onWalletTap;
  final VoidCallback onTopUpTap;

  @override
  Widget build(BuildContext context) {
    final initials = user.fullName.trim().isEmpty
        ? 'S'
        : user.fullName.trim().substring(0, 1).toUpperCase();
    final contactText = user.email.isNotEmpty ? user.email : user.phone;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
                      ? ShiromedaImage(
                          source: user.avatarUrl,
                          memCacheWidth: 160,
                          placeholderIcon: Icons.person_outline_rounded,
                        )
                      : ColoredBox(
                          color: palette.primaryAction,
                          child: Center(
                            child: Text(
                              initials,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 17,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 10),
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
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.primaryText,
                            ),
                          ),
                        ),
                        if (user.isVerified) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.verified_rounded,
                            size: 15,
                            color: palette.goldAccent,
                          ),
                        ],
                      ],
                    ),
                    if (contactText.isNotEmpty)
                      Text(
                        contactText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.secondaryText,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit Profile',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: palette.primaryGreen,
                ),
                onPressed: onEditProfile,
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Wallet & Posting Allowance Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: palette.secondaryBackground,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onWalletTap,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Wallet Balance',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: palette.secondaryText,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          Formatters.etb(walletBalance),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: palette.primaryGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (freePostsRemaining != null) ...[
                  Container(
                    width: 1,
                    height: 24,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: palette.divider,
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Free Posts',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: palette.secondaryText,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '$freePostsRemaining/$freePostsLimit today',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: palette.primaryText,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onTopUpTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: palette.goldAccent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      '+ Top Up',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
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

class _QuickPreferencesCard extends StatelessWidget {
  const _QuickPreferencesCard({
    required this.palette,
    required this.themeMode,
    required this.language,
    required this.onThemeSelected,
    required this.onLanguageTap,
  });

  final ShiromedaPalette palette;
  final ThemeMode themeMode;
  final AppLanguage language;
  final ValueChanged<ThemeMode> onThemeSelected;
  final VoidCallback onLanguageTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _ThemeChip(
                palette: palette,
                icon: Icons.light_mode_outlined,
                label: 'Light',
                selected: themeMode == ThemeMode.light,
                onTap: () => onThemeSelected(ThemeMode.light),
              ),
              const SizedBox(width: 6),
              _ThemeChip(
                palette: palette,
                icon: Icons.dark_mode_outlined,
                label: 'Dark',
                selected: themeMode == ThemeMode.dark,
                onTap: () => onThemeSelected(ThemeMode.dark),
              ),
              const SizedBox(width: 6),
              _ThemeChip(
                palette: palette,
                icon: Icons.brightness_auto_outlined,
                label: 'Auto',
                selected: themeMode == ThemeMode.system,
                onTap: () => onThemeSelected(ThemeMode.system),
              ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onLanguageTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: palette.secondaryBackground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.language_rounded,
                    size: 16,
                    color: palette.primaryGreen,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Language',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: palette.secondaryText,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    language.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: palette.primaryGreen,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: palette.mutedText,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    required this.palette,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ShiromedaPalette palette;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: selected ? palette.greenSoft : palette.secondaryBackground,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? palette.primaryGreen : palette.border,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? palette.primaryGreen : palette.secondaryText,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? palette.primaryGreen : palette.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerSectionLabel extends StatelessWidget {
  const _DrawerSectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 0.7,
          fontWeight: FontWeight.w700,
          color: palette.secondaryText,
        ),
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    this.activeIcon,
    required this.title,
    this.subtitle,
    this.badgeText,
    this.badgeColor,
    this.badgeSoftColor,
    this.selected = false,
    this.lockedForGuest = false,
    required this.onTap,
  });

  final IconData icon;
  final IconData? activeIcon;
  final String title;
  final String? subtitle;
  final String? badgeText;
  final Color? badgeColor;
  final Color? badgeSoftColor;
  final bool selected;
  final bool lockedForGuest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = selected ? palette.primaryGreen : palette.primaryText;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? palette.greenSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                Icon(
                  selected ? (activeIcon ?? icon) : icon,
                  size: 21,
                  color: selected ? palette.primaryGreen : palette.secondaryText,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.8,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: fg,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: palette.secondaryText,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (badgeText != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badgeSoftColor ?? palette.greenSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badgeText!,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: badgeColor ?? palette.primaryGreen,
                      ),
                    ),
                  ),
                ],
                if (lockedForGuest) ...[
                  const SizedBox(width: 6),
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 15,
                    color: palette.mutedText,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawerLogoutButton extends StatelessWidget {
  const _DrawerLogoutButton({
    required this.palette,
    required this.label,
    required this.onTap,
  });

  final ShiromedaPalette palette;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.errorSoft,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout_rounded, size: 19, color: palette.error),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.error,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

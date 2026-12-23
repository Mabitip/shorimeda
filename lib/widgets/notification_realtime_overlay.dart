import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_router.dart';
import '../core/network/connectivity_provider.dart';
import '../core/services/push_notification_service.dart';
import '../core/theme/shiromeda_palette.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/core_providers.dart';
import '../providers/notifications_provider.dart';

/// Mounts cleanly above the router to:
/// 1. Synchronize notifications & unread counts on app resume and offline reconnection.
/// 2. Display a sleek, dismissible in-app banner when foreground FCM notifications arrive.
class ShiromedaNotificationOverlay extends ConsumerStatefulWidget {
  const ShiromedaNotificationOverlay({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  ConsumerState<ShiromedaNotificationOverlay> createState() =>
      _ShiromedaNotificationOverlayState();
}

class _ShiromedaNotificationOverlayState
    extends ConsumerState<ShiromedaNotificationOverlay>
    with WidgetsBindingObserver {
  StreamSubscription<ForegroundNotificationEvent>? _bannerSub;
  Timer? _hideTimer;
  ForegroundNotificationEvent? _activeBanner;
  bool _wasOnline = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final pushService = ref.read(pushNotificationServiceProvider);
    _bannerSub = pushService.foregroundBannerStream.listen(_showBanner);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bannerSub?.cancel();
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ref.read(authProvider).isAuthenticated) {
      ref.read(notificationsProvider.notifier).syncIncremental();
      ref.read(inboxProvider.notifier).refreshUnreadCount();
    }
  }

  void _showBanner(ForegroundNotificationEvent event) {
    if (!mounted) return;
    final activeConvId = ref.read(activeConversationIdProvider);
    if (activeConvId != null &&
        event.category == 'messages' &&
        event.deepLink == '/messages/$activeConvId') {
      // User is already viewing this conversation thread; avoid duplicate banner noise.
      return;
    }
    _hideTimer?.cancel();
    setState(() => _activeBanner = event);
    _hideTimer = Timer(const Duration(milliseconds: 4500), () {
      if (mounted) {
        setState(() => _activeBanner = null);
      }
    });
  }

  void _dismissBanner() {
    _hideTimer?.cancel();
    if (mounted) {
      setState(() => _activeBanner = null);
    }
  }

  void _openBanner(ForegroundNotificationEvent banner) {
    _dismissBanner();
    if (banner.notificationId != null && banner.notificationId!.isNotEmpty) {
      ref.read(notificationsProvider.notifier).markAsRead(banner.notificationId!);
    }
    ref.read(appRouterProvider).push(banner.deepLink);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(isOnlineProvider, (prev, isOnline) {
      if (!_wasOnline && isOnline && ref.read(authProvider).isAuthenticated) {
        ref.read(notificationsProvider.notifier).syncIncremental();
        ref.read(inboxProvider.notifier).refreshUnreadCount();
      }
      _wasOnline = isOnline;
    });

    final banner = _activeBanner;
    final palette = context.palette;

    return Stack(
      children: [
        widget.child,
        if (banner != null)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            left: 14,
            right: 14,
            child: Material(
              color: Colors.transparent,
              child: Dismissible(
                key: ValueKey('${banner.title}_${banner.notificationId ?? ''}'),
                direction: DismissDirection.up,
                onDismissed: (_) => _dismissBanner(),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openBanner(banner),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: palette.elevatedSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: palette.primaryGreen.withValues(alpha: 0.35),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: palette.greenSoft,
                          child: Icon(
                            _iconForCategory(banner.category),
                            color: palette.primaryGreen,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                banner.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.primaryText,
                                ),
                              ),
                              if (banner.body.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  banner.body,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.secondaryText,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: palette.mutedText,
                          ),
                          onPressed: _dismissBanner,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  IconData _iconForCategory(String category) {
    return switch (category.toLowerCase()) {
      'messages' => Icons.chat_bubble_outline_rounded,
      'wallet' => Icons.account_balance_wallet_outlined,
      'orders' => Icons.local_shipping_outlined,
      'products' => Icons.inventory_2_outlined,
      'promotions' => Icons.local_offer_outlined,
      _ => Icons.notifications_active_outlined,
    };
  }
}

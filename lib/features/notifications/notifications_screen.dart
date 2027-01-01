import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/notification_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/shiromeda_image.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/state_views.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 240) {
      ref.read(notificationsProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmClearAll(BuildContext context) async {
    final palette = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Notification History?'),
        content: const Text(
          'This removes all notifications from your Shiromeda Notification Center. This action cannot be undone.',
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
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(notificationsProvider.notifier).clearAllHistory();
    }
  }

  void _handleNavigation(BuildContext context, NotificationItem item) {
    final deep = item.deepLink;
    if (deep != null && deep.startsWith('/') && !deep.startsWith('//')) {
      context.push(deep);
      return;
    }

    final target = item.targetType?.toLowerCase();
    if (target == 'conversation' && item.targetId != null) {
      context.push('/messages/${item.targetId}');
      return;
    }
    if (item.type == NotificationType.newMessage) {
      context.push('/messages');
      return;
    }
    if (target == 'topup_request') {
      context.push('/wallet/top-up');
      return;
    }
    if (target == 'product' && item.targetId != null) {
      context.push(
        item.type == NotificationType.productRejected
            ? '/my-products/${item.targetId}/edit'
            : '/product/${item.targetId}',
      );
      return;
    }
    if (target == 'order' && item.targetId != null) {
      context.push('/orders/${item.targetId}');
      return;
    }
    if (target == 'wallet' ||
        item.type == NotificationType.walletTopUp ||
        item.type == NotificationType.walletTopUpPending ||
        item.type == NotificationType.walletTransaction) {
      context.push('/wallet');
      return;
    }
    if (item.type == NotificationType.productApproved ||
        item.type == NotificationType.productRejected ||
        item.type == NotificationType.productSold ||
        item.type == NotificationType.productStatus) {
      context.push('/my-products');
      return;
    }
    if (item.type == NotificationType.newOrder ||
        item.type == NotificationType.orderUpdate ||
        item.type == NotificationType.rentalUpdate) {
      context.push('/orders');
      return;
    }
    if (item.type == NotificationType.securityAlert) {
      context.push('/settings/security');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final state = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (auth.isAuthenticated && state.unreadCount > 0)
            TextButton(
              onPressed: () =>
                  ref.read(notificationsProvider.notifier).markAllAsRead(),
              child: const Text('Mark all read'),
            ),
          if (auth.isAuthenticated && state.items.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'clear_read') {
                  ref.read(notificationsProvider.notifier).clearRead();
                } else if (v == 'clear_all') {
                  _confirmClearAll(context);
                }
              },
              itemBuilder: (_) => [
                if (state.items.any((n) => n.isRead))
                  const PopupMenuItem(
                    value: 'clear_read',
                    child: Text('Clear read notifications'),
                  ),
                const PopupMenuItem(
                  value: 'clear_all',
                  child: Text('Clear all history'),
                ),
              ],
            ),
        ],
      ),
      body: !auth.isAuthenticated
          ? EmptyStateView(
              icon: Icons.notifications_none_rounded,
              title: 'Sign in for notifications',
              subtitle:
                  'Receive wallet top-up alerts, order updates, messages, and product approvals.',
              actionLabel: 'Sign In',
              onAction: () => context.push('/login'),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: ref
                        .read(notificationsProvider.notifier)
                        .setSearchQuery,
                    decoration: InputDecoration(
                      hintText: 'Search notifications...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: state.searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                ref
                                    .read(notificationsProvider.notifier)
                                    .setSearchQuery('');
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: NotificationCategoryTab.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final tab = NotificationCategoryTab.values[i];
                      final selected = state.selectedTab == tab;
                      final palette = context.palette;
                      return ChoiceChip(
                        label: Text(
                          tab == NotificationCategoryTab.unread &&
                                  state.unreadCount > 0
                              ? '${tab.label} (${state.unreadCount})'
                              : tab.label,
                        ),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: palette.primaryAction,
                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : palette.primaryText,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                        onSelected: (_) => ref
                            .read(notificationsProvider.notifier)
                            .setTab(tab),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: RefreshIndicator(
                    color: context.palette.primaryGreen,
                    onRefresh: () =>
                        ref.read(notificationsProvider.notifier).loadInitial(),
                    child: state.isLoading && state.items.isEmpty
                        ? const _NotificationListSkeleton()
                        : state.error != null && state.items.isEmpty
                            ? ErrorStateView(
                                message: state.error!,
                                onRetry: () => ref
                                    .read(notificationsProvider.notifier)
                                    .loadInitial(),
                              )
                            : state.items.isEmpty
                                ? EmptyStateView(
                                    icon: Icons.notifications_off_outlined,
                                    title:
                                        'No ${state.selectedTab.label.toLowerCase()} notifications',
                                    subtitle:
                                        'Messages, wallet updates, listings, and orders will appear here in real time.',
                                  )
                                : ListView.separated(
                                    controller: _scrollCtrl,
                                    padding: const EdgeInsets.all(16),
                                    itemCount: state.items.length +
                                        (state.hasMore ? 1 : 0),
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 10),
                                    itemBuilder: (context, index) {
                                      if (index == state.items.length) {
                                        return Center(
                                          child: TextButton(
                                            onPressed: state.isLoadingMore
                                                ? null
                                                : () => ref
                                                    .read(
                                                      notificationsProvider
                                                          .notifier,
                                                    )
                                                    .loadMore(),
                                            child: state.isLoadingMore
                                                ? const SizedBox(
                                                    width: 18,
                                                    height: 18,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                                  )
                                                : const Text(
                                                    'Load older notifications',
                                                  ),
                                          ),
                                        );
                                      }
                                      final item = state.items[index];
                                      return Dismissible(
                                        key: ValueKey(item.id),
                                        direction: DismissDirection.endToStart,
                                        background: Container(
                                          alignment: Alignment.centerRight,
                                          padding:
                                              const EdgeInsets.only(right: 20),
                                          decoration: BoxDecoration(
                                            color: context.palette.error,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: const Icon(
                                            Icons.delete_outline_rounded,
                                            color: Colors.white,
                                          ),
                                        ),
                                        onDismissed: (_) => ref
                                            .read(
                                              notificationsProvider.notifier,
                                            )
                                            .deleteNotification(item.id),
                                        child: _NotificationCard(
                                          item: item,
                                          onTap: () {
                                            ref
                                                .read(
                                                  notificationsProvider
                                                      .notifier,
                                                )
                                                .markAsRead(item.id);
                                            _handleNavigation(context, item);
                                          },
                                        ),
                                      );
                                    },
                                  ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.item, required this.onTap});

  final NotificationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (icon, color) = switch (item.type) {
      NotificationType.productApproved => (
          Icons.check_circle_outline_rounded,
          palette.success
        ),
      NotificationType.productRejected => (
          Icons.highlight_off_rounded,
          palette.error
        ),
      NotificationType.productSold => (
          Icons.sell_outlined,
          palette.primaryGreen
        ),
      NotificationType.walletTopUp ||
      NotificationType.walletTopUpPending ||
      NotificationType.walletTransaction =>
        (
          Icons.account_balance_wallet_outlined,
          palette.warning
        ),
      NotificationType.newOrder ||
      NotificationType.orderUpdate ||
      NotificationType.rentalUpdate =>
        (Icons.local_shipping_outlined, palette.info),
      NotificationType.newMessage => (
          Icons.chat_bubble_outline_rounded,
          palette.primaryGreen
        ),
      NotificationType.securityAlert => (
          Icons.shield_outlined,
          palette.error
        ),
      NotificationType.productStatus => (
          Icons.inventory_2_outlined,
          palette.primaryGreen
        ),
      NotificationType.promotion => (
          Icons.local_offer_outlined,
          palette.goldAccent
        ),
      NotificationType.announcement => (
          Icons.campaign_outlined,
          palette.primaryGreen
        ),
    };

    return Card(
      color: item.isRead
          ? palette.cardBackground
          : palette.greenSoft.withValues(alpha: palette.isDark ? 0.65 : 0.72),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.imageUrl != null && item.imageUrl!.trim().isNotEmpty)
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: ShiromedaImage(
                          source: item.imageUrl,
                          fit: BoxFit.cover,
                          memCacheWidth: 96,
                        ),
                      ),
                    ),
                    Positioned(
                      right: -3,
                      bottom: -3,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: palette.cardBackground,
                          shape: BoxShape.circle,
                          border: Border.all(color: palette.border),
                        ),
                        child: Icon(icon, color: color, size: 11),
                      ),
                    ),
                  ],
                )
              else
                CircleAvatar(
                  radius: 20,
                  backgroundColor: color.withValues(alpha: 0.12),
                  child: Icon(icon, color: color, size: 20),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontWeight: item.isRead
                                  ? FontWeight.w600
                                  : FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (item.priority == 'urgent') ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.error.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'URGENT',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: palette.error,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (!item.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: palette.goldAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.body,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${item.category.toUpperCase()} • ${Formatters.relativeTime(item.createdAt)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationListSkeleton extends StatelessWidget {
  const _NotificationListSkeleton();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 6,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.cardBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: 40, height: 40, borderRadius: 20),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 180, height: 14),
                  SizedBox(height: 8),
                  SkeletonBox(width: double.infinity, height: 12),
                  SizedBox(height: 6),
                  SkeletonBox(width: 110, height: 10),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/shiromeda_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/notification_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/state_views.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
          if (auth.isAuthenticated && state.items.any((n) => n.isRead))
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'clear_read') {
                  ref.read(notificationsProvider.notifier).clearRead();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'clear_read',
                  child: Text('Clear read notifications'),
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
                      return ChoiceChip(
                        label: Text(
                          tab == NotificationCategoryTab.unread &&
                                  state.unreadCount > 0
                              ? '${tab.label} (${state.unreadCount})'
                              : tab.label,
                        ),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: ShiromedaColors.deepGreen,
                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : ShiromedaColors.primaryText,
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
                    color: ShiromedaColors.deepGreen,
                    onRefresh: () =>
                        ref.read(notificationsProvider.notifier).loadInitial(),
                    child: state.isLoading && state.items.isEmpty
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: ShiromedaColors.deepGreen,
                            ),
                          )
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
                                            color: ShiromedaColors.error,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: const Icon(
                                            Icons.delete_outline_rounded,
                                            color: ShiromedaColors.white,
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
    final (icon, color) = switch (item.type) {
      NotificationType.productApproved => (
          Icons.check_circle_outline_rounded,
          ShiromedaColors.success
        ),
      NotificationType.productRejected => (
          Icons.highlight_off_rounded,
          ShiromedaColors.error
        ),
      NotificationType.productSold => (
          Icons.sell_outlined,
          ShiromedaColors.deepGreen
        ),
      NotificationType.walletTopUp ||
      NotificationType.walletTopUpPending ||
      NotificationType.walletTransaction =>
        (
          Icons.account_balance_wallet_outlined,
          ShiromedaColors.ethiopianGoldDark
        ),
      NotificationType.newOrder ||
      NotificationType.orderUpdate ||
      NotificationType.rentalUpdate =>
        (Icons.local_shipping_outlined, ShiromedaColors.info),
      NotificationType.newMessage => (
          Icons.chat_bubble_outline_rounded,
          ShiromedaColors.deepGreen
        ),
      NotificationType.securityAlert => (
          Icons.shield_outlined,
          ShiromedaColors.error
        ),
      NotificationType.productStatus => (
          Icons.inventory_2_outlined,
          ShiromedaColors.deepGreen
        ),
      NotificationType.promotion => (
          Icons.local_offer_outlined,
          ShiromedaColors.ethiopianGoldDark
        ),
      NotificationType.announcement => (
          Icons.campaign_outlined,
          ShiromedaColors.deepGreen
        ),
    };

    return Card(
      color: item.isRead
          ? Theme.of(context).cardTheme.color
          : ShiromedaColors.deepGreenSoft.withValues(alpha: 0.65),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                        if (!item.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: ShiromedaColors.ethiopianGold,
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
                      '${item.category.toUpperCase()} • ${Formatters.dateTimeShort(item.createdAt)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: ShiromedaColors.mutedText,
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/order_model.dart';
import '../../providers/orders_provider.dart';
import '../../widgets/shiromeda_image.dart';
import '../../widgets/state_views.dart';

class MyOrdersScreen extends ConsumerStatefulWidget {
  const MyOrdersScreen({super.key, this.initialTab});

  final String? initialTab;

  @override
  ConsumerState<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends ConsumerState<MyOrdersScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final initialStatus = widget.initialTab == 'tracking'
        ? OrderStatus.shipped
        : null;
    Future.microtask(
      () => ref.read(ordersProvider.notifier).load(
            status: initialStatus,
            clearStatus: initialStatus == null,
          ),
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(ordersProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ordersProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initialTab == 'tracking' ? 'Order Tracking' : 'My Orders',
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 50,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All Orders'),
                    selected: state.selectedStatus == null,
                    onSelected: (_) => ref
                        .read(ordersProvider.notifier)
                        .load(clearStatus: true),
                  ),
                ),
                ...OrderStatus.values.map(
                  (status) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(status.label),
                      selected: state.selectedStatus == status,
                      onSelected: (_) =>
                          ref.read(ordersProvider.notifier).load(status: status),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: state.isLoading && state.items.isEmpty
                ? Center(
                    child: CircularProgressIndicator(
                      color: context.palette.primaryGreen,
                    ),
                  )
                : state.error != null && state.items.isEmpty
                    ? ErrorStateView(
                        message: state.error!,
                        onRetry: () => ref.read(ordersProvider.notifier).load(),
                      )
                    : state.items.isEmpty
                        ? EmptyStateView(
                            icon: Icons.shopping_bag_outlined,
                            title: 'No orders found',
                            subtitle:
                                'Your cultural fashion purchases and order tracking updates will appear here.',
                            actionLabel: 'Browse Marketplace',
                            onAction: () => context.go('/discover'),
                          )
                        : RefreshIndicator(
                            color: context.palette.primaryGreen,
                            onRefresh: () =>
                                ref.read(ordersProvider.notifier).load(),
                            child: ListView.separated(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(16),
                              itemCount: state.items.length +
                                  (state.isLoadingMore ? 1 : 0),
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                if (index >= state.items.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                }
                                final order = state.items[index];
                                return _OrderCard(
                                  order: order,
                                  onTap: () => context.push(
                                    '/orders/${order.id}',
                                    extra: order,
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

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});

  final OrderModel order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final statusColor = switch (order.status) {
      OrderStatus.delivered => palette.success,
      OrderStatus.cancelled => palette.error,
      OrderStatus.shipped || OrderStatus.confirmed => palette.primaryGreen,
      OrderStatus.processing || OrderStatus.pending => palette.warning,
    };

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 68,
                  height: 68,
                  child: order.productImage != null &&
                          order.productImage!.isNotEmpty
                      ? ShiromedaImage(
                          source: order.productImage,
                          fit: BoxFit.cover,
                          memCacheWidth: 160,
                        )
                      : Container(
                          color: palette.inputBackground,
                          child: const Icon(Icons.shopping_bag_outlined),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order #${order.orderNumber}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      order.productTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${Formatters.etb(order.totalAmount)} • ${Formatters.dateShort(order.createdAt)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: ShiromedaColors.deepGreen,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      order.status.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: ShiromedaColors.mutedText,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

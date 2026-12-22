import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../config/api_config.dart';
import '../../../core/theme/shiromeda_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/product_model.dart';
import '../../../providers/posting_provider.dart';
import '../../../providers/profile_provider.dart';
import '../../../widgets/skeleton_loader.dart';
import '../../../widgets/state_views.dart';
import '../widgets/delete_confirmation_dialog.dart';
import '../widgets/product_card.dart';
import '../widgets/sold_out_confirmation_dialog.dart';

class MyProductsScreen extends ConsumerStatefulWidget {
  const MyProductsScreen({super.key, this.initialStatus});

  final ProductStatus? initialStatus;

  @override
  ConsumerState<MyProductsScreen> createState() => _MyProductsScreenState();
}

class _MyProductsScreenState extends ConsumerState<MyProductsScreen> {
  final _scrollController = ScrollController();
  ListingType? _listingFilter;
  bool _unavailableOnly = false;

  static const _tabs = <ProductStatus?>[
    null, // All Products
    ProductStatus.active,
    ProductStatus.pending,
    ProductStatus.sold,
    ProductStatus.rejected,
    ProductStatus.expired,
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(myProductsProvider.notifier).load(
            status: widget.initialStatus,
            clearStatus: widget.initialStatus == null,
          ),
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(myProductsProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _handleMarkSoldOut(ProductModel product) async {
    final confirmed = await SoldOutConfirmationDialog.show(
      context,
      productTitle: product.title,
    );
    if (!confirmed || !mounted) return;

    final updated =
        await ref.read(myProductsProvider.notifier).markAsSoldOut(product.id);
    if (!mounted) return;
    if (updated != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: ShiromedaColors.deepGreen,
          content: Text('Product marked as Sold Out.'),
        ),
      );
    } else if (ref.read(myProductsProvider).error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ref.read(myProductsProvider).error!)),
      );
    }
  }

  Future<void> _handleMarkAvailable(ProductModel product) async {
    final confirmed = await RestoreProductConfirmationDialog.show(
      context,
      productTitle: product.title,
    );
    if (!confirmed || !mounted) return;

    final updated = await ref
        .read(myProductsProvider.notifier)
        .markAsAvailable(product.id);
    if (!mounted) return;
    if (updated != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: ShiromedaColors.deepGreen,
          content: Text('Product restored to Available.'),
        ),
      );
    } else if (ref.read(myProductsProvider).error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ref.read(myProductsProvider).error!)),
      );
    }
  }

  Future<void> _handleDelete(ProductModel product) async {
    final confirmed = await DeleteConfirmationDialog.show(
      context,
      productTitle: product.title,
    );
    if (!confirmed || !mounted) return;

    final deleted =
        await ref.read(myProductsProvider.notifier).deleteProduct(product.id);
    if (!mounted) return;
    if (deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product deleted.')),
      );
    } else if (ref.read(myProductsProvider).error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ref.read(myProductsProvider).error!)),
      );
    }
  }

  Future<void> _handleRepost(ProductModel product) async {
    final allowance =
        await ref.read(postingProvider.notifier).fetchAllowance();
    if (!mounted) return;
    if (allowance == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to verify daily posting allowance.'),
        ),
      );
      return;
    }

    var confirmDeduction = false;
    if (allowance.requiresWalletPayment) {
      if (!allowance.hasSufficientBalance) {
        final goTopUp = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Insufficient Wallet Balance'),
            content: const Text(
              'Your wallet balance is insufficient. Please top up your wallet to continue.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Top Up Wallet'),
              ),
            ],
          ),
        );
        if (goTopUp == true && mounted) {
          context.push('/wallet/top-up');
        }
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Repost Expired Product'),
          content: Text(
            'Free posts remaining today: 0/${allowance.dailyFreeLimit}.\n'
            'Additional posting fee: ${Formatters.etb(allowance.paidPostFeeEtb)}.\n\n'
            'Repost "${product.title}"?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm & Repost'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      confirmDeduction = true;
    }

    final reposted = await ref.read(myProductsProvider.notifier).repostProduct(
          product.id,
          confirmWalletDeduction: confirmDeduction,
        );
    if (!mounted) return;
    if (reposted != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: ShiromedaColors.deepGreen,
          content: Text('Product reposted successfully!'),
        ),
      );
    }
  }

  void _shareProduct(ProductModel product) {
    final location = product.publicLocationText;
    SharePlus.instance.share(
      ShareParams(
        text:
            '${product.title} — ${Formatters.etb(product.price, isRent: product.listingType == ListingType.rent, rentPeriod: product.rentPeriod)}\n'
            'Location: $location\n'
            '${ApiConfig.baseUrl}/products/${product.id}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(myProductsProvider);
    final stats = state.effectiveStats;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Products'),
        actions: [
          IconButton(
            tooltip: 'Sold Products',
            icon: const Icon(Icons.sell_outlined),
            onPressed: () => context.push('/my-products/sold'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: ShiromedaColors.deepGreen,
        foregroundColor: ShiromedaColors.white,
        onPressed: () => context.push('/sell'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Product'),
      ),
      body: Column(
        children: [
          // Product Statistics Strip
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _StatPill(
                    label: 'Total',
                    count: stats.totalProducts,
                    color: ShiromedaColors.deepGreen,
                    onTap: () => ref
                        .read(myProductsProvider.notifier)
                        .load(clearStatus: true),
                  ),
                  _StatPill(
                    label: 'Active',
                    count: stats.activeProducts,
                    color: ShiromedaColors.success,
                    onTap: () => ref
                        .read(myProductsProvider.notifier)
                        .load(status: ProductStatus.active),
                  ),
                  _StatPill(
                    label: 'Pending',
                    count: stats.pendingApproval,
                    color: ShiromedaColors.ethiopianGoldDark,
                    onTap: () => ref
                        .read(myProductsProvider.notifier)
                        .load(status: ProductStatus.pending),
                  ),
                  _StatPill(
                    label: 'Sold Out',
                    count: stats.soldOutProducts,
                    color: ShiromedaColors.deepGreen,
                    onTap: () => ref
                        .read(myProductsProvider.notifier)
                        .load(status: ProductStatus.sold),
                  ),
                  _StatPill(
                    label: 'Rejected',
                    count: stats.rejectedProducts,
                    color: ShiromedaColors.error,
                    onTap: () => ref
                        .read(myProductsProvider.notifier)
                        .load(status: ProductStatus.rejected),
                  ),
                  _StatPill(
                    label: 'Expired',
                    count: stats.expiredProducts,
                    color: ShiromedaColors.secondaryText,
                    onTap: () => ref
                        .read(myProductsProvider.notifier)
                        .load(status: ProductStatus.expired),
                  ),
                ],
              ),
            ),
          ),

          // My Rentals / My Sales Segmented Filter
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _listingFilter == null && !_unavailableOnly,
                  showCheckmark: false,
                  onSelected: (_) => setState(() {
                    _listingFilter = null;
                    _unavailableOnly = false;
                  }),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('My Rentals'),
                  selected: _listingFilter == ListingType.rent,
                  showCheckmark: false,
                  onSelected: (_) => setState(() {
                    _listingFilter = ListingType.rent;
                    _unavailableOnly = false;
                  }),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('My Sales'),
                  selected: _listingFilter == ListingType.buy,
                  showCheckmark: false,
                  onSelected: (_) => setState(() {
                    _listingFilter = ListingType.buy;
                    _unavailableOnly = false;
                  }),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Unavailable'),
                  selected: _unavailableOnly,
                  showCheckmark: false,
                  onSelected: (_) => setState(() {
                    _unavailableOnly = !_unavailableOnly;
                    if (_unavailableOnly) _listingFilter = null;
                  }),
                ),
              ],
            ),
          ),

          // Filtering Tabs
          SizedBox(
            height: 48,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              children: _tabs.map((status) {
                final label = status?.label ?? 'All Products';
                final selected = state.selectedStatus == status;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => ref
                        .read(myProductsProvider.notifier)
                        .load(
                          status: status,
                          clearStatus: status == null,
                        ),
                  ),
                );
              }).toList(),
            ),
          ),

          Expanded(
            child: state.isLoading && state.items.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      children: [
                        SkeletonBox(height: 140, width: double.infinity),
                        SizedBox(height: 12),
                        SkeletonBox(height: 140, width: double.infinity),
                      ],
                    ),
                  )
                : state.error != null && state.items.isEmpty
                    ? ErrorStateView(
                        message: state.error!,
                        onRetry: () =>
                            ref.read(myProductsProvider.notifier).load(),
                      )
                    : state.items.isEmpty
                        ? EmptyStateView(
                            icon: Icons.inventory_2_outlined,
                            title: 'No products in this view',
                            subtitle:
                                'Create your first listing to start selling or renting authentic Ethiopian fashion.',
                            actionLabel: 'Create Product',
                            onAction: () => context.push('/sell'),
                          )
                        : RefreshIndicator(
                            color: ShiromedaColors.deepGreen,
                            onRefresh: () =>
                                ref.read(myProductsProvider.notifier).load(),
                            child: Builder(
                              builder: (context) {
                                final filteredItems = state.items.where((item) {
                                  if (_unavailableOnly) {
                                    return !item.isAvailable ||
                                        item.availabilityStatus != 'available';
                                  }
                                  if (_listingFilter != null) {
                                    return item.listingType == _listingFilter;
                                  }
                                  return true;
                                }).toList();

                                if (filteredItems.isEmpty) {
                                  return const EmptyStateView(
                                    icon: Icons.inventory_2_outlined,
                                    title: 'No matching listings',
                                    subtitle:
                                        'Try another tab or upload a new Rent/Sale listing.',
                                  );
                                }

                                return ListView.separated(
                                  controller: _scrollController,
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 12, 16, 84),
                                  itemCount: filteredItems.length +
                                      (state.isLoadingMore ? 1 : 0),
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 12),
                                  itemBuilder: (context, index) {
                                    if (index >= filteredItems.length) {
                                      return const Padding(
                                        padding: EdgeInsets.all(16),
                                        child: Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                      );
                                    }
                                    final item = filteredItems[index];
                                    return SellerProductCard(
                                      product: item,
                                      isBusy: state.busyProductId == item.id,
                                      onView: () => context.push(
                                        '/product/${item.id}',
                                        extra: item,
                                      ),
                                      onEdit: () async {
                                        await context.push(
                                          '/my-products/${item.id}/edit',
                                          extra: item,
                                        );
                                      },
                                      onDelete: () => _handleDelete(item),
                                      onShare: () => _shareProduct(item),
                                      onMarkSoldOut:
                                          item.status == ProductStatus.active
                                              ? () => _handleMarkSoldOut(item)
                                              : null,
                                      onMarkAvailable:
                                          item.status == ProductStatus.sold
                                              ? () => _handleMarkAvailable(item)
                                              : null,
                                      onRepost: item.status == ProductStatus.expired
                                          ? () => _handleRepost(item)
                                          : null,
                                      onIncrementQuantity: () => ref
                                          .read(myProductsProvider.notifier)
                                          .updateQuantity(
                                            item.id,
                                            item.quantity + 1,
                                          ),
                                      onDecrementQuantity: item.quantity > 0
                                          ? () => ref
                                              .read(myProductsProvider.notifier)
                                              .updateQuantity(
                                                item.id,
                                                item.quantity - 1,
                                              )
                                          : null,
                                    );
                                  },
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

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.count,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

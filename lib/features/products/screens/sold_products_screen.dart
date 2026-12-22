import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../../config/api_config.dart';
import '../../../core/theme/shiromeda_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/product_model.dart';
import '../../../providers/profile_provider.dart';
import '../../../widgets/state_views.dart';
import '../widgets/delete_confirmation_dialog.dart';
import '../widgets/product_card.dart';
import '../widgets/sold_out_confirmation_dialog.dart';

class SoldProductsScreen extends ConsumerStatefulWidget {
  const SoldProductsScreen({super.key});

  @override
  ConsumerState<SoldProductsScreen> createState() => _SoldProductsScreenState();
}

class _SoldProductsScreenState extends ConsumerState<SoldProductsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref
          .read(myProductsProvider.notifier)
          .load(status: ProductStatus.sold),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(myProductsProvider);
    final soldItems =
        state.items.where((p) => p.status == ProductStatus.sold).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Sold Products')),
      body: state.isLoading && soldItems.isEmpty
          ? const Center(
              child: CircularProgressIndicator(
                color: ShiromedaColors.deepGreen,
              ),
            )
          : state.error != null && soldItems.isEmpty
              ? ErrorStateView(
                  message: state.error!,
                  onRetry: () => ref
                      .read(myProductsProvider.notifier)
                      .load(status: ProductStatus.sold),
                )
              : soldItems.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.sell_outlined,
                      title: 'No sold products yet',
                      subtitle:
                          'Products you mark as Sold Out will be preserved here with their details and history.',
                    )
                  : RefreshIndicator(
                      color: ShiromedaColors.deepGreen,
                      onRefresh: () => ref
                          .read(myProductsProvider.notifier)
                          .load(status: ProductStatus.sold),
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: soldItems.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final item = soldItems[index];
                          return SellerProductCard(
                            product: item,
                            isBusy: state.busyProductId == item.id,
                            onView: () =>
                                context.push('/product/${item.id}', extra: item),
                            onEdit: () => context.push(
                              '/my-products/${item.id}/edit',
                              extra: item,
                            ),
                            onDelete: () async {
                              final ok = await DeleteConfirmationDialog.show(
                                context,
                                productTitle: item.title,
                              );
                              if (ok) {
                                await ref
                                    .read(myProductsProvider.notifier)
                                    .deleteProduct(item.id);
                              }
                            },
                            onShare: () => SharePlus.instance.share(
                              ShareParams(
                                text:
                                    '${item.title} (${Formatters.etb(item.price)}) on Shiromeda: ${ApiConfig.baseUrl}/products/${item.id}',
                              ),
                            ),
                            onMarkAvailable: () async {
                              final ok =
                                  await RestoreProductConfirmationDialog.show(
                                context,
                                productTitle: item.title,
                              );
                              if (ok && mounted) {
                                final restored = await ref
                                    .read(myProductsProvider.notifier)
                                    .markAsAvailable(item.id);
                                if (restored != null && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      backgroundColor:
                                          ShiromedaColors.deepGreen,
                                      content: Text(
                                        'Product marked as Available.',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                          );
                        },
                      ),
                    ),
    );
  }
}

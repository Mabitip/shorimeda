import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/shiromeda_colors.dart';
import '../../providers/core_providers.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../widgets/product_card.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/state_views.dart';

class RecentlyViewedScreen extends ConsumerWidget {
  const RecentlyViewedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncItems = ref.watch(recentlyViewedProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recently Viewed'),
        actions: [
          IconButton(
            tooltip: 'Clear history',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () async {
              await ref.read(localCacheServiceProvider).clearRecentlyViewed();
              ref.invalidate(recentlyViewedProvider);
            },
          ),
        ],
      ),
      body: asyncItems.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: ProductGridSkeleton(),
        ),
        error: (err, _) => ErrorStateView(
          message: err.toString(),
          onRetry: () => ref.invalidate(recentlyViewedProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return EmptyStateView(
              icon: Icons.history_rounded,
              title: 'No recently viewed items',
              subtitle:
                  'Products you open while browsing Shiromeda will appear here for quick access.',
              actionLabel: 'Explore Marketplace',
              onAction: () => context.go('/discover'),
            );
          }
          return RefreshIndicator(
            color: ShiromedaColors.deepGreen,
            onRefresh: () async => ref.invalidate(recentlyViewedProvider),
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.65,
              ),
              itemBuilder: (context, index) {
                final product = items[index];
                return ProductCard(
                  product: product,
                  isWishlisted:
                      ref.watch(wishlistProvider).savedIds.contains(product.id),
                  onTap: () => context.push('/product/${product.id}'),
                  onWishlistTap: () =>
                      ref.read(wishlistProvider.notifier).toggle(product),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

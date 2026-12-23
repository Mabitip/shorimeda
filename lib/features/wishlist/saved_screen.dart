import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../config/api_config.dart';
import '../../core/theme/shiromeda_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../widgets/product_card.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/state_views.dart';
import '../../widgets/tibeb_pattern.dart';
import '../shell/main_shell.dart';

class SavedScreen extends ConsumerWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final wishlist = ref.watch(wishlistProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Menu',
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => openShiromedaDrawer(context),
        ),
        title: const Text('Saved Items'),
      ),
      body: TibebCulturalBackground(
        patternOpacity: 0.045,
        child: Column(
          children: [
            const TibebWovenStrip(height: 5),
            Expanded(
              child: !auth.isAuthenticated
          ? EmptyStateView(
              icon: Icons.favorite_border_rounded,
              title: 'Sign in to view saved items',
              subtitle:
                  'Save your favorite Habesha Kemis, jewelry, and cultural crafts across devices.',
              actionLabel: 'Sign In',
              onAction: () => context.push('/login'),
            )
          : RefreshIndicator(
              color: ShiromedaColors.deepGreen,
              onRefresh: () =>
                  ref.read(wishlistProvider.notifier).loadWishlist(),
              child: wishlist.isLoading && wishlist.items.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: ProductGridSkeleton(),
                    )
                  : wishlist.error != null && wishlist.items.isEmpty
                      ? ErrorStateView(
                          message: wishlist.error!,
                          onRetry: () => ref
                              .read(wishlistProvider.notifier)
                              .loadWishlist(),
                        )
                      : wishlist.items.isEmpty
                          ? EmptyStateView(
                              icon: Icons.favorite_border_rounded,
                              title: 'Your wishlist is empty',
                              subtitle:
                                  'Tap the heart icon on any cultural item to save it here.',
                              actionLabel: 'Discover Items',
                              onAction: () => context.go('/discover'),
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: wishlist.items.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                                childAspectRatio: 0.62,
                              ),
                              itemBuilder: (context, index) {
                                final product = wishlist.items[index];
                                final unavailable = !product.isAvailable ||
                                    product.status == ProductStatus.sold ||
                                    product.status == ProductStatus.expired;
                                return Stack(
                                  children: [
                                    ProductCard(
                                      product: product,
                                      isWishlisted: true,
                                      onTap: () {
                                        if (unavailable) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'This item is currently unavailable or sold.',
                                              ),
                                            ),
                                          );
                                          return;
                                        }
                                        context.push('/product/${product.id}');
                                      },
                                      onWishlistTap: () => ref
                                          .read(wishlistProvider.notifier)
                                          .toggle(product),
                                    ),
                                    Positioned(
                                      top: 8,
                                      left: 8,
                                      child: Material(
                                        color: Colors.black54,
                                        shape: const CircleBorder(),
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () => SharePlus.instance.share(
                                            ShareParams(
                                              text:
                                                  '${product.title} (${Formatters.etb(product.price)}) on Shiromeda: ${ApiConfig.baseUrl}/products/${product.id}',
                                            ),
                                          ),
                                          child: const Padding(
                                            padding: EdgeInsets.all(6),
                                            child: Icon(
                                              Icons.share_outlined,
                                              size: 16,
                                              color: ShiromedaColors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (unavailable)
                                      Positioned(
                                        bottom: 92,
                                        left: 8,
                                        right: 8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: ShiromedaColors.error
                                                .withValues(alpha: 0.9),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'Unavailable',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: ShiromedaColors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
            ),
            ),
          ],
        ),
      ),
    );
  }
}

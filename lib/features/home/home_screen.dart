import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../config/api_config.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../models/banner_model.dart';
import '../../models/category_model.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/discover_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/locale_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../widgets/ad_banner_widget.dart';
import '../../widgets/product_card.dart';
import '../../widgets/shiromeda_image.dart';
import '../../widgets/shiromeda_logo.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/state_views.dart';
import '../../widgets/tibeb_mode_selector.dart';
import '../../widgets/tibeb_pattern.dart';
import '../settings/widgets/guest_login_prompt.dart';
import '../shell/main_shell.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final PageController _bannerController = PageController(viewportFraction: 0.92);
  int _bannerIndex = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    Future.microtask(() {
      if (ref.read(authProvider).isAuthenticated) {
        ref.read(inboxProvider.notifier).refreshUnreadCount();
      }
    });
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 320) {
      ref.read(homeProvider.notifier).loadMoreProducts();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _bannerController.dispose();
    super.dispose();
  }

  void _handleWishlist(ProductModel product) {
    if (!ref.read(authProvider).isAuthenticated &&
        !ApiConfig.allowSampleCatalog) {
      context.push('/login');
      return;
    }
    ref.read(wishlistProvider.notifier).toggle(product);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<List<ProductModel>>(
      homeProvider.select((s) => s.allProducts),
      (prev, next) {
        if (next.isNotEmpty && !identical(prev, next)) {
          precacheProductThumbnails(
            context,
            next.map((p) => p.primaryImage),
          );
        }
      },
    );

    final selectedMode = ref.watch(homeProvider.select((s) => s.selectedMode));
    final feed = ref.watch(homeProvider.select((s) => s.feed));
    final allProducts = ref.watch(homeProvider.select((s) => s.allProducts));
    final isLoading = ref.watch(homeProvider.select((s) => s.isLoading));
    final error = ref.watch(homeProvider.select((s) => s.error));
    final lang = ref.watch(localeProvider);
    final strings = AppStrings(lang);
    final city = ref.watch(selectedCityProvider);
    final unreadCount = ref.watch(
      notificationsProvider.select((s) => s.unreadCount),
    );
    final unreadMessages = ref.watch(
      inboxProvider.select((s) => s.unreadTotal),
    );
    final savedIds = ref.watch(
      wishlistProvider.select((s) => s.savedIds),
    );
    final palette = context.palette;

    final categories = feed?.categories ?? CategoryModel.canonicalCategories;

    return Scaffold(
      body: TibebCulturalBackground(
        patternOpacity: 0.05,
        child: RefreshIndicator(
          color: palette.primaryGreen,
          onRefresh: () =>
              ref.read(homeProvider.notifier).loadInitial(forceRefresh: true),
          child: CustomScrollView(
            controller: _scrollController,
            scrollCacheExtent: const ScrollCacheExtent.pixels(560),
            slivers: [
              // Clean Brand Header with Centered Location & Messages/Notifications
              SliverAppBar(
                floating: true,
                snap: true,
                automaticallyImplyLeading: false,
                titleSpacing: 8,
                title: Row(
                  children: [
                    IconButton(
                      tooltip: 'Menu',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      icon: const Icon(Icons.menu_rounded),
                      onPressed: () => openShiromedaDrawer(context),
                    ),
                    const SizedBox(width: 2),
                    const ShiromedaLogo(size: 26, wordmarkSize: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Center(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _pickCity(context, city),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 16,
                                  color: palette.secondaryText,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              city,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: palette.primaryText,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 16,
                                            color: palette.secondaryText,
                                          ),
                                        ],
                                      ),
                                      Text(
                                        'Ethiopia',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: palette.secondaryText,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                actions: [
                  Stack(
                    children: [
                      IconButton(
                        tooltip: 'Messages',
                        icon: const Icon(Icons.chat_bubble_outline_rounded),
                        onPressed: () {
                          if (!ref.read(authProvider).isAuthenticated) {
                            GuestLoginPrompt.show(
                              context,
                              featureName: 'Messages',
                            );
                            return;
                          }
                          context.push('/messages');
                        },
                      ),
                      if (unreadMessages > 0)
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: palette.primaryGreen,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              unreadMessages > 9 ? '9+' : '$unreadMessages',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: ShiromedaColors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Stack(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.notifications_none_rounded),
                        onPressed: () => context.push('/notifications'),
                      ),
                      if (unreadCount > 0)
                        Positioned(
                          right: 9,
                          top: 9,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: palette.goldAccent,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              unreadCount > 9 ? '9+' : '$unreadCount',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: ShiromedaColors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 4),
                ],
              ),

              // Sleek Rent / Buy Selector + Explore All
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: TibebModeBar(
                    isRentSelected: selectedMode == ListingType.rent,
                    onSelectRent: () =>
                        ref.read(homeProvider.notifier).setMode(ListingType.rent),
                    onSelectBuy: () =>
                        ref.read(homeProvider.notifier).setMode(ListingType.buy),
                    onExploreAll: () {
                      ref.read(discoverProvider.notifier).applyFilters(
                            clearListingType: true,
                            clearCategory: true,
                          );
                      context.go('/discover');
                    },
                  ),
                ),
              ),

              // Search Input + Dedicated Square Filter Button
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            ref.read(discoverProvider.notifier).applyFilters(
                                  listingType: selectedMode,
                                );
                            context.push('/search');
                          },
                          child: Container(
                            height: 46,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: palette.cardBackground,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: palette.border),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.search_rounded,
                                  color: palette.secondaryText,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    strings.searchHint,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: palette.secondaryText,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Material(
                        color: palette.cardBackground,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            ref.read(discoverProvider.notifier).applyFilters(
                                  listingType: selectedMode,
                                );
                            context.go('/discover');
                          },
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: palette.border),
                            ),
                            child: Icon(
                              Icons.tune_rounded,
                              color: palette.primaryText,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Promotional Banner Carousel (Dynamic Admin Ads with graceful fallback)
            SliverToBoxAdapter(
              child: AdPlacementSlot(
                placement: 'HOME_TOP',
                audience: selectedMode == ListingType.rent
                    ? 'rental_interested'
                    : 'sale_interested',
                padding: const EdgeInsets.only(top: 10, bottom: 4, left: 16, right: 16),
                fallbackWidget: _BannerCarousel(
                  banners: feed?.banners ?? const [],
                  controller: _bannerController,
                  currentIndex: _bannerIndex,
                  onPageChanged: (i) => setState(() => _bannerIndex = i),
                  onBannerTap: (banner) {
                    if (banner.occasion != null) {
                      ref
                          .read(discoverProvider.notifier)
                          .selectFilterChip(banner.occasion!);
                    }
                    context.go('/discover');
                  },
                ),
              ),
            ),

            // Mode-specific Rent/Buy Promotional Placement
            SliverToBoxAdapter(
              child: AdPlacementSlot(
                placement: selectedMode == ListingType.rent
                    ? 'RENT_SECTION'
                    : 'BUY_SECTION',
                audience: selectedMode == ListingType.rent
                    ? 'rental_interested'
                    : 'sale_interested',
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              ),
            ),

            // Popular Cultural Collections (Circular Thumbnail Pills)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Cultural Collections',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    TextButton.icon(
                      onPressed: () => context.go('/discover'),
                      icon: const Text('See All'),
                      label: const Icon(Icons.arrow_forward_rounded, size: 16),
                    ),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: SizedBox(
                height: 48,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final cat = categories[index];
                    return InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () {
                        ref
                            .read(discoverProvider.notifier)
                            .applyFilters(category: cat.id);
                        context.go('/discover');
                      },
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
                        decoration: BoxDecoration(
                          color: palette.cardBackground,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ClipOval(
                              child: SizedBox(
                                width: 32,
                                height: 32,
                                child: cat.imageUrl != null &&
                                        cat.imageUrl!.isNotEmpty
                                    ? ShiromedaImage(
                                        source: cat.imageUrl!,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 96,
                                      )
                                    : Container(
                                        color: palette.greenSoft,
                                        child: Icon(
                                          Icons.checkroom_rounded,
                                          size: 16,
                                          color: palette.primaryGreen,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 112),
                              child: Text(
                                cat.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.15,
                                  color: palette.primaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // Loading / Error / Dynamic Home Sections
            if (isLoading && feed == null && allProducts.isEmpty)
              const SliverPadding(
                padding: EdgeInsets.all(16),
                sliver: SliverToBoxAdapter(child: ProductGridSkeleton()),
              )
            else if (error != null &&
                feed == null &&
                allProducts.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorStateView(
                  message: error,
                  onRetry: () => ref
                      .read(homeProvider.notifier)
                      .loadInitial(forceRefresh: true),
                ),
              )
            else ...[
              if (feed != null && feed.featuredKemis.isNotEmpty)
                ..._buildHorizontalSection(
                  context,
                  title: 'Featured Habesha Kemis',
                  products: feed.featuredKemis,
                  wishlistIds: savedIds,
                ),
              if (feed != null && feed.trendingProducts.isNotEmpty)
                ..._buildHorizontalSection(
                  context,
                  title: 'Trending Across Ethiopia',
                  products: feed.trendingProducts,
                  wishlistIds: savedIds,
                ),
              if (feed != null && feed.newArrivals.isNotEmpty)
                ..._buildHorizontalSection(
                  context,
                  title: 'New Arrivals',
                  products: feed.newArrivals,
                  wishlistIds: savedIds,
                ),
              if (feed != null && feed.recommendedProducts.isNotEmpty)
                ..._buildHorizontalSection(
                  context,
                  title: 'Recommended for You',
                  products: feed.recommendedProducts,
                  wishlistIds: savedIds,
                ),
              if (feed != null && feed.nearbyProducts.isNotEmpty)
                ..._buildHorizontalSection(
                  context,
                  title: 'Near $city',
                  products: feed.nearbyProducts,
                  wishlistIds: savedIds,
                ),

              // Home Promotional Section & Between-Listings Ad Placements
              const SliverToBoxAdapter(
                child: AdPlacementSlot(
                  placement: 'HOME_PROMO',
                  padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
                ),
              ),
              const SliverToBoxAdapter(
                child: AdPlacementSlot(
                  placement: 'BETWEEN_LISTINGS',
                  padding: EdgeInsets.fromLTRB(16, 6, 16, 6),
                ),
              ),

              // Main 2-column infinite-scroll marketplace grid
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        selectedMode == ListingType.rent
                            ? 'Available Cultural Rentals'
                            : 'Habesha Items for Sale',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
              ),

              if (allProducts.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: EmptyStateView(
                      icon: Icons.storefront_outlined,
                      title: selectedMode == ListingType.rent
                          ? 'No rental listings available'
                          : 'No sale listings available',
                      subtitle: selectedMode == ListingType.rent
                          ? 'Switch to Buy or Explore All, or list an outfit for rent.'
                          : 'Switch to Rent or Explore All, or list an item for sale.',
                      actionLabel: 'Refresh',
                      onAction: () =>
                          ref.read(homeProvider.notifier).loadInitial(),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.65,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final product = allProducts[index];
                        return ProductCard(
                          product: product,
                          isWishlisted: savedIds.contains(product.id) ||
                              product.isWishlisted,
                          onTap: () => context.push('/product/${product.id}'),
                          onWishlistTap: () => _handleWishlist(product),
                        );
                      },
                      childCount: allProducts.length,
                    ),
                  ),
                ),

              SliverToBoxAdapter(
                child: Consumer(
                  builder: (context, ref, _) {
                    final loadingMore = ref.watch(
                      homeProvider.select((s) => s.isLoadingMore),
                    );
                    if (!loadingMore) return const SizedBox.shrink();
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: ShiromedaColors.deepGreen,
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildHorizontalSection(
    BuildContext context, {
    required String title,
    required List<ProductModel> products,
    required Set<String> wishlistIds,
  }) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 256,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final product = products[index];
              return SizedBox(
                width: 170,
                child: ProductCard(
                  product: product,
                  isWishlisted:
                      wishlistIds.contains(product.id) || product.isWishlisted,
                  onTap: () => context.push('/product/${product.id}'),
                  onWishlistTap: () => _handleWishlist(product),
                ),
              );
            },
          ),
        ),
      ),
    ];
  }

  Future<void> _pickCity(BuildContext context, String current) async {
    const cities = [
      'Addis Ababa',
      'Adama',
      'Bahir Dar',
      'Gondar',
      'Hawassa',
      'Mekelle',
      'Dire Dawa',
      'Jimma',
    ];
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Select Location',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
            ...cities.map(
              (c) => ListTile(
                leading: const Icon(
                  Icons.location_on_outlined,
                  color: ShiromedaColors.deepGreen,
                ),
                title: Text(c),
                trailing: c == current
                    ? const Icon(
                        Icons.check_circle,
                        color: ShiromedaColors.deepGreen,
                      )
                    : null,
                onTap: () => Navigator.pop(ctx, c),
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen != null) {
      await ref.read(selectedCityProvider.notifier).setCity(chosen);
      await ref.read(homeProvider.notifier).loadInitial();
    }
  }
}

class _BannerCarousel extends StatelessWidget {
  const _BannerCarousel({
    required this.banners,
    required this.controller,
    required this.currentIndex,
    required this.onPageChanged,
    required this.onBannerTap,
  });

  final List<PromoBanner> banners;
  final PageController controller;
  final int currentIndex;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<PromoBanner> onBannerTap;

  @override
  Widget build(BuildContext context) {
    if (banners.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          decoration: BoxDecoration(
            color: ShiromedaColors.deepGreen,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: ShiromedaColors.deepGreen.withValues(alpha: 0.16),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              const Positioned.fill(
                child: TibebPattern(
                  color: ShiromedaColors.ethiopianGold,
                  opacity: 0.24,
                  cellSize: 28,
                  vertical: false,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: ShiromedaColors.ethiopianGold,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Text(
                              'ETHIOPIAN HERITAGE',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Authentic Habesha Kemis & Crafts',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Shop or rent handwoven attire directly from artisans.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: ShiromedaColors.ethiopianGold,
                          width: 1.5,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/images/products/gondar_kemis.jpg',
                        width: 84,
                        height: 98,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 156,
          child: PageView.builder(
            controller: controller,
            itemCount: banners.length,
            onPageChanged: onPageChanged,
            itemBuilder: (context, index) {
              final banner = banners[index];
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onBannerTap(banner),
                  child: Container(
                    decoration: BoxDecoration(
                      color: ShiromedaColors.deepGreen,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (banner.imageUrl != null &&
                            banner.imageUrl!.isNotEmpty)
                          ShiromedaImage(
                            source: banner.imageUrl!,
                            fit: BoxFit.cover,
                            color: Colors.black.withValues(alpha: 0.35),
                            colorBlendMode: BlendMode.darken,
                          )
                        else
                          const Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            width: 72,
                            child: TibebPattern(opacity: 0.25),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                banner.title,
                                style: const TextStyle(
                                  color: ShiromedaColors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (banner.subtitle != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  banner.subtitle!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: ShiromedaColors.white
                                        .withValues(alpha: 0.9),
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (banners.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              banners.length,
              (i) => Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: currentIndex == i ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: currentIndex == i
                      ? context.palette.primaryGreen
                      : context.palette.border,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

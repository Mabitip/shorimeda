import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/shiromeda_palette.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/core_providers.dart';
import '../../providers/discover_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../settings/widgets/guest_login_prompt.dart';
import '../../widgets/product_card.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/state_views.dart';
import '../../widgets/tibeb_pattern.dart';

/// Public vendor / artisan storefront screen styled after the Shiromeda
/// Ethiopian Tibeb profile header with trust badges, KPI counters,
/// dual Green/Gold action buttons, and filterable product grid tabs.
class VendorStorefrontScreen extends ConsumerStatefulWidget {
  const VendorStorefrontScreen({
    super.key,
    required this.sellerId,
    this.initialSeller,
  });

  final String sellerId;
  final ProductSeller? initialSeller;

  @override
  ConsumerState<VendorStorefrontScreen> createState() =>
      _VendorStorefrontScreenState();
}

class _VendorStorefrontScreenState extends ConsumerState<VendorStorefrontScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<ProductModel> _products = const [];
  bool _loading = true;
  String? _error;
  bool _isFollowing = false;
  bool _isSavedStore = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    final knownCreator = ref
        .read(discoverProvider)
        .creators
        .where((c) => c.id == widget.sellerId)
        .firstOrNull;
    if (knownCreator != null) {
      _isFollowing = knownCreator.isFollowing;
    }
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(productRepositoryProvider)
          .fetchSellerProducts(widget.sellerId);
      if (!mounted) return;
      setState(() {
        _products = res.items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  ProductSeller get _seller {
    if (widget.initialSeller != null) return widget.initialSeller!;
    final fromProduct =
        _products.where((p) => p.seller != null).firstOrNull?.seller;
    if (fromProduct != null) return fromProduct;
    return ProductSeller(
      id: widget.sellerId,
      fullName: 'Shiromeda Artisan',
      isVerified: true,
    );
  }

  Future<void> _messageVendor(ProductSeller seller) async {
    final auth = ref.read(authProvider);
    if (_products.isNotEmpty && auth.user?.id != seller.id) {
      if (!auth.isAuthenticated) {
        await GuestLoginPrompt.show(
          context,
          featureName: 'Message Vendor',
        );
        return;
      }
      final targetProduct = _products.first;
      try {
        final conv = await ref
            .read(inboxProvider.notifier)
            .openProductChat(targetProduct.id);
        if (!mounted) return;
        if (conv != null) {
          final hasHistory = conv.lastMessageText != null &&
              conv.lastMessageText!.trim().isNotEmpty;
          final draft = targetProduct.listingType == ListingType.rent
              ? 'Hello, I am interested in renting this product. Is it currently available?'
              : 'Hello, I am interested in buying this product. Is it still available?';
          await context.push(
            '/messages/${conv.id}',
            extra: hasHistory ? null : draft,
          );
          return;
        }
      } catch (_) {
        if (!mounted) return;
      }
    }

    if (!mounted) return;
    final phone = seller.phone;
    if (phone == null || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Direct contact details are not listed for this seller.'),
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Contact ${seller.fullName}',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                phone,
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      color: ShiromedaColors.deepGreen,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final uri = Uri(scheme: 'tel', path: phone);
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri);
                        }
                      },
                      icon: const Icon(Icons.call_rounded, size: 18),
                      label: const Text('Call Seller'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: phone));
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Phone number copied')),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copy Number'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _shareStorefront(ProductSeller seller) {
    SharePlus.instance.share(
      ShareParams(
        text:
            'Explore ${seller.fullName} on Shiromeda Ethiopian Cultural Marketplace: https://shiromeda.et/sellers/${seller.id}',
        subject: '${seller.fullName} — Shiromeda Storefront',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final seller = _seller;
    final wishlist = ref.watch(wishlistProvider);

    final activeListings = _products
        .where((p) => p.status == ProductStatus.active)
        .toList(growable: false);
    final rentListings = activeListings
        .where((p) => p.listingType == ListingType.rent)
        .toList(growable: false);
    final saleListings = activeListings
        .where((p) => p.listingType == ListingType.buy)
        .toList(growable: false);

    final totalReviews = activeListings.fold<int>(
      0,
      (sum, item) => sum + item.reviewCount,
    );
    final avgRating = seller.rating > 0
        ? seller.rating
        : (activeListings.isNotEmpty
            ? activeListings
                    .map((e) => e.rating)
                    .reduce((a, b) => a + b) /
                activeListings.length
            : 4.9);

    return Scaffold(
      backgroundColor: palette.secondaryBackground,
      appBar: AppBar(
        backgroundColor:
            palette.isDark ? palette.elevatedSurface : ShiromedaColors.deepGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: const Text(
          'Vendor Storefront',
          style: TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Share Storefront',
            icon: const Icon(Icons.share_outlined, color: Colors.white),
            onPressed: () => _shareStorefront(seller),
          ),
          IconButton(
            tooltip: 'Bookmark Storefront',
            icon: Icon(
              _isSavedStore ? Icons.favorite : Icons.favorite_border,
              color: Colors.white,
            ),
            onPressed: () => setState(() => _isSavedStore = !_isSavedStore),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: ShiromedaColors.deepGreen,
        onRefresh: _load,
        child: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverToBoxAdapter(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Ethiopian Tibeb diamond banner
                  Container(
                    height: 92,
                    width: double.infinity,
                    color: palette.isDark
                        ? palette.elevatedSurface
                        : ShiromedaColors.deepGreen,
                    child: const Stack(
                      fit: StackFit.expand,
                      children: [
                        TibebPattern(
                          color: ShiromedaColors.ethiopianGold,
                          opacity: 0.42,
                          cellSize: 28,
                          vertical: false,
                        ),
                        TibebPattern(
                          color: Colors.white,
                          opacity: 0.14,
                          cellSize: 56,
                          vertical: false,
                        ),
                      ],
                    ),
                  ),

                  // Overlapping white vendor storefront card
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 42, 16, 12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: palette.cardBackground,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: palette.border),
                        boxShadow: palette.isDark
                            ? null
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: palette.cardBackground,
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.08),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: CircleAvatar(
                                  radius: 32,
                                  backgroundColor: palette.greenSoft,
                                  backgroundImage: seller.avatarUrl != null &&
                                          seller.avatarUrl!.isNotEmpty
                                      ? CachedNetworkImageProvider(
                                          seller.avatarUrl!,
                                        )
                                      : null,
                                  child: seller.avatarUrl == null ||
                                          seller.avatarUrl!.isEmpty
                                      ? Text(
                                          seller.fullName.isNotEmpty
                                              ? seller.fullName[0].toUpperCase()
                                              : 'S',
                                          style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w700,
                                            color: ShiromedaColors.deepGreen,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            seller.fullName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        if (seller.isVerified) ...[
                                          const SizedBox(width: 6),
                                          const Icon(
                                            Icons.verified_rounded,
                                            size: 18,
                                            color:
                                                ShiromedaColors.ethiopianGold,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 2,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.star_rounded,
                                              size: 15,
                                              color:
                                                  ShiromedaColors.ethiopianGold,
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              '${avgRating.toStringAsFixed(1)} ($totalReviews Reviews)',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: palette.primaryText,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ],
                                        ),
                                        if (seller.location != null &&
                                            seller.location!.isNotEmpty)
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.location_on_outlined,
                                                size: 14,
                                                color: palette.secondaryText,
                                              ),
                                              const SizedBox(width: 2),
                                              Text(
                                                seller.location!,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Authentic Ethiopian cultural fashion, handwoven Habesha Kemis, and heritage accessories curated in ${seller.location ?? "Ethiopia"}.',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: palette.secondaryText,
                                      height: 1.45,
                                    ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _TrustBadgePill(
                                icon: Icons.workspace_premium_outlined,
                                label: rentListings.isNotEmpty
                                    ? 'Top Rated Renter'
                                    : 'Top Rated Seller',
                                bgColor: palette.warningSoft,
                                fgColor: palette.warning,
                              ),
                              _TrustBadgePill(
                                icon: Icons.bolt_outlined,
                                label: 'Fast Responder',
                                bgColor: palette.greenSoft,
                                fgColor: palette.primaryGreen,
                              ),
                              if (seller.isVerified)
                                _TrustBadgePill(
                                  icon: Icons.verified_user_outlined,
                                  label: 'Verified Artisan',
                                  bgColor:
                                      ShiromedaColors.info.withValues(alpha: 0.1),
                                  fgColor: ShiromedaColors.info,
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Divider(color: palette.divider, height: 1),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              _MetricColumn(
                                value: '${totalReviews > 0 ? totalReviews : activeListings.length}',
                                label: rentListings.isNotEmpty
                                    ? 'Completed Orders'
                                    : 'Customer Reviews',
                              ),
                              _VerticalSplit(color: palette.divider),
                              _MetricColumn(
                                value: '${activeListings.length}',
                                label: 'Active Listings',
                              ),
                              _VerticalSplit(color: palette.divider),
                              _MetricColumn(
                                value: avgRating.toStringAsFixed(1),
                                label: 'Store Rating',
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: ShiromedaColors.deepGreen,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(0, 44),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: () => _messageVendor(seller),
                                  icon: const Icon(
                                    Icons.mail_outline_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('Message Vendor'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        ShiromedaColors.ethiopianGold,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(0, 44),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: () async {
                                    if (!ref.read(authProvider).isAuthenticated) {
                                      await GuestLoginPrompt.show(
                                        context,
                                        featureName: 'Follow Creator',
                                      );
                                      return;
                                    }
                                    final messenger = ScaffoldMessenger.of(context);
                                    final previous = _isFollowing;
                                    setState(() => _isFollowing = !previous);
                                    try {
                                      final serverFollowing = await ref
                                          .read(discoverProvider.notifier)
                                          .toggleFollowCreator(seller.id);
                                      if (!mounted) return;
                                      final effective =
                                          serverFollowing ?? !previous;
                                      setState(() => _isFollowing = effective);
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            effective
                                                ? 'Following ${seller.fullName}'
                                                : 'Unfollowed ${seller.fullName}',
                                          ),
                                        ),
                                      );
                                    } catch (_) {
                                      if (!mounted) return;
                                      setState(() => _isFollowing = previous);
                                      messenger.showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Unable to update follow status right now.',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  icon: Icon(
                                    _isFollowing
                                        ? Icons.how_to_reg_rounded
                                        : Icons.person_add_alt_1_rounded,
                                    size: 17,
                                  ),
                                  label: Text(
                                    _isFollowing ? 'Following' : 'Follow',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SliverPersistentHeader(
              pinned: true,
              delegate: _StorefrontTabBarDelegate(
                backgroundColor: palette.cardBackground,
                borderColor: palette.divider,
                tabBar: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelColor: ShiromedaColors.deepGreen,
                  unselectedLabelColor: palette.secondaryText,
                  indicatorColor: ShiromedaColors.deepGreen,
                  indicatorWeight: 2.5,
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                  tabs: [
                    Tab(text: 'All Listings (${activeListings.length})'),
                    Tab(text: 'For Rent (${rentListings.length})'),
                    Tab(text: 'For Sale (${saleListings.length})'),
                    Tab(text: 'Reviews ($totalReviews)'),
                  ],
                ),
              ),
            ),
          ],
          body: _loading
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: ProductGridSkeleton(),
                )
              : _error != null
                  ? ErrorStateView(message: _error!, onRetry: _load)
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _ProductGridTab(
                          products: activeListings,
                          wishlistIds: wishlist.savedIds,
                          onWishlistTap: (p) =>
                              ref.read(wishlistProvider.notifier).toggle(p),
                        ),
                        _ProductGridTab(
                          products: rentListings,
                          wishlistIds: wishlist.savedIds,
                          onWishlistTap: (p) =>
                              ref.read(wishlistProvider.notifier).toggle(p),
                        ),
                        _ProductGridTab(
                          products: saleListings,
                          wishlistIds: wishlist.savedIds,
                          onWishlistTap: (p) =>
                              ref.read(wishlistProvider.notifier).toggle(p),
                        ),
                        _ReviewsTab(
                          seller: seller,
                          avgRating: avgRating,
                          totalReviews: totalReviews,
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}

class _ProductGridTab extends StatelessWidget {
  const _ProductGridTab({
    required this.products,
    required this.wishlistIds,
    required this.onWishlistTap,
  });

  final List<ProductModel> products;
  final Set<String> wishlistIds;
  final ValueChanged<ProductModel> onWishlistTap;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return const EmptyStateView(
        icon: Icons.storefront_outlined,
        title: 'No listings in this section',
        subtitle: 'Check back soon for new cultural pieces from this artisan.',
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.65,
      ),
      itemCount: products.length,
      itemBuilder: (context, index) {
        final product = products[index];
        return ProductCard(
          product: product,
          isWishlisted:
              wishlistIds.contains(product.id) || product.isWishlisted,
          onTap: () => context.push('/product/${product.id}', extra: product),
          onWishlistTap: () => onWishlistTap(product),
        );
      },
    );
  }
}

class _ReviewsTab extends StatelessWidget {
  const _ReviewsTab({
    required this.seller,
    required this.avgRating,
    required this.totalReviews,
  });

  final ProductSeller seller;
  final double avgRating;
  final int totalReviews;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      avgRating.toStringAsFixed(1),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: ShiromedaColors.deepGreen,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    Text(
                      'Based on $totalReviews product reviews',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const Spacer(),
                Icon(
                  Icons.star_rounded,
                  size: 36,
                  color: palette.goldAccent,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TrustBadgePill extends StatelessWidget {
  const _TrustBadgePill({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.fgColor,
  });

  final IconData icon;
  final String label;
  final Color bgColor;
  final Color fgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fgColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _VerticalSplit extends StatelessWidget {
  const _VerticalSplit({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 32, color: color);
  }
}

class _StorefrontTabBarDelegate extends SliverPersistentHeaderDelegate {
  _StorefrontTabBarDelegate({
    required this.tabBar,
    required this.backgroundColor,
    required this.borderColor,
  });

  final TabBar tabBar;
  final Color backgroundColor;
  final Color borderColor;

  @override
  double get minExtent => tabBar.preferredSize.height + 1;

  @override
  double get maxExtent => tabBar.preferredSize.height + 1;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _StorefrontTabBarDelegate oldDelegate) {
    return oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.borderColor != borderColor;
  }
}

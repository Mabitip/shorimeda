import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../config/api_config.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/order_model.dart';
import '../../../models/product_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../providers/core_providers.dart';
import '../../../providers/locale_provider.dart';
import '../../../providers/orders_provider.dart';
import '../../settings/widgets/guest_login_prompt.dart';
import '../../../providers/profile_provider.dart';
import '../../../providers/wallet_provider.dart';
import '../../../providers/wishlist_provider.dart';
import '../../../repositories/product_repository.dart';
import '../../../widgets/product_card.dart';
import '../../../widgets/shiromeda_bottom_nav.dart';
import '../../../widgets/shiromeda_image.dart';
import '../../../widgets/skeleton_loader.dart';
import '../../../widgets/state_views.dart';
import '../../../widgets/tibeb_pattern.dart';
import '../widgets/delete_confirmation_dialog.dart';
import '../widgets/product_status_badge.dart';
import '../widgets/sold_out_confirmation_dialog.dart';

class ProductDetailsScreen extends ConsumerStatefulWidget {
  const ProductDetailsScreen({
    super.key,
    required this.productId,
    this.initialProduct,
  });

  final String productId;
  final ProductModel? initialProduct;

  @override
  ConsumerState<ProductDetailsScreen> createState() =>
      _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends ConsumerState<ProductDetailsScreen> {
  final PageController _galleryController = PageController();
  final PageController _featuredController =
      PageController(viewportFraction: 0.62);
  Timer? _autoSlideTimer;
  int _currentImage = 0;
  int _featuredIndex = 0;
  bool _userTouchingCarousel = false;
  ProductModel? _product;
  List<ProductModel> _moreFromSeller = const [];
  List<ProductModel> _featuredOthers = const [];
  bool _isLoading = true;
  bool _openingChat = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _product = widget.initialProduct;
    if (_product != null) {
      _isLoading = false;
    }
    _load();
  }

  Future<void> _load() async {
    if (_product == null) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final repo = ref.read(productRepositoryProvider);
      final product = await repo.fetchProductDetail(widget.productId);
      repo.recordRecentlyViewed(
        product,
        isAuthenticated: ref.read(authProvider).isAuthenticated,
      );
      List<ProductModel> sellerItems = const [];
      if (product.seller != null && product.seller!.id.isNotEmpty) {
        try {
          final res = await repo.fetchSellerProducts(product.seller!.id);
          sellerItems = res.items.where((p) => p.id != product.id).toList();
        } catch (_) {}
      }

      List<ProductModel> otherFeatured = const [];
      try {
        final featRes = await repo.fetchProducts(
          ProductQuery(page: 1, listingType: product.listingType),
        );
        final allCandidates =
            featRes.items.where((p) => p.id != product.id).toList();
        final currentSellerId = product.seller?.id ?? product.ownerId;
        final fromOtherSellers = allCandidates
            .where((p) => (p.seller?.id ?? p.ownerId) != currentSellerId)
            .toList();
        otherFeatured = fromOtherSellers.isNotEmpty
            ? fromOtherSellers.take(8).toList()
            : allCandidates.take(8).toList();

        if (otherFeatured.isEmpty) {
          final fallbackRes = await repo.fetchProducts(const ProductQuery(page: 1));
          otherFeatured = fallbackRes.items
              .where((p) => p.id != product.id)
              .take(8)
              .toList();
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _product = product;
        _moreFromSeller = sellerItems;
        _featuredOthers = otherFeatured;
        _featuredIndex = 0;
        _isLoading = false;
      });
      _startAutoSlide();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (_product == null) _error = e.message;
        _isLoading = false;
      });
    }
  }

  void _startAutoSlide() {
    _autoSlideTimer?.cancel();
    if (_featuredOthers.length <= 1) return;
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted ||
          _userTouchingCarousel ||
          !_featuredController.hasClients ||
          _featuredOthers.length <= 1) {
        return;
      }
      final next = (_featuredIndex + 1) % _featuredOthers.length;
      _featuredController.animateToPage(
        next,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _galleryController.dispose();
    _featuredController.dispose();
    super.dispose();
  }

  void _shareProduct(ProductModel product) {
    final isRent = product.listingType == ListingType.rent;
    final price = Formatters.etb(
      product.price,
      isRent: isRent,
      rentPeriod: product.rentPeriod,
    );
    final url = '${ApiConfig.baseUrl}/products/${product.id}';
    SharePlus.instance.share(
      ShareParams(
        text: '${product.title} — $price\n'
            'Location: ${product.publicLocationText}\n'
            'View on Shiromeda: $url',
      ),
    );
  }

  Future<void> _openLocationOnMap(ProductModel product) async {
    final loc = product.locationDetails;
    Uri uri;
    // Privacy: never open exact coordinates unless seller explicitly permitted it.
    if (loc != null && loc.exposeExactCoordinates && loc.hasCoordinates) {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${loc.latitude},${loc.longitude}',
      );
    } else {
      final encoded = Uri.encodeComponent(product.publicLocationText);
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$encoded',
      );
    }
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open maps application.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _product == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(height: 300, width: double.infinity, borderRadius: 18),
              SizedBox(height: 18),
              SkeletonBox(height: 22, width: 220),
              SizedBox(height: 10),
              SkeletonBox(height: 18, width: 140),
              SizedBox(height: 20),
              SkeletonBox(height: 80, width: double.infinity),
            ],
          ),
        ),
      );
    }

    if (_error != null && _product == null) {
      return Scaffold(
        appBar: AppBar(),
        body: ErrorStateView(
          message: _error ?? 'Product not found',
          onRetry: _load,
        ),
      );
    }

    final product = _product!;
    final currentUserId = ref.watch(authProvider).user?.id;
    final isOwner = currentUserId != null &&
        currentUserId.isNotEmpty &&
        (product.ownerId == currentUserId ||
            product.seller?.id == currentUserId);
    final wishlist = ref.watch(wishlistProvider);
    final isSaved =
        wishlist.savedIds.contains(product.id) || product.isWishlisted;
    final images = product.images.isNotEmpty
        ? product.images
        : [?product.primaryImage];
    final isRent = product.listingType == ListingType.rent;
    final canAct = product.canPurchaseOrContact;

    final lang = ref.watch(localeProvider);
    final strings = AppStrings(lang);
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          product.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(3.5),
          child: TibebWovenStrip(height: 3.5),
        ),
        actions: [
          IconButton(
            icon: Icon(
              isSaved ? Icons.favorite : Icons.favorite_border,
              color: isSaved ? ShiromedaColors.error : null,
            ),
            onPressed: () {
              if (!isAuthenticated && !ApiConfig.allowSampleCatalog) {
                context.push('/login');
                return;
              }
              ref.read(wishlistProvider.notifier).toggle(product);
            },
          ),
          IconButton(
            tooltip: 'Share Product',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => _shareProduct(product),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'report') {
                _showReportDialog(product);
              } else if (v == 'edit' && isOwner) {
                final updated = await context.push<ProductModel>(
                  '/my-products/${product.id}/edit',
                  extra: product,
                );
                if (updated != null && mounted) {
                  setState(() => _product = updated);
                }
              } else if (v == 'delete' && isOwner) {
                final ok = await DeleteConfirmationDialog.show(
                  context,
                  productTitle: product.title,
                );
                if (ok && mounted) {
                  final deleted = await ref
                      .read(myProductsProvider.notifier)
                      .deleteProduct(product.id);
                  if (deleted && context.mounted) context.pop();
                }
              }
            },
            itemBuilder: (_) => [
              if (isOwner) ...[
                const PopupMenuItem(value: 'edit', child: Text('Edit')),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ] else
                const PopupMenuItem(
                  value: 'report',
                  child: Text('Report product'),
                ),
            ],
          ),
        ],
      ),
      body: ListView(
        children: [
          SizedBox(
            height: 320,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (images.isEmpty)
                  Container(
                    color: context.palette.inputBackground,
                    child: Icon(
                      Icons.checkroom_outlined,
                      size: 64,
                      color: context.palette.mutedText,
                    ),
                  )
                else
                  PageView.builder(
                    controller: _galleryController,
                    itemCount: images.length,
                    onPageChanged: (i) => setState(() => _currentImage = i),
                    itemBuilder: (context, index) {
                      return GestureDetector(
                        onTap: () => _openZoomGallery(images, index),
                        child: InteractiveViewer(
                          minScale: 1,
                          maxScale: 3.5,
                          child: ShiromedaImage(
                            source: images[index],
                            fit: BoxFit.cover,
                            memCacheWidth: 1080,
                          ),
                        ),
                      );
                    },
                  ),
                if (product.isSoldOut)
                  Container(
                    color: Colors.black45,
                    alignment: Alignment.center,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: ShiromedaColors.ethiopianGold,
                        ),
                      ),
                      child: const Text(
                        'SOLD OUT',
                        style: TextStyle(
                          color: ShiromedaColors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ),
                if (images.length > 1)
                  Positioned(
                    bottom: 14,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        images.length,
                        (i) => Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: _currentImage == i ? 18 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: _currentImage == i
                                ? ShiromedaColors.ethiopianGold
                                : ShiromedaColors.white.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isOwner) ...[
                  Card(
                    color: context.palette.greenSoft,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.storefront_rounded,
                                color: context.palette.primaryGreen,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Your Listing Controls',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: context.palette.primaryGreen,
                                ),
                              ),
                              const Spacer(),
                              ProductStatusBadge(
                                status: product.status,
                                compact: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final updated =
                                      await context.push<ProductModel>(
                                    '/my-products/${product.id}/edit',
                                    extra: product,
                                  );
                                  if (updated != null && mounted) {
                                    setState(() => _product = updated);
                                  }
                                },
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: const Text('Edit'),
                              ),
                              if (product.status == ProductStatus.active)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        ShiromedaColors.ethiopianGold,
                                    foregroundColor:
                                        ShiromedaColors.deepGreenDark,
                                  ),
                                  onPressed: () async {
                                    final ok =
                                        await SoldOutConfirmationDialog.show(
                                      context,
                                      productTitle: product.title,
                                    );
                                    if (ok && mounted) {
                                      final updated = await ref
                                          .read(myProductsProvider.notifier)
                                          .markAsSoldOut(product.id);
                                      if (updated != null && mounted) {
                                        setState(() => _product = updated);
                                      }
                                    }
                                  },
                                  icon: const Icon(Icons.sell_outlined, size: 16),
                                  label: const Text('Mark as Sold Out'),
                                ),
                              if (product.status == ProductStatus.sold)
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    final ok =
                                        await RestoreProductConfirmationDialog
                                            .show(
                                      context,
                                      productTitle: product.title,
                                    );
                                    if (ok && mounted) {
                                      final updated = await ref
                                          .read(myProductsProvider.notifier)
                                          .markAsAvailable(product.id);
                                      if (updated != null && mounted) {
                                        setState(() => _product = updated);
                                      }
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.restore_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Mark as Available'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isRent
                            ? ShiromedaColors.deepGreen
                            : ShiromedaColors.ethiopianGold,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        product.listingType.label,
                        style: const TextStyle(
                          color: ShiromedaColors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ProductStatusBadge(status: product.status, compact: true),
                    const Spacer(),
                    if (product.rating > 0) ...[
                      const Icon(
                        Icons.star_rounded,
                        size: 18,
                        color: ShiromedaColors.ethiopianGold,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${product.rating.toStringAsFixed(1)} (${product.reviewCount})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  product.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  Formatters.etb(
                    product.price,
                    isRent: isRent,
                    rentPeriod: product.rentPeriod,
                  ),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: context.palette.primaryGreen,
                  ),
                ),
                if (product.status == ProductStatus.rejected &&
                    product.rejectionReason != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.palette.errorSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Rejection reason: ${product.rejectionReason!}',
                      style: TextStyle(
                        color: context.palette.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                // Rental Details vs Sale Details
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isRent ? 'Rental Details' : 'Sale Details',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: isRent
                                    ? context.palette.primaryGreen
                                    : context.palette.warning,
                              ),
                        ),
                        const SizedBox(height: 8),
                        _SpecRow(label: 'Category', value: product.category),
                        _SpecRow(
                          label: 'Availability',
                          value: product.availabilityStatus == 'available'
                              ? 'Available'
                              : 'Unavailable',
                        ),
                        if (isRent) ...[
                          _SpecRow(
                            label: 'Rental Period',
                            value: 'Per ${product.rentPeriod ?? 'day'}',
                          ),
                          if (product.securityDeposit != null &&
                              product.securityDeposit! > 0)
                            _SpecRow(
                              label: 'Security Deposit',
                              value: Formatters.etb(product.securityDeposit!),
                            ),
                          if (product.minimumRentalDuration != null &&
                              product.minimumRentalDuration!.isNotEmpty)
                            _SpecRow(
                              label: 'Min Duration',
                              value: product.minimumRentalDuration!,
                            ),
                          if (product.maximumRentalDuration != null &&
                              product.maximumRentalDuration!.isNotEmpty)
                            _SpecRow(
                              label: 'Max Duration',
                              value: product.maximumRentalDuration!,
                            ),
                          if (product.rentalTerms != null &&
                              product.rentalTerms!.isNotEmpty)
                            _SpecRow(
                              label: 'Rental Terms',
                              value: product.rentalTerms!,
                            ),
                        ] else ...[
                          _SpecRow(label: 'Condition', value: product.condition),
                          _SpecRow(
                            label: 'Stock Quantity',
                            value: product.isOutOfStock
                                ? 'Out of stock (0)'
                                : '${product.quantity} available',
                          ),
                        ],
                        if (product.deliveryOptions != null &&
                            product.deliveryOptions!.isNotEmpty)
                          _SpecRow(
                            label: 'Pickup / Delivery',
                            value: product.deliveryOptions!,
                          ),
                        if (product.brand != null && product.brand!.isNotEmpty)
                          _SpecRow(label: 'Brand', value: product.brand!),
                        if (product.material != null &&
                            product.material!.isNotEmpty)
                          _SpecRow(
                            label: 'Material',
                            value: product.material!,
                          ),
                        if (product.targetAudience != null &&
                            product.targetAudience!.isNotEmpty)
                          _SpecRow(
                            label: 'Audience',
                            value: product.targetAudience!,
                          ),
                        if (product.sizes.isNotEmpty)
                          _SpecRow(
                            label: 'Sizes',
                            value: product.sizes.join(', '),
                          ),
                        if (product.colors.isNotEmpty)
                          _SpecRow(
                            label: 'Colors',
                            value: product.colors.join(', '),
                            isLast: true,
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 18),
                Text(
                  'Product Location',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    onTap: () => _openLocationOnMap(product),
                    leading: CircleAvatar(
                      backgroundColor: context.palette.greenSoft,
                      child: Icon(
                        Icons.location_on_outlined,
                        color: context.palette.primaryGreen,
                      ),
                    ),
                    title: Text(
                      product.publicLocationText,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      product.locationDetails?.details != null
                          ? '${product.locationDetails!.details} • Tap to view on map'
                          : 'Tap to view area on map',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    trailing: Icon(
                      Icons.map_outlined,
                      color: context.palette.primaryGreen,
                    ),
                  ),
                ),

                const SizedBox(height: 18),
                Text(
                  'Description',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  product.description,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        height: 1.55,
                      ),
                ),

                if (product.seller != null) ...[
                  const SizedBox(height: 22),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.push(
                        '/seller/${product.seller!.id}',
                        extra: product.seller,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: context.palette.greenSoft,
                            backgroundImage:
                                product.seller!.avatarUrl != null &&
                                        product.seller!.avatarUrl!.isNotEmpty
                                    ? shiromedaImageProvider(
                                        product.seller!.avatarUrl!,
                                      )
                                    : null,
                            child: product.seller!.avatarUrl == null ||
                                    product.seller!.avatarUrl!.isEmpty
                                ? Text(
                                    product.seller!.fullName.isNotEmpty
                                        ? product.seller!.fullName[0]
                                            .toUpperCase()
                                        : 'S',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: ShiromedaColors.deepGreen,
                                    ),
                                  )
                                : null,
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
                                        product.seller!.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    if (product.seller!.isVerified) ...[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.verified_rounded,
                                        size: 16,
                                        color: ShiromedaColors.ethiopianGold,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  product.seller!.location ??
                                      product.publicLocationText,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (canAct &&
                              product.seller!.phone != null &&
                              product.seller!.phone!.isNotEmpty)
                            IconButton(
                              onPressed: () =>
                                  _callSeller(product.seller!.phone!),
                              icon: const Icon(
                                Icons.call_rounded,
                                color: ShiromedaColors.deepGreen,
                              ),
                              tooltip: 'Call Seller',
                            ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: ShiromedaColors.mutedText,
                          ),
                        ],
                      ),
                    ),
                    ),
                  ),
                ],

                if (_featuredOthers.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Featured from Other Artisans',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 3),
                            Container(
                              width: 56,
                              height: 3,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    ShiromedaColors.deepGreen,
                                    ShiromedaColors.ethiopianGold,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/discover'),
                        child: const Text('Explore All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Listener(
                    onPointerDown: (_) => _userTouchingCarousel = true,
                    onPointerUp: (_) => _userTouchingCarousel = false,
                    onPointerCancel: (_) => _userTouchingCarousel = false,
                    child: SizedBox(
                      height: 274,
                      child: PageView.builder(
                        controller: _featuredController,
                        padEnds: false,
                        itemCount: _featuredOthers.length,
                        onPageChanged: (i) {
                          if (mounted) setState(() => _featuredIndex = i);
                        },
                        itemBuilder: (_, i) {
                          final item = _featuredOthers[i];
                          return Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: SizedBox(
                                width: 178,
                                height: 274,
                                child: ProductCard(
                                  product: item,
                                  onTap: () => context.push(
                                    '/product/${item.id}',
                                    extra: item,
                                  ),
                                  onWishlistTap: () => ref
                                      .read(wishlistProvider.notifier)
                                      .toggle(item),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  if (_featuredOthers.length > 1) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _featuredOthers.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: _featuredIndex == i ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: _featuredIndex == i
                                ? context.palette.goldAccent
                                : context.palette.border,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
                if (_moreFromSeller.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'More from this Seller',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 266,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _moreFromSeller.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (_, i) {
                        final item = _moreFromSeller[i];
                        return SizedBox(
                          width: 174,
                          child: ProductCard(
                            product: item,
                            onTap: () => context.push(
                              '/product/${item.id}',
                              extra: item,
                            ),
                            onWishlistTap: () => ref
                                .read(wishlistProvider.notifier)
                                .toggle(item),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color,
              border: Border(
                top: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: !canAct
                ? SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.block_rounded),
                      label: Text(
                        product.isSoldOut
                            ? 'This Product Is Sold Out'
                            : 'Currently Unavailable',
                      ),
                    ),
                  )
                : Builder(
                    builder: (context) {
                      final actionStyle = ElevatedButton.styleFrom(
                        backgroundColor: ShiromedaColors.deepGreen,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                      return Row(
                        children: [
                          if (product.seller?.phone != null &&
                              product.seller!.phone!.isNotEmpty) ...[
                            Expanded(
                              flex: 2,
                              child: ElevatedButton.icon(
                                style: actionStyle,
                                onPressed: () =>
                                    _callSeller(product.seller!.phone!),
                                icon: const Icon(Icons.call_outlined, size: 17),
                                label: const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Call',
                                    maxLines: 1,
                                    softWrap: false,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              style: actionStyle,
                              onPressed: _openingChat
                                  ? null
                                  : () => _messageVendor(product),
                              icon: _openingChat
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 17,
                                    ),
                              label: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Chat',
                                  maxLines: 1,
                                  softWrap: false,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 4,
                            child: ElevatedButton.icon(
                              style: actionStyle.copyWith(
                                padding: const WidgetStatePropertyAll(
                                  EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                              onPressed: () => _openOrderSheet(product),
                              icon: Icon(
                                isRent
                                    ? Icons.event_available_outlined
                                    : Icons.shopping_bag_outlined,
                                size: 18,
                              ),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  isRent ? 'Request Rental' : 'Order Now',
                                  maxLines: 1,
                                  softWrap: false,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
          ShiromedaBottomNav(
            currentIndex: 0,
            strings: strings,
            onTabSelected: (index) {
              switch (index) {
                case 0:
                  context.go('/home');
                case 1:
                  context.go('/discover');
                case 2:
                  context.go('/saved');
                case 3:
                  context.go('/account');
              }
            },
            onSellPressed: () {
              if (!isAuthenticated) {
                context.push('/login');
              } else {
                context.push('/sell');
              }
            },
          ),
        ],
      ),
    );
  }

  void _openZoomGallery(List<String> images, int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: PageView.builder(
            controller: PageController(initialPage: initialIndex),
            itemCount: images.length,
            itemBuilder: (_, i) => InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(
                child: CachedNetworkImage(imageUrl: images[i]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _callSeller(String phone) async {
    final auth = ref.read(authProvider);
    if (!auth.isAuthenticated) {
      await GuestLoginPrompt.show(
        context,
        featureName: 'Call Seller',
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _messageVendor(ProductModel product) async {
    final auth = ref.read(authProvider);
    if (!auth.isAuthenticated) {
      await GuestLoginPrompt.show(
        context,
        featureName: 'Message Vendor',
      );
      return;
    }

    final sellerId = product.ownerId ?? product.seller?.id;
    if (sellerId != null && sellerId == auth.user?.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This is your own product listing.'),
        ),
      );
      return;
    }

    setState(() => _openingChat = true);
    try {
      final conversation = await ref
          .read(inboxProvider.notifier)
          .openProductChat(product.id);
      if (!mounted || conversation == null) return;
      final hasHistory = conversation.lastMessageText != null &&
          conversation.lastMessageText!.trim().isNotEmpty;
      final defaultOpeningMessage = product.listingType == ListingType.rent
          ? 'Hello, I am interested in renting this product. Is it currently available?'
          : 'Hello, I am interested in buying this product. Is it still available?';
      await context.push(
        '/messages/${conversation.id}',
        extra: hasHistory ? null : defaultOpeningMessage,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open chat: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _openingChat = false);
      }
    }
  }

  Future<void> _openOrderSheet(ProductModel product) async {
    final auth = ref.read(authProvider);
    if (!auth.isAuthenticated) {
      await GuestLoginPrompt.show(
        context,
        featureName: product.listingType == ListingType.rent
            ? 'Request Rental'
            : 'Place Order',
      );
      return;
    }

    final sellerId = product.ownerId ?? product.seller?.id;
    if (sellerId != null && sellerId == auth.user?.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This is your own product listing.')),
      );
      return;
    }

    final created = await showModalBottomSheet<OrderModel?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _OrderCheckoutSheet(
        product: product,
        initialAddress: auth.user?.location ?? 'Addis Ababa',
      ),
    );
    if (!mounted || created == null) return;
    if (created.paymentMethod == 'wallet') {
      unawaited(ref.read(walletProvider.notifier).loadWallet());
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ShiromedaColors.deepGreen,
        content: Text('Order ${created.orderNumber} placed successfully!'),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.push('/orders/${created.id}', extra: created);
      }
    });
  }

  Future<void> _showReportDialog(ProductModel product) async {
    final reasonCtrl = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report Product'),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Describe the issue (counterfeit, misleading, etc.)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Submit Report'),
          ),
        ],
      ),
    );

    if (submitted == true && reasonCtrl.text.trim().isNotEmpty) {
      try {
        await ref.read(productRepositoryProvider).reportProduct(
              productId: product.id,
              reason: reasonCtrl.text.trim(),
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted. Thank you.')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
    reasonCtrl.dispose();
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderCheckoutSheet extends ConsumerStatefulWidget {
  const _OrderCheckoutSheet({
    required this.product,
    required this.initialAddress,
  });

  final ProductModel product;
  final String initialAddress;

  @override
  ConsumerState<_OrderCheckoutSheet> createState() =>
      _OrderCheckoutSheetState();
}

class _OrderCheckoutSheetState extends ConsumerState<_OrderCheckoutSheet> {
  late final TextEditingController _addressCtrl;
  final TextEditingController _noteCtrl = TextEditingController();
  int _qty = 1;
  String _paymentMethod = 'cash_on_delivery';
  bool _submitting = false;
  String? _sheetError;

  @override
  void initState() {
    super.initState();
    _addressCtrl = TextEditingController(text: widget.initialAddress);
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final isRent = product.listingType == ListingType.rent;
    final maxQty =
        isRent ? 1 : (product.quantity > 0 ? product.quantity : 10);
    final totalEtb = product.price * _qty;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isRent ? 'Request Cultural Rental' : 'Place Order',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              '${product.title} • ${Formatters.etb(totalEtb, isRent: isRent, rentPeriod: product.rentPeriod)}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.palette.primaryGreen,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            if (!isRent && maxQty > 1) ...[
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Quantity'),
                  Row(
                    children: [
                      IconButton(
                        onPressed: _qty > 1 && !_submitting
                            ? () => setState(() => _qty--)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text(
                        '$_qty',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      IconButton(
                        onPressed: _qty < maxQty && !_submitting
                            ? () => setState(() => _qty++)
                            : null,
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _addressCtrl,
              decoration: const InputDecoration(
                labelText: 'Delivery / Meetup Address *',
                hintText: 'e.g. Addis Ababa, Bole',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _paymentMethod,
              decoration: const InputDecoration(
                labelText: 'Payment Method',
                prefixIcon: Icon(Icons.payments_outlined),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'cash_on_delivery',
                  child: Text('Pay on Delivery / Meetup'),
                ),
                DropdownMenuItem(
                  value: 'wallet',
                  child: Text('Shiromeda Wallet Balance'),
                ),
              ],
              onChanged: _submitting
                  ? null
                  : (v) {
                      if (v != null) {
                        setState(() => _paymentMethod = v);
                      }
                    },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Note to Seller (Optional)',
                hintText: 'Size, color preference, or rental dates...',
              ),
            ),
            if (_sheetError != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.palette.errorSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _sheetError!,
                  style: TextStyle(color: context.palette.error, fontSize: 13),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submitting
                    ? null
                    : () async {
                        if (_addressCtrl.text.trim().length < 4) {
                          setState(() {
                            _sheetError =
                                'Please enter a delivery or meetup address.';
                          });
                          return;
                        }
                        setState(() {
                          _submitting = true;
                          _sheetError = null;
                        });
                        final navigator = Navigator.of(context);
                        final created = await ref
                            .read(ordersProvider.notifier)
                            .placeOrder(
                              productId: product.id,
                              quantity: _qty,
                              shippingAddress: _addressCtrl.text.trim(),
                              paymentMethod: _paymentMethod,
                              note: _noteCtrl.text.trim(),
                            );
                        if (!mounted) return;
                        if (created != null) {
                          navigator.pop(created);
                        } else {
                          final err = ref.read(ordersProvider).error ??
                              'Failed to place order.';
                          setState(() {
                            _submitting = false;
                            _sheetError = err;
                          });
                        }
                      },
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Confirm (${Formatters.etb(totalEtb, isRent: isRent, rentPeriod: product.rentPeriod)})',
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

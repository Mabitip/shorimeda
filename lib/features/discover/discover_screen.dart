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
import '../../providers/discover_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/locale_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../widgets/ad_banner_widget.dart';
import '../../widgets/product_card.dart';
import '../../widgets/select_location_sheet.dart';
import '../../widgets/shiromeda_image.dart';
import '../../widgets/shiromeda_logo.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/state_views.dart';
import '../../widgets/tibeb_mode_selector.dart';
import '../../widgets/tibeb_pattern.dart';
import '../shell/main_shell.dart';

/// Discover & Categories screen matching the Shiromeda Discover UI mockup
/// with occasion/regional pills, featured creators, all 10 categories, and curated grid.
class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 320) {
      ref.read(discoverProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final discover = ref.watch(discoverProvider);
    final lang = ref.watch(localeProvider);
    final strings = AppStrings(lang);
    final city = ref.watch(selectedCityProvider);
    final savedIds = ref.watch(wishlistProvider.select((s) => s.savedIds));
    final palette = context.palette;

    return Scaffold(
      body: TibebCulturalBackground(
        patternOpacity: 0.05,
        child: RefreshIndicator(
          color: palette.primaryGreen,
          onRefresh: () => ref.read(discoverProvider.notifier).loadInitial(),
          child: CustomScrollView(
            controller: _scrollController,
            scrollCacheExtent: const ScrollCacheExtent.pixels(560),
            slivers: [
              // Clean White Categories Header
              SliverAppBar(
                floating: true,
                automaticallyImplyLeading: false,
                titleSpacing: 10,
                title: Row(
                  children: [
                    IconButton(
                      tooltip: 'Menu',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.menu_rounded),
                      onPressed: () => openShiromedaDrawer(context),
                    ),
                    const SizedBox(width: 2),
                    const ShiromedaLogo(size: 28, showWordmark: false),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.navDiscover,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () async {
                              final chosen = await showSelectLocationSheet(
                                context,
                                currentLocation: city,
                              );
                              if (chosen != null) {
                                await ref
                                    .read(selectedCityProvider.notifier)
                                    .setCity(chosen);
                                await ref
                                    .read(homeProvider.notifier)
                                    .loadInitial(forceRefresh: true);
                              }
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 12,
                                  color: palette.secondaryText,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    city,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 14,
                                  color: palette.secondaryText,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.notifications_none_rounded),
                    onPressed: () => context.push('/notifications'),
                  ),
                ],
              ),
              const SliverToBoxAdapter(child: TibebWovenStrip(height: 5)),

            // Search Bar + Filter Button (12px radius, #F7F8F6 input background)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => context.push('/search'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: palette.inputBackground,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: palette.border),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.search_rounded,
                                size: 20,
                                color: palette.secondaryText,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  discover.searchQuery.isEmpty
                                      ? strings.searchHint
                                      : discover.searchQuery,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.secondaryText,
                                    fontSize: 14,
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
                      color: palette.inputBackground,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _openFilterSheet(context, discover),
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: palette.border),
                          ),
                          child: Icon(
                            Icons.tune_rounded,
                            color: palette.primaryGreen,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Traditional Ethiopian Tibeb Listing Type Pills (All | Rent | Buy)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TibebOptionButton(
                        compact: true,
                        label: 'All',
                        icon: Icons.auto_awesome_mosaic_rounded,
                        selected: discover.selectedListingType == null,
                        gradientColors: const [
                          ShiromedaColors.deepGreenDark,
                          ShiromedaColors.deepGreen,
                        ],
                        borderColor: ShiromedaColors.ethiopianGold,
                        patternColor: ShiromedaColors.ethiopianGold,
                        inactiveAccentColor: ShiromedaColors.deepGreen,
                        onTap: () => ref
                            .read(discoverProvider.notifier)
                            .applyFilters(clearListingType: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TibebOptionButton(
                        compact: true,
                        label: 'Rent',
                        icon: Icons.event_available_rounded,
                        selected:
                            discover.selectedListingType == ListingType.rent,
                        gradientColors: const [
                          ShiromedaColors.deepGreen,
                          ShiromedaColors.deepGreenLight,
                        ],
                        borderColor: ShiromedaColors.ethiopianGold,
                        patternColor: ShiromedaColors.ethiopianGold,
                        inactiveAccentColor: ShiromedaColors.deepGreen,
                        onTap: () => ref
                            .read(discoverProvider.notifier)
                            .applyFilters(listingType: ListingType.rent),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TibebOptionButton(
                        compact: true,
                        label: 'Buy',
                        icon: Icons.shopping_bag_rounded,
                        selected:
                            discover.selectedListingType == ListingType.buy,
                        gradientColors: const [
                          ShiromedaColors.ethiopianGold,
                          ShiromedaColors.ethiopianGoldDark,
                        ],
                        borderColor: ShiromedaColors.deepGreen,
                        patternColor: Colors.white,
                        inactiveAccentColor: ShiromedaColors.ethiopianGoldDark,
                        onTap: () => ref
                            .read(discoverProvider.notifier)
                            .applyFilters(listingType: ListingType.buy),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Occasion & Region Filter Pills
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: CategoryModel.discoverFilters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final chip = CategoryModel.discoverFilters[index];
                    final selected = discover.selectedFilterChip == chip;
                    return ChoiceChip(
                      label: Text(chip),
                      selected: selected,
                      showCheckmark: false,
                      onSelected: (_) => ref
                          .read(discoverProvider.notifier)
                          .selectFilterChip(chip),
                    );
                  },
                ),
              ),
            ),

            // Featured Creators & Boutiques (dynamically loaded from backend)
            if (discover.creators.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        strings.featuredCreators,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      TextButton(
                        onPressed: () => _openAllCreatorsSheet(context),
                        child: const Text(
                          'See All',
                          style: TextStyle(color: ShiromedaColors.deepGreen),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 162,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: discover.creators.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final creator = discover.creators[index];
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => context.push(
                            '/seller/${creator.id}',
                            extra: creator.toProductSeller(),
                          ),
                          child: Container(
                            width: 136,
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              children: [
                                CircleAvatar(
                                  radius: 26,
                                  backgroundColor: palette.greenSoft,
                                  backgroundImage:
                                      shiromedaImageProvider(creator.avatarUrl),
                                  child: creator.avatarUrl == null ||
                                          creator.avatarUrl!.isEmpty
                                      ? Text(
                                          creator.fullName.isNotEmpty
                                              ? creator.fullName[0].toUpperCase()
                                              : 'S',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: palette.primaryGreen,
                                          ),
                                        )
                                      : null,
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        creator.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (creator.isVerified) ...[
                                      const SizedBox(width: 3),
                                      const Icon(
                                        Icons.verified_rounded,
                                        size: 13,
                                        color: ShiromedaColors.info,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 13,
                                      color: ShiromedaColors.ethiopianGold,
                                    ),
                                    const SizedBox(width: 2),
                                    Flexible(
                                      child: Text(
                                        creator.productCount > 0
                                            ? '${creator.rating.toStringAsFixed(1)} · ${creator.productCount}'
                                            : creator.rating.toStringAsFixed(1),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: palette.secondaryText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                SizedBox(
                                  width: double.infinity,
                                  height: 28,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(0, 28),
                                      backgroundColor: creator.isFollowing
                                          ? palette.greenSoft
                                          : palette.primaryAction,
                                      foregroundColor: creator.isFollowing
                                          ? palette.primaryGreen
                                          : Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onPressed: () => _handleFollowCreator(creator),
                                    child: Text(
                                      creator.isFollowing ? 'Following' : 'Follow',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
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
              ),
            ],

            // Shop by Occasion & Cultural Categories (10 categories)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                child: Text(
                  'Categories & Occasions',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: SizedBox(
                height: 112,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: discover.categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final cat = discover.categories[index];
                    final isSelected = discover.selectedCategory == cat.id;
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        ref.read(discoverProvider.notifier).applyFilters(
                              category: isSelected ? null : cat.id,
                              clearCategory: isSelected,
                            );
                      },
                      child: Container(
                        width: 146,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? palette.primaryGreen
                              : palette.cardBackground,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? palette.primaryGreen
                                : palette.divider,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          children: [
                            if (cat.imageUrl != null &&
                                cat.imageUrl!.isNotEmpty)
                              Positioned.fill(
                                child: ShiromedaImage(
                                  source: cat.imageUrl!,
                                  fit: BoxFit.cover,
                                  color: Colors.black.withValues(alpha: 0.42),
                                  colorBlendMode: BlendMode.darken,
                                ),
                              )
                            else
                              Positioned(
                                right: 0,
                                top: 0,
                                bottom: 0,
                                width: 38,
                                child: TibebPattern(
                                  opacity: isSelected ? 0.25 : 0.14,
                                  cellSize: 18,
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    cat.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: (cat.imageUrl != null &&
                                                  cat.imageUrl!.isNotEmpty) ||
                                              isSelected
                                          ? ShiromedaColors.white
                                          : palette.primaryText,
                                    ),
                                  ),
                                ],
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

            // Curated Discoveries Grid
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.curatedDiscoveries,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        const TibebAccentBar(),
                      ],
                    ),
                    if (discover.selectedCategory != null ||
                        discover.selectedListingType != null)
                      TextButton(
                        onPressed: () =>
                            ref.read(discoverProvider.notifier).applyFilters(
                                  clearCategory: true,
                                  clearListingType: true,
                                  clearPrice: true,
                                  clearLocation: true,
                                ),
                        child: const Text('Clear Filters'),
                      ),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Column(
                  children: [
                    if (discover.selectedListingType == ListingType.rent)
                      const AdPlacementSlot(
                        placement: 'RENT_SECTION',
                        audience: 'rental_interested',
                        padding: EdgeInsets.only(bottom: 8),
                      )
                    else if (discover.selectedListingType == ListingType.buy)
                      const AdPlacementSlot(
                        placement: 'BUY_SECTION',
                        audience: 'sale_interested',
                        padding: EdgeInsets.only(bottom: 8),
                      )
                    else
                      const AdPlacementSlot(
                        placement: 'EXPLORE_SECTION',
                        padding: EdgeInsets.only(bottom: 8),
                      ),
                    if (discover.selectedCategory != null)
                      AdPlacementSlot(
                        placement: 'CATEGORY_PAGE',
                        category: discover.selectedCategory,
                        padding: const EdgeInsets.only(bottom: 8),
                      ),
                  ],
                ),
              ),
            ),

            if (discover.isLoading)
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(child: ProductGridSkeleton()),
              )
            else if (discover.error != null && discover.products.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorStateView(
                  message: discover.error!,
                  onRetry: () =>
                      ref.read(discoverProvider.notifier).loadInitial(),
                ),
              )
            else if (discover.products.isEmpty)
              SliverToBoxAdapter(
                child: EmptyStateView(
                  icon: Icons.search_off_rounded,
                  title: 'No matching cultural items',
                  subtitle:
                      'Try clearing a filter or searching another category.',
                  actionLabel: 'Reset Filters',
                  onAction: () =>
                      ref.read(discoverProvider.notifier).applyFilters(
                            clearCategory: true,
                            clearListingType: true,
                            clearPrice: true,
                            clearLocation: true,
                          ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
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
                      final product = discover.products[index];
                      return ProductCard(
                        product: product,
                        isWishlisted: savedIds.contains(product.id) ||
                            product.isWishlisted,
                        onTap: () => context.push('/product/${product.id}'),
                        onWishlistTap: () {
                          if (!ref.read(authProvider).isAuthenticated &&
                              !ApiConfig.allowSampleCatalog) {
                            context.push('/login');
                            return;
                          }
                          ref.read(wishlistProvider.notifier).toggle(product);
                        },
                      );
                    },
                    childCount: discover.products.length,
                  ),
                ),
              ),
          ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleFollowCreator(CreatorSpotlight creator) async {
    if (!ref.read(authProvider).isAuthenticated) {
      context.push('/login');
      return;
    }
    try {
      await ref.read(discoverProvider.notifier).toggleFollowCreator(creator.id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update follow status right now.')),
      );
    }
  }

  Future<void> _openAllCreatorsSheet(BuildContext context) async {
    final palette = context.palette;
    final initial = ref.read(discoverProvider).creators;
    var items = List<CreatorSpotlight>.from(initial);
    var loading = true;
    var search = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            if (loading) {
              loading = false;
              ref.read(discoverProvider.notifier).fetchAllCreators().then((all) {
                if (ctx.mounted && all.isNotEmpty) {
                  setModalState(() => items = all);
                }
              }).catchError((_) {});
            }
            final filtered = search.trim().isEmpty
                ? items
                : items.where((c) {
                    final q = search.trim().toLowerCase();
                    return c.fullName.toLowerCase().contains(q) ||
                        (c.location?.toLowerCase().contains(q) ?? false) ||
                        (c.username?.toLowerCase().contains(q) ?? false);
                  }).toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.72,
              minChildSize: 0.45,
              maxChildSize: 0.92,
              builder: (_, scrollCtrl) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings(ref.read(localeProvider)).featuredCreators,
                          style: Theme.of(ctx).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          decoration: const InputDecoration(
                            hintText: 'Filter creators & boutiques...',
                            prefixIcon: Icon(Icons.search_rounded),
                            isDense: true,
                          ),
                          onChanged: (v) => setModalState(() => search = v),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text('No matching creators or boutiques.'),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final creator = filtered[idx];
                              return Card(
                                child: ListTile(
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    context.push(
                                      '/seller/${creator.id}',
                                      extra: creator.toProductSeller(),
                                    );
                                  },
                                  leading: CircleAvatar(
                                    backgroundColor: palette.greenSoft,
                                    backgroundImage: shiromedaImageProvider(
                                      creator.avatarUrl,
                                    ),
                                    child: creator.avatarUrl == null ||
                                            creator.avatarUrl!.isEmpty
                                        ? Text(
                                            creator.fullName.isNotEmpty
                                                ? creator.fullName[0]
                                                    .toUpperCase()
                                                : 'S',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: palette.primaryGreen,
                                            ),
                                          )
                                        : null,
                                  ),
                                  title: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          creator.fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (creator.isVerified) ...[
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.verified_rounded,
                                          size: 14,
                                          color: ShiromedaColors.info,
                                        ),
                                      ],
                                    ],
                                  ),
                                  subtitle: Text(
                                    [
                                      '★ ${creator.rating.toStringAsFixed(1)}',
                                      if (creator.productCount > 0)
                                        '${creator.productCount} listings',
                                      if (creator.location != null &&
                                          creator.location!.isNotEmpty)
                                        creator.location!,
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: SizedBox(
                                    height: 32,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        backgroundColor: creator.isFollowing
                                            ? palette.greenSoft
                                            : palette.primaryAction,
                                        foregroundColor: creator.isFollowing
                                            ? palette.primaryGreen
                                            : Colors.white,
                                      ),
                                      onPressed: () async {
                                        if (!ref
                                            .read(authProvider)
                                            .isAuthenticated) {
                                          Navigator.pop(ctx);
                                          context.push('/login');
                                          return;
                                        }
                                        final next = !creator.isFollowing;
                                        setModalState(() {
                                          items = items
                                              .map(
                                                (c) => c.id == creator.id
                                                    ? c.copyWith(
                                                        isFollowing: next,
                                                      )
                                                    : c,
                                              )
                                              .toList();
                                        });
                                        try {
                                          await ref
                                              .read(discoverProvider.notifier)
                                              .toggleFollowCreator(creator.id);
                                        } catch (_) {
                                          if (ctx.mounted) {
                                            setModalState(() {
                                              items = items
                                                  .map(
                                                    (c) => c.id == creator.id
                                                        ? c.copyWith(
                                                            isFollowing: !next,
                                                          )
                                                        : c,
                                                  )
                                                  .toList();
                                            });
                                          }
                                        }
                                      },
                                      child: Text(
                                        creator.isFollowing
                                            ? 'Following'
                                            : 'Follow',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openFilterSheet(
    BuildContext context,
    DiscoverState state,
  ) async {
    String? category = state.selectedCategory;
    ListingType? listingType = state.selectedListingType;
    String sort = state.sort;
    final minCtrl = TextEditingController(
      text: state.minPrice?.toStringAsFixed(0) ?? '',
    );
    final maxCtrl = TextEditingController(
      text: state.maxPrice?.toStringAsFixed(0) ?? '',
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Filter & Sort',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Listing Type',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: listingType == null,
                        onSelected: (_) =>
                            setModalState(() => listingType = null),
                      ),
                      ChoiceChip(
                        label: const Text('Buy'),
                        selected: listingType == ListingType.buy,
                        onSelected: (_) =>
                            setModalState(() => listingType = ListingType.buy),
                      ),
                      ChoiceChip(
                        label: const Text('Rent'),
                        selected: listingType == ListingType.rent,
                        onSelected: (_) =>
                            setModalState(() => listingType = ListingType.rent),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Category',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: category,
                    decoration: const InputDecoration(
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All Categories'),
                      ),
                      ...state.categories.map(
                        (c) => DropdownMenuItem<String?>(
                          value: c.id,
                          child: Text(c.name),
                        ),
                      ),
                    ],
                    onChanged: (v) => setModalState(() => category = v),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Price Range (ETB)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: minCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(hintText: 'Min ETB'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: maxCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(hintText: 'Max ETB'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Sort By',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in const {
                        'newest': 'Newest',
                        'popular': 'Popular',
                        'price_asc': 'Price: Low-High',
                        'price_desc': 'Price: High-Low',
                      }.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: sort == entry.key,
                          onSelected: (_) =>
                              setModalState(() => sort = entry.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ref.read(discoverProvider.notifier).applyFilters(
                            category: category,
                            clearCategory: category == null,
                            listingType: listingType,
                            clearListingType: listingType == null,
                            minPrice: double.tryParse(minCtrl.text.trim()),
                            maxPrice: double.tryParse(maxCtrl.text.trim()),
                            clearPrice: minCtrl.text.trim().isEmpty &&
                                maxCtrl.text.trim().isEmpty,
                            sort: sort,
                          );
                    },
                    child: const Text('Apply Filters'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

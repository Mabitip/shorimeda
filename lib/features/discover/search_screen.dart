import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/discover_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../widgets/ad_banner_widget.dart';
import '../../widgets/product_card.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/state_views.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(discoverProvider).searchQuery,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final discover = ref.watch(discoverProvider);
    final wishlist = ref.watch(wishlistProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: ref.read(discoverProvider.notifier).onSearchChanged,
            onSubmitted: ref.read(discoverProvider.notifier).submitSearch,
            decoration: InputDecoration(
              hintText: 'Search Habesha kemis, seller, location...',
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _controller.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _controller.clear();
                        ref.read(discoverProvider.notifier).onSearchChanged('');
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          // Listing Mode Filter Chips (defaults to active Home Rent/Buy mode)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: discover.selectedListingType == null,
                    showCheckmark: false,
                    onSelected: (_) => ref
                        .read(discoverProvider.notifier)
                        .applyFilters(clearListingType: true),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Rent'),
                    selected: discover.selectedListingType == ListingType.rent,
                    showCheckmark: false,
                    onSelected: (_) => ref
                        .read(discoverProvider.notifier)
                        .applyFilters(listingType: ListingType.rent),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Buy'),
                    selected: discover.selectedListingType == ListingType.buy,
                    showCheckmark: false,
                    onSelected: (_) => ref
                        .read(discoverProvider.notifier)
                        .applyFilters(listingType: ListingType.buy),
                  ),
                ],
              ),
            ),
          ),

          // Recent Searches
          if (discover.recentSearches.isNotEmpty && _controller.text.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Recent Searches',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref
                              .read(discoverProvider.notifier)
                              .clearRecentSearches(),
                          child: const Text('Clear'),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: discover.recentSearches
                          .map(
                            (term) => ActionChip(
                              label: Text(term),
                              avatar: const Icon(Icons.history_rounded, size: 16),
                              onPressed: () {
                                _controller.text = term;
                                ref
                                    .read(discoverProvider.notifier)
                                    .submitSearch(term);
                              },
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),

          // Live API Suggestions
          if (discover.suggestions.isNotEmpty)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: discover.suggestions.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final suggestion = discover.suggestions[i];
                    return ActionChip(
                      label: Text(suggestion),
                      onPressed: () {
                        _controller.text = suggestion;
                        ref
                            .read(discoverProvider.notifier)
                            .submitSearch(suggestion);
                      },
                    );
                  },
                ),
              ),
            ),

          const SliverToBoxAdapter(
            child: AdPlacementSlot(
              placement: 'SEARCH_RESULTS',
              padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
            ),
          ),

          if (discover.isLoading)
            const SliverPadding(
              padding: EdgeInsets.all(16),
              sliver: SliverToBoxAdapter(child: ProductGridSkeleton()),
            )
          else if (discover.products.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyStateView(
                icon: Icons.search_rounded,
                title: 'No results found',
                subtitle:
                    'Try searching by item name, category, region, or seller name.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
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
                      isWishlisted: wishlist.savedIds.contains(product.id) ||
                          product.isWishlisted,
                      onTap: () => context.push('/product/${product.id}'),
                      onWishlistTap: () {
                        if (!ref.read(authProvider).isAuthenticated) {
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
    );
  }
}

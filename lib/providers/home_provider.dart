import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_exception.dart';
import '../models/product_model.dart';
import '../repositories/product_repository.dart';
import 'core_providers.dart';
import 'locale_provider.dart';

class HomeState {
  const HomeState({
    this.selectedMode = ListingType.rent,
    this.feed,
    this.allProducts = const [],
    this.isLoading = true,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.page = 1,
    this.error,
    this.isShowingCachedData = false,
  });

  final ListingType selectedMode;
  final HomeFeedData? feed;
  final List<ProductModel> allProducts;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final int page;
  final String? error;
  final bool isShowingCachedData;

  HomeState copyWith({
    ListingType? selectedMode,
    HomeFeedData? feed,
    List<ProductModel>? allProducts,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? page,
    String? error,
    bool clearError = false,
    bool? isShowingCachedData,
  }) {
    return HomeState(
      selectedMode: selectedMode ?? this.selectedMode,
      feed: feed ?? this.feed,
      allProducts: allProducts ?? this.allProducts,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      error: clearError ? null : (error ?? this.error),
      isShowingCachedData: isShowingCachedData ?? this.isShowingCachedData,
    );
  }
}

final homeProvider = NotifierProvider<HomeNotifier, HomeState>(
  HomeNotifier.new,
);

class HomeNotifier extends Notifier<HomeState> {
  @override
  HomeState build() {
    Future.microtask(loadInitial);
    return const HomeState();
  }

  /// Switches between Rent and Buy immediately using mode-keyed local cache first.
  Future<void> setMode(ListingType mode) async {
    if (state.selectedMode == mode) return;
    final repo = ref.read(productRepositoryProvider);
    final city = ref.read(selectedCityProvider);
    final cached = repo.getCachedHomeFeed(listingType: mode, location: city);
    state = state.copyWith(
      selectedMode: mode,
      feed: cached ?? state.feed,
      allProducts: cached?.recentProducts ?? const [],
      page: 1,
      hasMore: true,
      isLoading: cached == null,
      isShowingCachedData: cached != null,
      clearError: true,
    );
    await loadInitial();
  }

  Future<void> loadInitial({bool forceRefresh = false}) async {
    final repo = ref.read(productRepositoryProvider);
    final city = ref.read(selectedCityProvider);
    final mode = state.selectedMode;

    if (!forceRefresh &&
        state.feed != null &&
        state.allProducts.isNotEmpty &&
        repo.isHomeFeedFresh(mode, location: city)) {
      return;
    }

    final cached = repo.getCachedHomeFeed(listingType: mode, location: city);
    if (cached != null) {
      state = state.copyWith(
        feed: cached,
        allProducts:
            state.allProducts.isEmpty ? cached.recentProducts : state.allProducts,
        isLoading: false,
        isShowingCachedData: true,
        clearError: true,
      );
    } else {
      state = state.copyWith(isLoading: true, clearError: true);
    }

    try {
      // Single consolidated Home API request (avoids duplicate parallel products?page=1 call)
      final feed = await repo.fetchHomeFeed(
        location: city,
        listingType: mode,
        forceRefresh: forceRefresh,
      );
      final initialProducts = feed.recentProducts.isNotEmpty
          ? feed.recentProducts
          : (await repo.fetchProducts(
              ProductQuery(page: 1, location: city, listingType: mode),
            ))
              .items;

      state = state.copyWith(
        feed: feed,
        allProducts: initialProducts,
        page: 1,
        hasMore: initialProducts.length >= 10,
        isLoading: false,
        isShowingCachedData: false,
        clearError: true,
      );
    } on ApiException catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: state.allProducts.isEmpty ? e.message : null,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: state.allProducts.isEmpty ? e.toString() : null,
      );
    }
  }

  Future<void> loadMoreProducts() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final nextPage = state.page + 1;
      final city = ref.read(selectedCityProvider);
      final res = await ref.read(productRepositoryProvider).fetchProducts(
            ProductQuery(
              page: nextPage,
              location: city,
              listingType: state.selectedMode,
            ),
          );
      state = state.copyWith(
        allProducts: [...state.allProducts, ...res.items],
        page: nextPage,
        hasMore: res.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  void syncWishlistFlag(String productId, bool isWishlisted) {
    List<ProductModel> mapList(List<ProductModel> list) => list
        .map((p) => p.id == productId ? p.copyWith(isWishlisted: isWishlisted) : p)
        .toList();

    final currentFeed = state.feed;
    state = state.copyWith(
      allProducts: mapList(state.allProducts),
      feed: currentFeed == null
          ? null
          : HomeFeedData(
              banners: currentFeed.banners,
              categories: currentFeed.categories,
              recentProducts: mapList(currentFeed.recentProducts),
              trendingProducts: mapList(currentFeed.trendingProducts),
              recommendedProducts: mapList(currentFeed.recommendedProducts),
              newArrivals: mapList(currentFeed.newArrivals),
              featuredKemis: mapList(currentFeed.featuredKemis),
              nearbyProducts: mapList(currentFeed.nearbyProducts),
            ),
    );
  }
}

import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_exception.dart';
import '../models/banner_model.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../repositories/product_repository.dart';
import 'core_providers.dart';

class DiscoverState {
  const DiscoverState({
    this.products = const [],
    this.categories = CategoryModel.canonicalCategories,
    this.creators = const [],
    this.selectedFilterChip = 'All',
    this.selectedCategory,
    this.selectedListingType,
    this.selectedLocation,
    this.minPrice,
    this.maxPrice,
    this.sort = 'newest',
    this.searchQuery = '',
    this.suggestions = const [],
    this.recentSearches = const [],
    this.isLoading = true,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.page = 1,
    this.error,
  });

  final List<ProductModel> products;
  final List<CategoryModel> categories;
  final List<CreatorSpotlight> creators;
  final String selectedFilterChip;
  final String? selectedCategory;
  final ListingType? selectedListingType;
  final String? selectedLocation;
  final double? minPrice;
  final double? maxPrice;
  final String sort;
  final String searchQuery;
  final List<String> suggestions;
  final List<String> recentSearches;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final int page;
  final String? error;

  DiscoverState copyWith({
    List<ProductModel>? products,
    List<CategoryModel>? categories,
    List<CreatorSpotlight>? creators,
    String? selectedFilterChip,
    String? selectedCategory,
    bool clearCategory = false,
    ListingType? selectedListingType,
    bool clearListingType = false,
    String? selectedLocation,
    bool clearLocation = false,
    double? minPrice,
    double? maxPrice,
    bool clearPrice = false,
    String? sort,
    String? searchQuery,
    List<String>? suggestions,
    List<String>? recentSearches,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? page,
    String? error,
    bool clearError = false,
  }) {
    return DiscoverState(
      products: products ?? this.products,
      categories: categories ?? this.categories,
      creators: creators ?? this.creators,
      selectedFilterChip: selectedFilterChip ?? this.selectedFilterChip,
      selectedCategory:
          clearCategory ? null : (selectedCategory ?? this.selectedCategory),
      selectedListingType: clearListingType
          ? null
          : (selectedListingType ?? this.selectedListingType),
      selectedLocation:
          clearLocation ? null : (selectedLocation ?? this.selectedLocation),
      minPrice: clearPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearPrice ? null : (maxPrice ?? this.maxPrice),
      sort: sort ?? this.sort,
      searchQuery: searchQuery ?? this.searchQuery,
      suggestions: suggestions ?? this.suggestions,
      recentSearches: recentSearches ?? this.recentSearches,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final discoverProvider = NotifierProvider<DiscoverNotifier, DiscoverState>(
  DiscoverNotifier.new,
);

class DiscoverNotifier extends Notifier<DiscoverState> {
  Timer? _debounce;
  CancelToken? _activeCancel;

  @override
  DiscoverState build() {
    ref.onDispose(() {
      _debounce?.cancel();
      _activeCancel?.cancel();
    });
    final recent = ref.read(localCacheServiceProvider).getRecentSearches();
    Future.microtask(loadInitial);
    return DiscoverState(recentSearches: recent);
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final repo = ref.read(productRepositoryProvider);
    final productQuery = _buildQuery(page: 1);
    try {
      final results = await Future.wait([
        repo.fetchCategories(),
        _fetchCreatorsForQuery(productQuery),
        repo.fetchProducts(productQuery),
      ]);

      final categories = results[0] as List<CategoryModel>;
      final creators = results[1] as List<CreatorSpotlight>;
      final productsRes = results[2] as dynamic;

      state = state.copyWith(
        categories: categories,
        creators: creators,
        products: List<ProductModel>.from(productsRes.items as List),
        page: 1,
        hasMore: productsRes.hasMore as bool,
        isLoading: false,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    }
  }

  Future<List<CreatorSpotlight>> _fetchCreatorsForQuery(
    ProductQuery query, {
    int limit = 10,
    CancelToken? cancelToken,
  }) {
    return ref.read(productRepositoryProvider).fetchFeaturedCreators(
          listingType: query.listingType,
          category: query.category,
          occasion: query.occasion,
          region: query.region,
          location: query.location,
          query: query.query,
          limit: limit,
          cancelToken: cancelToken,
        );
  }

  Future<List<CreatorSpotlight>> fetchAllCreators({String? query}) {
    final baseQuery = _buildQuery(page: 1);
    return ref.read(productRepositoryProvider).fetchFeaturedCreators(
          listingType: baseQuery.listingType,
          category: baseQuery.category,
          occasion: baseQuery.occasion,
          region: baseQuery.region,
          location: baseQuery.location,
          query: query ?? baseQuery.query,
          limit: 50,
        );
  }

  ProductQuery _buildQuery({required int page}) {
    final chip = state.selectedFilterChip;
    final isRegion = const ['Gondar', 'Tigray', 'Oromo', 'Gurage'].contains(chip);
    return ProductQuery(
      page: page,
      query: state.searchQuery,
      category: state.selectedCategory,
      occasion: (!isRegion && chip != 'All') ? chip : null,
      region: isRegion ? chip : null,
      listingType: state.selectedListingType,
      location: state.selectedLocation,
      minPrice: state.minPrice,
      maxPrice: state.maxPrice,
      sort: state.sort,
    );
  }

  Future<void> refreshProducts() async {
    _activeCancel?.cancel();
    _activeCancel = CancelToken();
    state = state.copyWith(isLoading: true, clearError: true);
    final query = _buildQuery(page: 1);
    try {
      final results = await Future.wait([
        ref.read(productRepositoryProvider).fetchProducts(
              query,
              cancelToken: _activeCancel,
            ),
        _fetchCreatorsForQuery(query, cancelToken: _activeCancel),
      ]);
      final res = results[0] as dynamic;
      final creators = results[1] as List<CreatorSpotlight>;
      state = state.copyWith(
        products: List<ProductModel>.from(res.items as List),
        creators: creators,
        page: 1,
        hasMore: res.hasMore as bool,
        isLoading: false,
      );
    } on ApiException catch (e) {
      if (e.kind != ApiErrorKind.cancelled) {
        state = state.copyWith(isLoading: false, error: e.message);
      }
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final nextPage = state.page + 1;
      final res = await ref
          .read(productRepositoryProvider)
          .fetchProducts(_buildQuery(page: nextPage));
      state = state.copyWith(
        products: [...state.products, ...res.items],
        page: nextPage,
        hasMore: res.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  void selectFilterChip(String chip) {
    state = state.copyWith(selectedFilterChip: chip);
    refreshProducts();
  }

  void applyFilters({
    String? category,
    bool clearCategory = false,
    ListingType? listingType,
    bool clearListingType = false,
    String? location,
    bool clearLocation = false,
    double? minPrice,
    double? maxPrice,
    bool clearPrice = false,
    String? sort,
  }) {
    state = state.copyWith(
      selectedCategory: category,
      clearCategory: clearCategory,
      selectedListingType: listingType,
      clearListingType: clearListingType,
      selectedLocation: location,
      clearLocation: clearLocation,
      minPrice: minPrice,
      maxPrice: maxPrice,
      clearPrice: clearPrice,
      sort: sort ?? state.sort,
    );
    refreshProducts();
  }

  void onSearchChanged(String value) {
    state = state.copyWith(searchQuery: value);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      await refreshProducts();
      if (value.trim().length >= 2) {
        try {
          final suggestions = await ref
              .read(productRepositoryProvider)
              .fetchSearchSuggestions(value, cancelToken: _activeCancel);
          state = state.copyWith(suggestions: suggestions);
        } catch (_) {}
      } else {
        state = state.copyWith(suggestions: const []);
      }
    });
  }

  Future<void> submitSearch(String value) async {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      await ref.read(localCacheServiceProvider).addRecentSearch(trimmed);
      state = state.copyWith(
        searchQuery: trimmed,
        recentSearches:
            ref.read(localCacheServiceProvider).getRecentSearches(),
      );
    }
    await refreshProducts();
  }

  Future<void> clearRecentSearches() async {
    await ref.read(localCacheServiceProvider).clearRecentSearches();
    state = state.copyWith(recentSearches: const []);
  }

  Future<bool?> toggleFollowCreator(String creatorId) async {
    final previous = state.creators;
    state = state.copyWith(
      creators: previous
          .map(
            (c) => c.id == creatorId
                ? c.copyWith(
                    isFollowing: !c.isFollowing,
                    followersCount: c.isFollowing
                        ? (c.followersCount > 0 ? c.followersCount - 1 : 0)
                        : c.followersCount + 1,
                  )
                : c,
          )
          .toList(),
    );
    try {
      final serverFollowing = await ref
          .read(productRepositoryProvider)
          .toggleFollowCreator(creatorId);
      if (serverFollowing != null) {
        state = state.copyWith(
          creators: state.creators
              .map(
                (c) => c.id == creatorId
                    ? c.copyWith(isFollowing: serverFollowing)
                    : c,
              )
              .toList(),
        );
      }
      return serverFollowing;
    } catch (_) {
      state = state.copyWith(creators: previous);
      rethrow;
    }
  }
}

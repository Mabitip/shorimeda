import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import '../core/data/sample_catalog_data.dart';
import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/network/api_exception.dart';
import '../core/services/image_compression_service.dart';
import '../core/storage/local_cache_service.dart';
import '../core/utils/json_helpers.dart';
import '../core/utils/local_media_helper.dart';
import '../features/products/models/product_location_model.dart';
import '../features/products/models/product_stats_model.dart';
import '../models/banner_model.dart';
import '../models/category_model.dart';
import '../models/paginated_response.dart';
import '../models/posting_allowance_model.dart';
import '../models/product_model.dart';

class HomeFeedData {
  const HomeFeedData({
    required this.banners,
    required this.categories,
    required this.recentProducts,
    required this.trendingProducts,
    required this.recommendedProducts,
    required this.newArrivals,
    required this.featuredKemis,
    required this.nearbyProducts,
  });

  final List<PromoBanner> banners;
  final List<CategoryModel> categories;
  final List<ProductModel> recentProducts;
  final List<ProductModel> trendingProducts;
  final List<ProductModel> recommendedProducts;
  final List<ProductModel> newArrivals;
  final List<ProductModel> featuredKemis;
  final List<ProductModel> nearbyProducts;

  factory HomeFeedData.fromJson(Map<String, dynamic> raw) {
    final json = JsonHelpers.unwrapData(raw);

    List<ProductModel> parseProducts(List<String> keys) {
      for (final key in keys) {
        final list = json[key];
        if (list is List) {
          return list
              .whereType<Map<String, dynamic>>()
              .map(ProductModel.fromJson)
              .toList();
        }
      }
      return const [];
    }

    final rawBanners = (json['banners'] as List<dynamic>?) ?? const [];
    final rawCategories = (json['categories'] as List<dynamic>?) ?? const [];

    return HomeFeedData(
      banners: rawBanners
          .whereType<Map<String, dynamic>>()
          .map(PromoBanner.fromJson)
          .toList(),
      categories: rawCategories.isNotEmpty
          ? rawCategories
              .whereType<Map<String, dynamic>>()
              .map(CategoryModel.fromJson)
              .toList()
          : CategoryModel.canonicalCategories,
      recentProducts: parseProducts(['recentProducts', 'recent', 'latest']),
      trendingProducts: parseProducts(['trendingProducts', 'trending']),
      recommendedProducts: parseProducts(['recommendedProducts', 'recommended']),
      newArrivals: parseProducts(['newArrivals', 'new_arrivals']),
      featuredKemis: parseProducts(['featuredKemis', 'habeshaKemis']),
      nearbyProducts: parseProducts(['nearbyProducts', 'nearby']),
    );
  }
}

class ProductQuery {
  const ProductQuery({
    this.page = 1,
    this.limit = ApiConfig.defaultPageSize,
    this.query,
    this.category,
    this.occasion,
    this.region,
    this.listingType,
    this.availability,
    this.location,
    this.minPrice,
    this.maxPrice,
    this.sort = 'newest',
  });

  final int page;
  final int limit;
  final String? query;
  final String? category;
  final String? occasion;
  final String? region;
  final ListingType? listingType;
  final String? availability;
  final String? location;
  final double? minPrice;
  final double? maxPrice;
  final String sort;

  Map<String, dynamic> toQueryParams() {
    return {
      'page': page,
      'limit': limit,
      if (query != null && query!.trim().isNotEmpty) 'q': query!.trim(),
      if (category != null && category!.isNotEmpty) 'category': category,
      if (occasion != null && occasion!.isNotEmpty && occasion != 'All')
        'occasion': occasion,
      if (region != null && region!.isNotEmpty) 'region': region,
      if (listingType != null) 'listingType': listingType!.value,
      if (availability != null && availability!.isNotEmpty)
        'availability': availability,
      if (location != null && location!.isNotEmpty) 'location': location,
      if (minPrice != null) 'minPrice': minPrice,
      if (maxPrice != null) 'maxPrice': maxPrice,
      'sort': sort,
    };
  }
}

class _TimedCacheEntry<T> {
  const _TimedCacheEntry(this.value, this.cachedAt);
  final T value;
  final DateTime cachedAt;

  bool isValid(Duration ttl) => DateTime.now().difference(cachedAt) <= ttl;
}

HomeFeedData _parseHomeFeedInIsolate(Map<String, dynamic> payload) =>
    HomeFeedData.fromJson(payload);

PaginatedResponse<ProductModel> _parseProductsPageInIsolate(
  Map<String, dynamic> args,
) {
  return PaginatedResponse<ProductModel>.fromJson(
    args['raw'],
    ProductModel.fromJson,
    requestedPage: args['page'] as int,
    requestedLimit: args['limit'] as int,
  );
}

class ProductRepository {
  ProductRepository({
    required ApiClient apiClient,
    required LocalCacheService cacheService,
    required this._imageService,
  })  : _api = apiClient,
        _cache = cacheService;

  final ApiClient _api;
  final LocalCacheService _cache;
  final ImageCompressionService _imageService;

  final Map<String, _TimedCacheEntry<HomeFeedData>> _homeMemoryCache = {};
  final Map<String, _TimedCacheEntry<ProductModel>> _productMemoryCache = {};
  final Map<String, _TimedCacheEntry<PaginatedResponse<ProductModel>>>
      _listMemoryCache = {};
  _TimedCacheEntry<List<CategoryModel>>? _categoriesMemoryCache;

  void invalidateProductCaches() {
    _homeMemoryCache.clear();
    _productMemoryCache.clear();
    _listMemoryCache.clear();
    _cache.clearHomeCaches();
  }

  Future<HomeFeedData> fetchHomeFeed({
    String? location,
    ListingType? listingType,
    bool forceRefresh = false,
  }) async {
    final modeKey = listingType?.value ?? 'all';
    final cacheKey = '$modeKey|${location ?? ''}';

    if (!forceRefresh) {
      final mem = _homeMemoryCache[cacheKey];
      if (mem != null && mem.isValid(const Duration(seconds: 45))) {
        return mem.value;
      }
    }

    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.homeFeed,
        queryParameters: {
          if (location != null && location.isNotEmpty) 'location': location,
          if (listingType != null) 'listingType': listingType.value,
        },
      );
      final payload = res.data ?? const {};
      final parsed = !kIsWeb && payload.length > 2
          ? await compute(_parseHomeFeedInIsolate, payload)
          : HomeFeedData.fromJson(payload);
      _homeMemoryCache[cacheKey] = _TimedCacheEntry(parsed, DateTime.now());
      await _cache.cacheHomeFeed(payload, mode: modeKey);
      return parsed;
    } on ApiException {
      final mem = _homeMemoryCache[cacheKey];
      if (mem != null) return mem.value;
      final cached = _cache.getCachedHomeFeed(mode: modeKey);
      if (cached != null) {
        return HomeFeedData.fromJson(cached);
      }
      if (ApiConfig.allowSampleCatalog) {
        return SampleCatalogData.buildHomeFeed();
      }
      rethrow;
    }
  }

  HomeFeedData? getCachedHomeFeed({
    ListingType? listingType,
    String? location,
  }) {
    final modeKey = listingType?.value ?? 'all';
    final cacheKey = '$modeKey|${location ?? ''}';
    final mem = _homeMemoryCache[cacheKey];
    if (mem != null) return mem.value;
    final cached = _cache.getCachedHomeFeed(mode: modeKey);
    if (cached == null) return null;
    final parsed = HomeFeedData.fromJson(cached);
    // Hydrate memory map for instant switching, but stamp epoch 0 so cold-start
    // disk cache still triggers a background network refresh.
    _homeMemoryCache[cacheKey] =
        _TimedCacheEntry(parsed, DateTime.fromMillisecondsSinceEpoch(0));
    return parsed;
  }

  bool isHomeFeedFresh(ListingType? listingType, {String? location}) {
    final modeKey = listingType?.value ?? 'all';
    final cacheKey = '$modeKey|${location ?? ''}';
    final mem = _homeMemoryCache[cacheKey];
    return mem != null && mem.isValid(const Duration(seconds: 45));
  }

  Future<List<CategoryModel>> fetchCategories({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _categoriesMemoryCache != null &&
        _categoriesMemoryCache!.isValid(const Duration(minutes: 5))) {
      return _categoriesMemoryCache!.value;
    }
    try {
      final res = await _api.get<dynamic>(ApiEndpoints.categories);
      final raw = res.data;
      final list = raw is List
          ? raw
          : (JsonHelpers.unwrapData(raw)['categories'] ??
                  JsonHelpers.unwrapData(raw)['items']) as List<dynamic>? ??
              const [];
      if (list.isEmpty) return CategoryModel.canonicalCategories;
      await _cache.cacheCategories(list);
      final parsed = list
          .whereType<Map<String, dynamic>>()
          .map(CategoryModel.fromJson)
          .toList();
      _categoriesMemoryCache = _TimedCacheEntry(parsed, DateTime.now());
      return parsed;
    } on ApiException {
      final cached = _cache.getCachedCategories();
      if (cached != null && cached.isNotEmpty) {
        return cached.map(CategoryModel.fromJson).toList();
      }
      if (ApiConfig.allowSampleCatalog) {
        return CategoryModel.canonicalCategories;
      }
      rethrow;
    }
  }

  Future<List<CreatorSpotlight>> fetchFeaturedCreators({
    ListingType? listingType,
    String? category,
    String? occasion,
    String? region,
    String? location,
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async {
    final hasFilters = listingType != null ||
        (category != null && category.isNotEmpty) ||
        (occasion != null && occasion.isNotEmpty && occasion != 'All') ||
        (region != null && region.isNotEmpty) ||
        (location != null && location.isNotEmpty && location != 'All') ||
        (query != null && query.trim().isNotEmpty);

    try {
      final res = await _api.get<dynamic>(
        ApiEndpoints.featuredCreators,
        queryParameters: {
          'limit': limit,
          if (listingType != null) 'listingType': listingType.value,
          if (category != null && category.isNotEmpty) 'category': category,
          if (occasion != null && occasion.isNotEmpty && occasion != 'All')
            'occasion': occasion,
          if (region != null && region.isNotEmpty) 'region': region,
          if (location != null && location.isNotEmpty && location != 'All')
            'location': location,
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        },
        cancelToken: cancelToken,
      );
      final raw = res.data;
      final list = raw is List
          ? raw
          : (JsonHelpers.unwrapData(raw)['creators'] ??
                  JsonHelpers.unwrapData(raw)['items']) as List<dynamic>? ??
              const [];
      final parsed = list
          .whereType<Map<String, dynamic>>()
          .map(CreatorSpotlight.fromJson)
          .where((c) => c.id.isNotEmpty && c.fullName.isNotEmpty)
          .toList();

      if (!hasFilters && limit <= 10) {
        await _cache.cacheFeaturedCreators(
          parsed.map((c) => c.toJson()).toList(),
        );
      }
      return parsed;
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.cancelled) rethrow;
      if (!hasFilters) {
        final cached = _cache.getCachedFeaturedCreators();
        if (cached != null && cached.isNotEmpty) {
          return cached.map(CreatorSpotlight.fromJson).toList();
        }
      }
      return const [];
    }
  }

  Future<bool?> toggleFollowCreator(String creatorId) async {
    final res = await _api.post<dynamic>(
      ApiEndpoints.toggleFollowCreator(creatorId),
    );
    final raw = res.data;
    if (raw is Map<String, dynamic>) {
      final data = JsonHelpers.unwrapData(raw);
      if (data.containsKey('isFollowing') || data.containsKey('following')) {
        return JsonHelpers.boolean(data, ['isFollowing', 'following']);
      }
    }
    return null;
  }

  Future<PaginatedResponse<ProductModel>> fetchProducts(
    ProductQuery query, {
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) async {
    final params = query.toQueryParams();
    final cacheKey = params.entries.map((e) => '${e.key}=${e.value}').join('&');
    if (!forceRefresh && query.page == 1) {
      final mem = _listMemoryCache[cacheKey];
      if (mem != null && mem.isValid(const Duration(seconds: 45))) {
        return mem.value;
      }
    }
    try {
      final res = await _api.get<dynamic>(
        ApiEndpoints.products,
        queryParameters: params,
        cancelToken: cancelToken,
      );
      final parsed = !kIsWeb && res.data is Map<String, dynamic>
          ? await compute(_parseProductsPageInIsolate, {
              'raw': res.data,
              'page': query.page,
              'limit': query.limit,
            })
          : PaginatedResponse<ProductModel>.fromJson(
              res.data,
              ProductModel.fromJson,
              requestedPage: query.page,
              requestedLimit: query.limit,
            );
      if (query.page == 1) {
        _listMemoryCache[cacheKey] = _TimedCacheEntry(parsed, DateTime.now());
      }
      return parsed;
    } on ApiException catch (e) {
      final mem = _listMemoryCache[cacheKey];
      if (mem != null && e.kind != ApiErrorKind.cancelled) {
        return mem.value;
      }
      if (ApiConfig.allowSampleCatalog && e.kind != ApiErrorKind.cancelled) {
        final filtered = SampleCatalogData.filterProducts(query);
        return PaginatedResponse<ProductModel>(
          items: query.page == 1 ? filtered : const [],
          page: query.page,
          limit: query.limit,
          total: filtered.length,
          hasMore: false,
        );
      }
      rethrow;
    }
  }

  Future<ProductModel> fetchProductDetail(
    String id, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final mem = _productMemoryCache[id];
      if (mem != null && mem.isValid(const Duration(seconds: 60))) {
        return mem.value;
      }
    }
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.productDetail(id),
      );
      final data = JsonHelpers.unwrapData(res.data);
      final productJson = data['product'] is Map<String, dynamic>
          ? data['product'] as Map<String, dynamic>
          : data;
      final product = ProductModel.fromJson(productJson);
      _productMemoryCache[id] = _TimedCacheEntry(product, DateTime.now());
      return product;
    } on ApiException {
      final mem = _productMemoryCache[id];
      if (mem != null) return mem.value;
      if (ApiConfig.allowSampleCatalog) {
        return SampleCatalogData.products.firstWhere(
          (p) => p.id == id,
          orElse: () => SampleCatalogData.products.first,
        );
      }
      rethrow;
    }
  }

  Future<PaginatedResponse<ProductModel>> fetchSellerProducts(
    String sellerId, {
    int page = 1,
  }) async {
    try {
      final res = await _api.get<dynamic>(
        ApiEndpoints.creatorProducts(sellerId),
        queryParameters: {'page': page, 'limit': ApiConfig.defaultPageSize},
      );
      return PaginatedResponse<ProductModel>.fromJson(
        res.data,
        ProductModel.fromJson,
        requestedPage: page,
      );
    } on ApiException {
      if (ApiConfig.allowSampleCatalog) {
        final matching = SampleCatalogData.products
            .where((p) => p.seller?.id == sellerId)
            .toList();
        return PaginatedResponse<ProductModel>(
          items: matching,
          page: 1,
          limit: ApiConfig.defaultPageSize,
          total: matching.length,
          hasMore: false,
        );
      }
      rethrow;
    }
  }

  Future<List<String>> fetchSearchSuggestions(
    String query, {
    CancelToken? cancelToken,
  }) async {
    try {
      final res = await _api.get<dynamic>(
        ApiEndpoints.searchSuggestions,
        queryParameters: {'q': query.trim()},
        cancelToken: cancelToken,
      );
      final data = res.data;
      if (data is List) {
        return data.map((e) => e.toString()).toList();
      }
      final map = JsonHelpers.unwrapData(data);
      return JsonHelpers.stringList(map, ['suggestions', 'items']);
    } on ApiException catch (e) {
      if (ApiConfig.allowSampleCatalog && e.kind != ApiErrorKind.cancelled) {
        final q = query.trim().toLowerCase();
        return SampleCatalogData.products
            .map((p) => p.title)
            .where((t) => t.toLowerCase().contains(q))
            .take(5)
            .toList();
      }
      rethrow;
    }
  }

  Future<void> reportProduct({
    required String productId,
    required String reason,
    String? details,
  }) async {
    await _api.post<void>(
      ApiEndpoints.reportProduct(productId),
      data: {
        'reason': reason,
        if (details != null && details.isNotEmpty) 'details': details,
      },
    );
  }

  /// Backend-authoritative daily free posting allowance & fee check.
  Future<PostingAllowance> fetchPostingAllowance() async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.postingAllowance,
    );
    return PostingAllowance.fromJson(res.data ?? const {});
  }

  /// Compresses and uploads product images with real byte-level progress.
  Future<List<String>> uploadProductImages(
    List<File> files, {
    void Function(double progress)? onProgress,
  }) async {
    final multipartFiles = await Future.wait(
      files.map(
        (f) => LocalMediaHelper.toMultipartFile(
          f,
          imageService: _imageService,
          isImage: true,
          fallbackName: 'product.jpg',
        ),
      ),
    );

    final formData = FormData.fromMap({'images': multipartFiles});
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.uploadImages,
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
      onSendProgress: (sent, total) {
        if (total > 0 && onProgress != null) {
          onProgress((sent / total).clamp(0.0, 1.0));
        }
      },
    );

    final data = JsonHelpers.unwrapData(res.data);
    return JsonHelpers.stringList(data, ['urls', 'images', 'files']);
  }

  Future<void> removeProductImage({
    required String productId,
    required String imageUrl,
  }) async {
    await _api.delete<void>(
      ApiEndpoints.removeProductImage(productId),
      data: {'imageUrl': imageUrl},
    );
  }

  Future<ProductModel> createProduct({
    required String title,
    required String description,
    required String categoryId,
    required double price,
    required ListingType listingType,
    String? rentPeriod,
    double? securityDeposit,
    String? minimumRentalDuration,
    String? maximumRentalDuration,
    String? rentalTerms,
    String? deliveryOptions,
    String availabilityStatus = 'available',
    required List<String> imageUrls,
    required List<String> sizes,
    required List<String> colors,
    required String condition,
    required String location,
    ProductLocationModel? locationDetails,
    String? brand,
    String? material,
    int? quantity,
    String? targetAudience,
    String? productType,
    String? sellerPhone,
    bool isDraft = false,
    required bool confirmWalletDeduction,
    required String idempotencyKey,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.products,
      idempotencyKey: idempotencyKey,
      data: {
        'title': title.trim(),
        'description': description.trim(),
        'categoryId': categoryId,
        'price': price,
        'listingType': listingType == ListingType.rent ? 'RENT' : 'SALE',
        if (listingType == ListingType.rent) ...{
          'rentPeriod': ?rentPeriod,
          'securityDeposit': ?securityDeposit,
          if (minimumRentalDuration != null &&
              minimumRentalDuration.trim().isNotEmpty)
            'minimumRentalDuration': minimumRentalDuration.trim(),
          if (maximumRentalDuration != null &&
              maximumRentalDuration.trim().isNotEmpty)
            'maximumRentalDuration': maximumRentalDuration.trim(),
          if (rentalTerms != null && rentalTerms.trim().isNotEmpty)
            'rentalTerms': rentalTerms.trim(),
        },
        if (deliveryOptions != null && deliveryOptions.trim().isNotEmpty)
          'deliveryOptions': deliveryOptions.trim(),
        'availabilityStatus': availabilityStatus,
        'images': imageUrls,
        'thumbnailUrl': imageUrls.isNotEmpty ? imageUrls.first : null,
        'sizes': sizes,
        'colors': colors,
        'condition': condition,
        'location': location.trim(),
        if (locationDetails != null) ...{
          'region': locationDetails.region,
          'city': locationDetails.city,
          'locationDetails': locationDetails.toJson(),
        },
        if (brand != null && brand.trim().isNotEmpty) 'brand': brand.trim(),
        if (material != null && material.trim().isNotEmpty)
          'material': material.trim(),
        'quantity': ?quantity,
        if (targetAudience != null && targetAudience.trim().isNotEmpty)
          'targetAudience': targetAudience.trim(),
        if (productType != null && productType.trim().isNotEmpty)
          'productType': productType.trim(),
        if (sellerPhone != null && sellerPhone.trim().isNotEmpty)
          'sellerPhone': sellerPhone.trim(),
        if (isDraft) 'status': 'draft',
        'confirmWalletDeduction': confirmWalletDeduction,
      }..removeWhere((_, v) => v == null),
    );
    final data = JsonHelpers.unwrapData(res.data);
    final productJson = data['product'] is Map<String, dynamic>
        ? data['product'] as Map<String, dynamic>
        : data;
    final product = ProductModel.fromJson(productJson);
    invalidateProductCaches();
    return product;
  }

  Future<ProductModel> updateProduct({
    required String id,
    required Map<String, dynamic> updates,
  }) async {
    final res = await _api.patch<Map<String, dynamic>>(
      ApiEndpoints.productDetail(id),
      data: updates,
    );
    final data = JsonHelpers.unwrapData(res.data);
    final productJson = data['product'] is Map<String, dynamic>
        ? data['product'] as Map<String, dynamic>
        : data;
    final product = ProductModel.fromJson(productJson);
    invalidateProductCaches();
    return product;
  }

  Future<ProductModel> updateProductStatus({
    required String id,
    required ProductStatus status,
  }) async {
    final res = await _api.patch<Map<String, dynamic>>(
      ApiEndpoints.productStatus(id),
      data: {'status': status.value},
    );
    final data = JsonHelpers.unwrapData(res.data);
    final productJson = data['product'] is Map<String, dynamic>
        ? data['product'] as Map<String, dynamic>
        : data;
    final product = ProductModel.fromJson(productJson);
    invalidateProductCaches();
    return product;
  }

  Future<ProductModel> markProductSold(String id) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.markProductSold(id),
    );
    final data = JsonHelpers.unwrapData(res.data);
    final productJson = data['product'] is Map<String, dynamic>
        ? data['product'] as Map<String, dynamic>
        : data;
    final product = ProductModel.fromJson(productJson);
    invalidateProductCaches();
    return product;
  }

  Future<ProductModel> markProductAvailable(String id) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.markProductAvailable(id),
    );
    final data = JsonHelpers.unwrapData(res.data);
    final productJson = data['product'] is Map<String, dynamic>
        ? data['product'] as Map<String, dynamic>
        : data;
    final product = ProductModel.fromJson(productJson);
    invalidateProductCaches();
    return product;
  }

  Future<ProductModel> updateProductQuantity({
    required String id,
    required int quantity,
  }) async {
    final res = await _api.patch<Map<String, dynamic>>(
      ApiEndpoints.productQuantity(id),
      data: {'quantity': quantity},
    );
    final data = JsonHelpers.unwrapData(res.data);
    final productJson = data['product'] is Map<String, dynamic>
        ? data['product'] as Map<String, dynamic>
        : data;
    final product = ProductModel.fromJson(productJson);
    invalidateProductCaches();
    return product;
  }

  Future<void> deleteProduct(String id) async {
    await _api.delete<void>(ApiEndpoints.productDetail(id));
    invalidateProductCaches();
  }

  Future<ProductModel> repostProduct(
    String id, {
    required bool confirmWalletDeduction,
    required String idempotencyKey,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.repostProduct(id),
      idempotencyKey: idempotencyKey,
      data: {'confirmWalletDeduction': confirmWalletDeduction},
    );
    final data = JsonHelpers.unwrapData(res.data);
    final productJson = data['product'] is Map<String, dynamic>
        ? data['product'] as Map<String, dynamic>
        : data;
    final product = ProductModel.fromJson(productJson);
    invalidateProductCaches();
    return product;
  }

  Future<ProductStatsModel?> fetchMyProductsStats() async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.myProductsStats,
      );
      return ProductStatsModel.fromJson(res.data ?? const {});
    } catch (_) {
      return null;
    }
  }

  Future<List<EthiopiaRegionModel>> fetchEthiopianRegions() async {
    try {
      final res = await _api.get<dynamic>(
        ApiEndpoints.locationRegions,
        skipAuth: true,
      );
      final raw = res.data;
      final list = raw is List
          ? raw
          : (JsonHelpers.unwrapData(raw)['regions'] ??
                  JsonHelpers.unwrapData(raw)['items']) as List<dynamic>? ??
              const [];
      final parsed = list
          .whereType<Map<String, dynamic>>()
          .map(EthiopiaRegionModel.fromJson)
          .where((r) => r.name.isNotEmpty)
          .toList();
      return parsed.isNotEmpty ? parsed : EthiopiaRegionModel.ethiopianRegions;
    } catch (_) {
      return EthiopiaRegionModel.ethiopianRegions;
    }
  }

  Future<ProductLocationModel?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.reverseGeocode,
        queryParameters: {'lat': latitude, 'lng': longitude},
        skipAuth: true,
      );
      final data = JsonHelpers.unwrapData(res.data);
      if (data.isEmpty) return null;
      return ProductLocationModel.fromJson({
        ...data,
        'latitude': latitude,
        'longitude': longitude,
      });
    } catch (_) {
      return null;
    }
  }

  Future<void> recordRecentlyViewed(
    ProductModel product, {
    bool isAuthenticated = false,
  }) async {
    await _cache.addRecentlyViewed(product.toJson());
    if (isAuthenticated) {
      try {
        await _api.post<void>(
          ApiEndpoints.recentlyViewed,
          data: {'productId': product.id},
        );
      } catch (_) {}
    }
  }

  Future<List<ProductModel>> fetchRecentlyViewed({
    bool isAuthenticated = false,
  }) async {
    if (isAuthenticated) {
      try {
        final res = await _api.get<dynamic>(ApiEndpoints.recentlyViewed);
        final raw = res.data;
        final list = raw is List
            ? raw
            : (JsonHelpers.unwrapData(raw)['items'] ??
                    JsonHelpers.unwrapData(raw)['products']) as List<dynamic>? ??
                const [];
        if (list.isNotEmpty) {
          return list
              .whereType<Map<String, dynamic>>()
              .map(ProductModel.fromJson)
              .toList();
        }
      } catch (_) {}
    }
    return _cache.getRecentlyViewed().map(ProductModel.fromJson).toList();
  }

  Future<PaginatedResponse<ProductModel>> fetchMyProducts({
    ProductStatus? status,
    int page = 1,
  }) async {
    final res = await _api.get<dynamic>(
      ApiEndpoints.myProducts,
      queryParameters: {
        'page': page,
        'limit': ApiConfig.defaultPageSize,
        if (status != null) 'status': status.value,
      },
    );
    return PaginatedResponse<ProductModel>.fromJson(
      res.data,
      ProductModel.fromJson,
      requestedPage: page,
    );
  }
}

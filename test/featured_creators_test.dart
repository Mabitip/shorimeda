import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiromeda/core/network/api_client.dart';
import 'package:shiromeda/core/network/api_exception.dart';
import 'package:shiromeda/core/services/image_compression_service.dart';
import 'package:shiromeda/core/storage/local_cache_service.dart';
import 'package:shiromeda/core/storage/secure_token_storage.dart';
import 'package:shiromeda/models/banner_model.dart';
import 'package:shiromeda/models/category_model.dart';
import 'package:shiromeda/models/paginated_response.dart';
import 'package:shiromeda/models/product_model.dart';
import 'package:shiromeda/providers/core_providers.dart';
import 'package:shiromeda/providers/discover_provider.dart';
import 'package:shiromeda/repositories/product_repository.dart';

class _StubApiClient extends ApiClient {
  _StubApiClient(this._onGet)
      : super(
          tokenStorage: SecureTokenStorage(),
          onSessionExpired: () {},
        );

  final Future<Response<dynamic>> Function(
    String path,
    Map<String, dynamic>? queryParameters,
  ) _onGet;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool skipAuth = false,
    CancelToken? cancelToken,
  }) async {
    final res = await _onGet(path, queryParameters);
    return Response<T>(
      requestOptions: res.requestOptions,
      data: res.data as T?,
      statusCode: res.statusCode,
    );
  }
}

class _FakeDiscoverProductRepository extends ProductRepository {
  _FakeDiscoverProductRepository({
    required super.apiClient,
    required super.cacheService,
    required super.imageService,
  });

  final List<Map<String, dynamic>> creatorRequests = [];
  bool toggleResult = true;

  @override
  Future<List<CategoryModel>> fetchCategories({
    bool forceRefresh = false,
  }) async =>
      CategoryModel.canonicalCategories;

  @override
  Future<PaginatedResponse<ProductModel>> fetchProducts(
    ProductQuery query, {
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) async {
    return const PaginatedResponse<ProductModel>(
      items: [],
      page: 1,
      limit: 14,
      total: 0,
      hasMore: false,
    );
  }

  @override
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
    creatorRequests.add({
      'listingType': listingType?.value,
      'category': category,
      'occasion': occasion,
      'region': region,
      'location': location,
      'query': query,
      'limit': limit,
    });

    if (listingType == ListingType.rent) {
      return const [
        CreatorSpotlight(
          id: 'dyn-rent-1',
          fullName: 'Dynamic Rent Boutique',
          rating: 4.9,
          isVerified: true,
          productCount: 4,
        ),
      ];
    }
    return const [
      CreatorSpotlight(
        id: 'dyn-all-1',
        fullName: 'Dynamic All Studio',
        rating: 4.8,
        isVerified: true,
        productCount: 7,
      ),
    ];
  }

  @override
  Future<bool?> toggleFollowCreator(String creatorId) async => toggleResult;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('fetchFeaturedCreators returns empty list offline with no hardcoded fallback',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCacheService(prefs);
    final api = _StubApiClient((_, _) async {
      throw const ApiException(
        message: 'Offline',
        kind: ApiErrorKind.network,
      );
    });
    final repo = ProductRepository(
      apiClient: api,
      cacheService: cache,
      imageService: ImageCompressionService(),
    );

    final creators = await repo.fetchFeaturedCreators();
    expect(creators, isEmpty);
  });

  test('fetchFeaturedCreators forwards filters and caches unfiltered backend data',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCacheService(prefs);
    Map<String, dynamic>? capturedParams;
    var failNext = false;

    final api = _StubApiClient((path, qp) async {
      if (failNext) {
        throw const ApiException(
          message: 'Offline',
          kind: ApiErrorKind.network,
        );
      }
      capturedParams = qp;
      return Response<dynamic>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: {
          'creators': [
            {
              'id': 'real-creator-1',
              'fullName': 'Real Backend Boutique',
              'rating': 4.9,
              'isVerified': true,
              'productCount': 3,
              'isFollowing': false,
            },
          ],
        },
      );
    });

    final repo = ProductRepository(
      apiClient: api,
      cacheService: cache,
      imageService: ImageCompressionService(),
    );

    final filtered = await repo.fetchFeaturedCreators(
      listingType: ListingType.rent,
      occasion: 'Weddings',
      limit: 12,
    );
    expect(filtered.single.fullName, 'Real Backend Boutique');
    expect(capturedParams?['listingType'], 'rent');
    expect(capturedParams?['occasion'], 'Weddings');
    expect(capturedParams?['limit'], 12);

    // Unfiltered call caches backend result
    final unfiltered = await repo.fetchFeaturedCreators();
    expect(unfiltered.single.id, 'real-creator-1');

    // Offline fallback uses cached real backend creators (not hardcoded)
    failNext = true;
    final offlineFallback = await repo.fetchFeaturedCreators();
    expect(offlineFallback.single.id, 'real-creator-1');

    // Filtered offline call does not serve stale unfiltered cache
    final filteredOffline =
        await repo.fetchFeaturedCreators(listingType: ListingType.buy);
    expect(filteredOffline, isEmpty);
  });

  test('DiscoverNotifier refreshes creators dynamically when filters change',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCacheService(prefs);
    final api = _StubApiClient((path, _) async {
      return Response<dynamic>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: const {'items': []},
      );
    });
    final fakeRepo = _FakeDiscoverProductRepository(
      apiClient: api,
      cacheService: cache,
      imageService: ImageCompressionService(),
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        productRepositoryProvider.overrideWithValue(fakeRepo),
      ],
    );
    addTearDown(container.dispose);

    container.read(discoverProvider);
    await Future<void>.delayed(Duration.zero);

    var state = container.read(discoverProvider);
    expect(state.creators.single.id, 'dyn-all-1');

    container
        .read(discoverProvider.notifier)
        .applyFilters(listingType: ListingType.rent);
    await Future<void>.delayed(Duration.zero);

    state = container.read(discoverProvider);
    expect(state.creators.single.id, 'dyn-rent-1');
    expect(fakeRepo.creatorRequests.last['listingType'], 'rent');

    await container
        .read(discoverProvider.notifier)
        .toggleFollowCreator('dyn-rent-1');
    state = container.read(discoverProvider);
    expect(state.creators.single.isFollowing, isTrue);
  });
}

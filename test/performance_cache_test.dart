import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiromeda/core/network/api_client.dart';
import 'package:shiromeda/core/services/image_compression_service.dart';
import 'package:shiromeda/core/storage/local_cache_service.dart';
import 'package:shiromeda/core/storage/secure_token_storage.dart';
import 'package:shiromeda/core/theme/shiromeda_theme.dart';
import 'package:shiromeda/models/product_model.dart';
import 'package:shiromeda/repositories/product_repository.dart';
import 'package:shiromeda/widgets/product_card.dart';
import 'package:shiromeda/widgets/tibeb_pattern.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LocalCacheService TTL & invalidation', () {
    test('stores home feed per mode with freshness tracking and TTL expiry',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);

      final payload = {
        'recentProducts': [
          {
            'id': 'p-1',
            'title': 'Royal Habesha Kemis',
            'price': 1500,
            'listingType': 'rent',
            'status': 'active',
          }
        ],
      };

      await cache.cacheHomeFeed(payload, mode: 'rent');

      expect(cache.isHomeFeedFresh(mode: 'rent'), isTrue);
      expect(cache.isHomeFeedFresh(mode: 'buy'), isFalse);
      expect(cache.getCachedHomeFeed(mode: 'rent'), isNotNull);

      // Simulate expired disk entry older than 24h maxAge.
      final staleTimestamp =
          DateTime.now().subtract(const Duration(hours: 25)).toIso8601String();
      await prefs.setString('shiromeda_home_cache_v1_rent_at', staleTimestamp);

      expect(cache.isHomeFeedFresh(mode: 'rent'), isFalse);
      expect(cache.getCachedHomeFeed(mode: 'rent'), isNull);
    });

    test('clearHomeCaches clears all mode caches and timestamps', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);

      await cache.cacheHomeFeed({'recentProducts': []}, mode: 'rent');
      await cache.cacheHomeFeed({'recentProducts': []}, mode: 'buy');
      expect(cache.getCachedHomeFeed(mode: 'rent'), isNotNull);
      expect(cache.getCachedHomeFeed(mode: 'buy'), isNotNull);

      await cache.clearHomeCaches();

      expect(cache.getCachedHomeFeed(mode: 'rent'), isNull);
      expect(cache.getCachedHomeFeed(mode: 'buy'), isNull);
      expect(cache.isHomeFeedFresh(mode: 'rent'), isFalse);
      expect(cache.isHomeFeedFresh(mode: 'buy'), isFalse);
    });

    test('caches categories and respects TTL expiration', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);

      await cache.cacheCategories([
        {'id': 'kemis', 'name': 'Habesha Kemis'},
      ]);

      final cached = cache.getCachedCategories();
      expect(cached, isNotNull);
      expect(cached!.length, 1);

      final staleTimestamp =
          DateTime.now().subtract(const Duration(hours: 30)).toIso8601String();
      await prefs.setString('shiromeda_categories_v1_at', staleTimestamp);

      expect(cache.getCachedCategories(), isNull);
    });
  });

  group('ProductRepository cold-start hydration vs network freshness', () {
    test('cold-start disk hydration provides instant feed without marking network-fresh',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cache = LocalCacheService(prefs);
      await cache.cacheHomeFeed({
        'recentProducts': [
          {
            'id': 'p-cached',
            'title': 'Shewa Kemis',
            'price': 2200,
            'listingType': 'buy',
            'status': 'active',
          }
        ],
      }, mode: 'buy');

      final api = ApiClient(
        tokenStorage: SecureTokenStorage(),
        onSessionExpired: () {},
      );
      final repo = ProductRepository(
        apiClient: api,
        cacheService: cache,
        imageService: ImageCompressionService(),
      );

      final hydrated = repo.getCachedHomeFeed(listingType: ListingType.buy);
      expect(hydrated, isNotNull);
      expect(hydrated!.recentProducts.first.title, 'Shewa Kemis');

      // Because this came from cold disk cache rather than a fresh network fetch,
      // isHomeFeedFresh must remain false so HomeNotifier still triggers background sync.
      expect(repo.isHomeFeedFresh(ListingType.buy), isFalse);

      repo.invalidateProductCaches();
      expect(repo.getCachedHomeFeed(listingType: ListingType.buy), isNull);
    });
  });

  group('UI Rendering Performance Widgets', () {
    testWidgets('TibebPattern and ProductCard render cleanly in Light and Dark themes',
        (tester) async {
      final product = ProductModel.fromJson(const {
        'id': 'perf-1',
        'title': 'Handwoven Gondar Kemis',
        'price': 1800,
        'listingType': 'rent',
        'rentPeriod': 'day',
        'location': 'Addis Ababa',
        'status': 'active',
      });

      for (final theme in [ShiromedaTheme.light, ShiromedaTheme.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: SizedBox(
                width: 240,
                height: 360,
                child: TibebCulturalBackground(
                  child: Center(
                    child: SizedBox(
                      width: 175,
                      height: 270,
                      child: ProductCard(
                        product: product,
                        isWishlisted: true,
                        onTap: () {},
                        onWishlistTap: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        expect(find.text('Handwoven Gondar Kemis'), findsOneWidget);
        expect(find.text('Rent'), findsOneWidget);
      }
    });
  });
}

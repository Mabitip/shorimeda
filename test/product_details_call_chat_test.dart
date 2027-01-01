import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiromeda/core/network/api_client.dart';
import 'package:shiromeda/core/services/image_compression_service.dart';
import 'package:shiromeda/core/storage/local_cache_service.dart';
import 'package:shiromeda/core/storage/secure_token_storage.dart';
import 'package:shiromeda/core/theme/shiromeda_colors.dart';
import 'package:shiromeda/core/theme/shiromeda_theme.dart';
import 'package:shiromeda/features/products/screens/product_details_screen.dart';
import 'package:shiromeda/features/profile/vendor_storefront_screen.dart';
import 'package:shiromeda/models/paginated_response.dart';
import 'package:shiromeda/models/product_model.dart';
import 'package:shiromeda/providers/auth_provider.dart';
import 'package:shiromeda/providers/core_providers.dart';
import 'package:shiromeda/repositories/product_repository.dart';

class _GuestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(status: AuthStatus.unauthenticated);
}

class _StubProductRepo extends ProductRepository {
  _StubProductRepo({
    required super.apiClient,
    required super.cacheService,
    required super.imageService,
    required this.product,
  });

  final ProductModel product;

  @override
  Future<ProductModel> fetchProductDetail(
    String id, {
    bool forceRefresh = false,
  }) async =>
      product;

  @override
  Future<PaginatedResponse<ProductModel>> fetchSellerProducts(
    String sellerId, {
    int page = 1,
  }) async =>
      const PaginatedResponse<ProductModel>(
        items: [],
        page: 1,
        limit: 14,
        total: 0,
        hasMore: false,
      );

  @override
  Future<PaginatedResponse<ProductModel>> fetchProducts(
    ProductQuery query, {
    CancelToken? cancelToken,
    bool forceRefresh = false,
  }) async =>
      const PaginatedResponse<ProductModel>(
        items: [],
        page: 1,
        limit: 14,
        total: 0,
        hasMore: false,
      );

  @override
  Future<void> recordRecentlyViewed(
    ProductModel product, {
    bool isAuthenticated = false,
  }) async {}
}

void main() {
  const sampleProduct = ProductModel(
    id: 'prod-1',
    title: 'Handwoven Raya Habesha Kemis',
    description: 'Traditional handwoven cotton dress with emerald tibeb.',
    price: 1500,
    listingType: ListingType.rent,
    rentPeriod: 'day',
    category: 'Habesha Kemis',
    location: 'Addis Ababa',
    rating: 4.9,
    reviewCount: 42,
    seller: ProductSeller(
      id: 'seller-1',
      fullName: 'Hanna Tadesse',
      phone: '+251911234567',
      isVerified: true,
    ),
  );

  testWidgets(
      'ProductDetailsScreen renders green Call & Chat buttons and requires login for guests',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = _StubProductRepo(
      apiClient: ApiClient(
        tokenStorage: SecureTokenStorage(),
        onSessionExpired: () {},
      ),
      cacheService: LocalCacheService(prefs),
      imageService: ImageCompressionService(),
      product: sampleProduct,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          productRepositoryProvider.overrideWithValue(repo),
          authProvider.overrideWith(_GuestAuthNotifier.new),
        ],
        child: MaterialApp(
          theme: ShiromedaTheme.light,
          home: const ProductDetailsScreen(
            productId: 'prod-1',
            initialProduct: sampleProduct,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Call'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Request Rental'), findsOneWidget);
    expect(find.text('Call Seller'), findsNothing);

    // Verify Call and Chat buttons use green background
    final callButton = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Call'),
        matching: find.byType(ElevatedButton),
      ),
    );
    final chatButton = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Chat'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(
      callButton.style?.backgroundColor?.resolve({}),
      ShiromedaColors.deepGreen,
    );
    expect(
      chatButton.style?.backgroundColor?.resolve({}),
      ShiromedaColors.deepGreen,
    );

    // Guest tapping Call must open login prompt
    await tester.tap(find.text('Call'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in for Call Seller'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Guest tapping seller card phone icon must also open login prompt
    final sellerCallIcon = find.byIcon(Icons.call_rounded);
    await tester.ensureVisible(sellerCallIcon);
    await tester.pumpAndSettle();
    await tester.tap(sellerCallIcon);
    await tester.pumpAndSettle();
    expect(find.text('Sign in for Call Seller'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Guest tapping Chat must open login prompt
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in for Message Vendor'), findsOneWidget);
  });

  testWidgets(
      'VendorStorefrontScreen requires login for guests tapping Message Vendor',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = _StubProductRepo(
      apiClient: ApiClient(
        tokenStorage: SecureTokenStorage(),
        onSessionExpired: () {},
      ),
      cacheService: LocalCacheService(prefs),
      imageService: ImageCompressionService(),
      product: sampleProduct,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          productRepositoryProvider.overrideWithValue(repo),
          authProvider.overrideWith(_GuestAuthNotifier.new),
        ],
        child: MaterialApp(
          theme: ShiromedaTheme.light,
          home: const VendorStorefrontScreen(
            sellerId: 'seller-1',
            initialSeller: ProductSeller(
              id: 'seller-1',
              fullName: 'Hanna Tadesse',
              phone: '+251911234567',
              isVerified: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Message Vendor'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in for Message Vendor'), findsOneWidget);
  });
}

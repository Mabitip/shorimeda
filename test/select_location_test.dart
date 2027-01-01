import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiromeda/core/network/api_client.dart';
import 'package:shiromeda/core/services/image_compression_service.dart';
import 'package:shiromeda/core/services/location_service.dart';
import 'package:shiromeda/core/storage/local_cache_service.dart';
import 'package:shiromeda/core/storage/secure_token_storage.dart';
import 'package:shiromeda/core/theme/shiromeda_theme.dart';
import 'package:shiromeda/features/products/models/product_location_model.dart';
import 'package:shiromeda/features/products/screens/product_location_screen.dart';
import 'package:shiromeda/providers/core_providers.dart';
import 'package:shiromeda/repositories/product_repository.dart';
import 'package:shiromeda/widgets/select_location_sheet.dart';

class _FakeLocationDetectionService extends LocationDetectionService {
  _FakeLocationDetectionService(super.productRepository, this.result);

  final LocationDetectionResult result;
  int calls = 0;

  @override
  Future<LocationDetectionResult> detectCurrentPlace() async {
    calls += 1;
    return result;
  }
}

class _StubProductRepo extends ProductRepository {
  _StubProductRepo({
    required super.apiClient,
    required super.cacheService,
    required super.imageService,
  });

  @override
  Future<List<EthiopiaRegionModel>> fetchEthiopianRegions() async =>
      EthiopiaRegionModel.ethiopianRegions;
}

void main() {
  testWidgets(
      'SelectLocationSheet auto-detects user exact place on open and allows selecting it',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = _StubProductRepo(
      apiClient: ApiClient(
        tokenStorage: SecureTokenStorage(),
        onSessionExpired: () {},
      ),
      cacheService: LocalCacheService(prefs),
      imageService: ImageCompressionService(),
    );
    final fakeLocation = _FakeLocationDetectionService(
      repo,
      const LocationDetectionResult(
        status: LocationDetectionStatus.success,
        latitude: 8.995,
        longitude: 38.785,
        location: ProductLocationModel(
          region: 'Addis Ababa',
          city: 'Addis Ababa',
          subCity: 'Bole Medhanialem',
          latitude: 8.995,
          longitude: 38.785,
        ),
      ),
    );

    String? selectedPlace;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          productRepositoryProvider.overrideWithValue(repo),
          locationDetectionServiceProvider.overrideWithValue(fakeLocation),
        ],
        child: MaterialApp(
          theme: ShiromedaTheme.light,
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  selectedPlace = await showSelectLocationSheet(
                    ctx,
                    currentLocation: 'Addis Ababa',
                  );
                },
                child: const Text('Open Select Location'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Select Location'));
    await tester.pumpAndSettle();

    expect(fakeLocation.calls, 1);
    expect(find.text('Select Location'), findsOneWidget);
    expect(find.text('Detected Current Place'), findsOneWidget);
    expect(find.text('Addis Ababa, Bole Medhanialem'), findsOneWidget);

    await tester.tap(find.text('Use'));
    await tester.pumpAndSettle();
    expect(selectedPlace, 'Addis Ababa, Bole Medhanialem');
  });

  testWidgets(
      'ProductLocationScreen auto-detects exact place on open when initialLocation is null',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = _StubProductRepo(
      apiClient: ApiClient(
        tokenStorage: SecureTokenStorage(),
        onSessionExpired: () {},
      ),
      cacheService: LocalCacheService(prefs),
      imageService: ImageCompressionService(),
    );
    final fakeLocation = _FakeLocationDetectionService(
      repo,
      const LocationDetectionResult(
        status: LocationDetectionStatus.success,
        latitude: 9.064,
        longitude: 38.761,
        location: ProductLocationModel(
          region: 'Addis Ababa',
          city: 'Addis Ababa',
          subCity: 'Shiromeda',
          latitude: 9.064,
          longitude: 38.761,
        ),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          productRepositoryProvider.overrideWithValue(repo),
          locationDetectionServiceProvider.overrideWithValue(fakeLocation),
        ],
        child: MaterialApp(
          theme: ShiromedaTheme.light,
          home: const ProductLocationScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(fakeLocation.calls, 1);
    expect(
      find.textContaining('Detected: Addis Ababa, Shiromeda, Ethiopia'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Addis Ababa, Shiromeda, Ethiopia'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Addis Ababa, Shiromeda, Ethiopia'), findsOneWidget);
  });
}

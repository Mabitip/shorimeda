import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/storage/local_cache_service.dart';
import '../core/utils/json_helpers.dart';
import '../models/advertisement_model.dart';

class AdvertisementRepository {
  AdvertisementRepository(this._api, [this._cache]);

  final ApiClient _api;
  final LocalCacheService? _cache;

  ActiveAdsResponse? getCachedAds({
    String? placement,
    String? audience,
    String? category,
  }) {
    final key = '${placement ?? 'all'}_${audience ?? 'all'}_${category ?? 'all'}';
    final cached = _cache?.getCachedAds(key);
    if (cached == null) return null;
    final rawItems = (cached['items'] as List?) ?? const [];
    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map(AdvertisementModel.fromJson)
        .toList();
    final rotation = JsonHelpers.integer(cached, ['rotationIntervalSeconds'], 5);
    return ActiveAdsResponse(items: items, rotationIntervalSeconds: rotation.clamp(2, 30));
  }

  Future<ActiveAdsResponse> fetchActiveAds({
    String? placement,
    String? audience,
    String? location,
    String? category,
    int limit = 6,
  }) async {
    final key = '${placement ?? 'all'}_${audience ?? 'all'}_${category ?? 'all'}';
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.activeAdvertisements,
        queryParameters: {
          if (placement != null && placement.isNotEmpty) 'placement': placement,
          if (audience != null && audience.isNotEmpty) 'audience': audience,
          if (location != null && location.isNotEmpty) 'location': location,
          if (category != null && category.isNotEmpty) 'category': category,
          'limit': limit,
        },
      );

      final data = JsonHelpers.unwrapData(res.data);
      if (data.isNotEmpty) {
        await _cache?.cacheAds(key, data);
      }
      final rawItems = (data['items'] as List?) ?? const [];
      final items = rawItems
          .whereType<Map<String, dynamic>>()
          .map(AdvertisementModel.fromJson)
          .toList();
      final rotation = JsonHelpers.integer(
        data,
        ['rotationIntervalSeconds'],
        5,
      );

      return ActiveAdsResponse(
        items: items,
        rotationIntervalSeconds: rotation.clamp(2, 30),
      );
    } catch (_) {
      return getCachedAds(placement: placement, audience: audience, category: category) ??
          const ActiveAdsResponse(items: []);
    }
  }

  Future<void> recordImpression({
    required String advertisementId,
    required String sessionId,
    required String placement,
  }) async {
    try {
      await _api.post<Map<String, dynamic>>(
        ApiEndpoints.advertisementImpression(advertisementId),
        data: {
          'sessionId': sessionId,
          'placement': placement,
        },
      );
    } catch (_) {
      // Never block UI if impression beacon fails temporarily
    }
  }

  Future<String?> recordClick({
    required String advertisementId,
    required String sessionId,
    required String placement,
  }) async {
    try {
      final res = await _api.post<Map<String, dynamic>>(
        ApiEndpoints.advertisementClick(advertisementId),
        data: {
          'sessionId': sessionId,
          'placement': placement,
        },
      );
      final data = JsonHelpers.unwrapData(res.data);
      return JsonHelpers.strOrNull(data, ['destinationUrl']);
    } catch (_) {
      return null;
    }
  }
}

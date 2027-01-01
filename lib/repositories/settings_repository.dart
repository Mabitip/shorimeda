import 'package:dio/dio.dart';
import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/storage/local_cache_service.dart';
import '../core/utils/json_helpers.dart';
import '../features/settings/models/settings_models.dart';

class SettingsRepository {
  SettingsRepository(this._api, this._cache);

  final ApiClient _api;
  final LocalCacheService _cache;

  GuestPreferencesModel getGuestPreferences() {
    final raw = _cache.getGuestPreferences();
    if (raw == null) return const GuestPreferencesModel();
    return GuestPreferencesModel.fromJson(raw);
  }

  Future<void> saveGuestPreferences(GuestPreferencesModel prefs) =>
      _cache.saveGuestPreferences(prefs.toJson());

  UserSettingsModel getCachedSettings() {
    final raw = _cache.getCachedSettings();
    if (raw == null) return const UserSettingsModel();
    return UserSettingsModel.fromJson(raw);
  }

  Future<UserSettingsModel> fetchSettings() async {
    final results = await Future.wait([
      _api.get<Map<String, dynamic>>(ApiEndpoints.userSettings),
      _api
          .get<Map<String, dynamic>>(ApiEndpoints.notificationPreferences)
          .catchError((_) => Response<Map<String, dynamic>>(
                requestOptions: RequestOptions(path: ApiEndpoints.notificationPreferences),
                data: const {},
              )),
    ]);
    final merged = <String, dynamic>{
      ...JsonHelpers.unwrapData(results[0].data),
      ...JsonHelpers.unwrapData(results[1].data),
    };
    final settings = UserSettingsModel.fromJson(merged);
    await _cache.cacheSettings(settings.toJson());
    return settings;
  }

  Future<UserSettingsModel> updateSettings(UserSettingsModel settings) async {
    await _cache.cacheSettings(settings.toJson());
    final res = await _api.patch<Map<String, dynamic>>(
      ApiEndpoints.userSettings,
      data: settings.toJson(),
    );
    final prefRes = await _api
        .patch<Map<String, dynamic>>(
          ApiEndpoints.notificationPreferences,
          data: settings.toNotificationPrefsPayload(),
        )
        .catchError((_) => res);
    final merged = <String, dynamic>{
      ...settings.toJson(),
      ...JsonHelpers.unwrapData(res.data),
      ...JsonHelpers.unwrapData(prefRes.data),
    };
    final updated = UserSettingsModel.fromJson(merged);
    await _cache.cacheSettings(updated.toJson());
    return updated;
  }

  Future<List<ActiveSessionModel>> fetchActiveSessions() async {
    try {
      final res = await _api.get<dynamic>(ApiEndpoints.activeSessions);
      final raw = res.data;
      final list = raw is List
          ? raw
          : (JsonHelpers.unwrapData(raw)['sessions'] ??
                  JsonHelpers.unwrapData(raw)['items']) as List<dynamic>? ??
              const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(ActiveSessionModel.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> revokeSession(String sessionId) async {
    await _api.delete<void>(ApiEndpoints.revokeSession(sessionId));
  }
}

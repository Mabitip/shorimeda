import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Non-sensitive local cache for UI preferences, recent searches,
/// offline product drafts, recently viewed items, and cached profile/wallet snapshots.
/// Never used for auth tokens or client-side financial/limit enforcement.
class LocalCacheService {
  LocalCacheService(this._prefs);

  final SharedPreferences _prefs;

  static const _languageKey = 'shiromeda_language';
  static const _themeModeKey = 'shiromeda_theme_mode';
  static const _onboardingSeenKey = 'shiromeda_onboarding_seen';
  static const _selectedCityKey = 'shiromeda_selected_city';
  static const _recentSearchesKey = 'shiromeda_recent_searches';
  static const _productDraftKey = 'shiromeda_product_draft';
  static const _homeCacheKey = 'shiromeda_home_cache_v1';
  static const _rememberMeKey = 'shiromeda_remember_me';
  static const _rememberedIdentifierKey = 'shiromeda_remembered_identifier';
  static const _cachedUserKey = 'shiromeda_cached_user_v1';
  static const _cachedUserAtKey = 'shiromeda_cached_user_at_v1';
  static const _cachedWalletKey = 'shiromeda_cached_wallet_v1';
  static const _cachedWalletAtKey = 'shiromeda_cached_wallet_at_v1';
  static const _recentlyViewedKey = 'shiromeda_recently_viewed_v1';
  static const _settingsCacheKey = 'shiromeda_user_settings_v1';
  static const _guestPrefsKey = 'shiromeda_guest_prefs_v1';
  static const _notifPermissionPromptedKey = 'shiromeda_notif_perm_prompted_v1';

  String? getLanguageCode() => _prefs.getString(_languageKey);
  Future<void> setLanguageCode(String code) =>
      _prefs.setString(_languageKey, code);

  String getThemeMode() => _prefs.getString(_themeModeKey) ?? 'light';
  Future<void> setThemeMode(String mode) =>
      _prefs.setString(_themeModeKey, mode);

  bool getOnboardingSeen() => _prefs.getBool(_onboardingSeenKey) ?? false;
  Future<void> setOnboardingSeen(bool seen) =>
      _prefs.setBool(_onboardingSeenKey, seen);

  bool getRememberMe() => _prefs.getBool(_rememberMeKey) ?? true;
  Future<void> setRememberMe(bool remember) =>
      _prefs.setBool(_rememberMeKey, remember);

  String? getRememberedIdentifier() =>
      _prefs.getString(_rememberedIdentifierKey);
  Future<void> setRememberedIdentifier(String? identifier) {
    if (identifier == null || identifier.trim().isEmpty) {
      return _prefs.remove(_rememberedIdentifierKey);
    }
    return _prefs.setString(_rememberedIdentifierKey, identifier.trim());
  }

  String getSelectedCity() =>
      _prefs.getString(_selectedCityKey) ?? 'Addis Ababa';
  Future<void> setSelectedCity(String city) =>
      _prefs.setString(_selectedCityKey, city);

  List<String> getRecentSearches() =>
      _prefs.getStringList(_recentSearchesKey) ?? const [];

  Future<void> addRecentSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final current = List<String>.from(getRecentSearches())
      ..removeWhere((item) => item.toLowerCase() == trimmed.toLowerCase())
      ..insert(0, trimmed);
    if (current.length > 10) {
      current.removeRange(10, current.length);
    }
    await _prefs.setStringList(_recentSearchesKey, current);
  }

  Future<void> clearRecentSearches() => _prefs.remove(_recentSearchesKey);

  Map<String, dynamic>? getProductDraft() {
    final raw = _prefs.getString(_productDraftKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveProductDraft(Map<String, dynamic> draft) =>
      _prefs.setString(_productDraftKey, jsonEncode(draft));

  Future<void> clearProductDraft() => _prefs.remove(_productDraftKey);

  Map<String, dynamic>? getCachedHomeFeed({
    String mode = 'all',
    Duration maxAge = const Duration(hours: 24),
  }) {
    final tsIso = _prefs.getString('${_homeCacheKey}_${mode}_at');
    if (tsIso != null) {
      final ts = DateTime.tryParse(tsIso);
      if (ts != null && DateTime.now().difference(ts) > maxAge) {
        return null;
      }
    }
    final raw = _prefs.getString('${_homeCacheKey}_$mode') ??
        _prefs.getString(_homeCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  bool isHomeFeedFresh({
    String mode = 'all',
    Duration maxAge = const Duration(seconds: 45),
  }) {
    final tsIso = _prefs.getString('${_homeCacheKey}_${mode}_at');
    if (tsIso == null) return false;
    final ts = DateTime.tryParse(tsIso);
    if (ts == null) return false;
    return DateTime.now().difference(ts) <= maxAge;
  }

  Future<void> cacheHomeFeed(
    Map<String, dynamic> payload, {
    String mode = 'all',
  }) async {
    await Future.wait([
      _prefs.setString('${_homeCacheKey}_$mode', jsonEncode(payload)),
      _prefs.setString(
        '${_homeCacheKey}_${mode}_at',
        DateTime.now().toIso8601String(),
      ),
    ]);
  }

  Future<void> clearHomeCaches() async {
    await Future.wait([
      for (final mode in ['all', 'rent', 'buy']) ...[
        _prefs.remove('${_homeCacheKey}_$mode'),
        _prefs.remove('${_homeCacheKey}_${mode}_at'),
      ],
    ]);
  }

  // Non-sensitive profile snapshot for offline resilience
  Map<String, dynamic>? getCachedUser() {
    final raw = _prefs.getString(_cachedUserKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  DateTime? getCachedUserUpdatedAt() {
    final iso = _prefs.getString(_cachedUserAtKey);
    return iso == null ? null : DateTime.tryParse(iso);
  }

  Future<void> cacheUser(Map<String, dynamic> userJson) async {
    await Future.wait([
      _prefs.setString(_cachedUserKey, jsonEncode(userJson)),
      _prefs.setString(_cachedUserAtKey, DateTime.now().toIso8601String()),
    ]);
  }

  Future<void> clearCachedUser() async {
    await Future.wait([
      _prefs.remove(_cachedUserKey),
      _prefs.remove(_cachedUserAtKey),
    ]);
  }

  // Wallet snapshot with last-updated timestamp (display only, never authorizes spending)
  Map<String, dynamic>? getCachedWalletSummary() {
    final raw = _prefs.getString(_cachedWalletKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  DateTime? getCachedWalletUpdatedAt() {
    final iso = _prefs.getString(_cachedWalletAtKey);
    return iso == null ? null : DateTime.tryParse(iso);
  }

  Future<void> cacheWalletSummary(Map<String, dynamic> walletJson) async {
    await Future.wait([
      _prefs.setString(_cachedWalletKey, jsonEncode(walletJson)),
      _prefs.setString(_cachedWalletAtKey, DateTime.now().toIso8601String()),
    ]);
  }

  Future<void> clearCachedWallet() async {
    await Future.wait([
      _prefs.remove(_cachedWalletKey),
      _prefs.remove(_cachedWalletAtKey),
    ]);
  }

  // Recently viewed products
  List<Map<String, dynamic>> getRecentlyViewed() {
    final raw = _prefs.getString(_recentlyViewedKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return const [];
  }

  Future<void> addRecentlyViewed(Map<String, dynamic> productJson) async {
    final id = (productJson['id'] ?? productJson['_id'] ?? '').toString();
    if (id.isEmpty) return;
    final list = List<Map<String, dynamic>>.from(getRecentlyViewed())
      ..removeWhere((item) => (item['id'] ?? item['_id']).toString() == id)
      ..insert(0, productJson);
    if (list.length > 20) {
      list.removeRange(20, list.length);
    }
    await _prefs.setString(_recentlyViewedKey, jsonEncode(list));
  }

  Future<void> clearRecentlyViewed() => _prefs.remove(_recentlyViewedKey);

  Map<String, dynamic>? getCachedSettings() {
    final raw = _prefs.getString(_settingsCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheSettings(Map<String, dynamic> settingsJson) =>
      _prefs.setString(_settingsCacheKey, jsonEncode(settingsJson));

  Map<String, dynamic>? getGuestPreferences() {
    final raw = _prefs.getString(_guestPrefsKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveGuestPreferences(Map<String, dynamic> prefsJson) =>
      _prefs.setString(_guestPrefsKey, jsonEncode(prefsJson));

  List<Map<String, dynamic>> getPendingChatMessages(String conversationId) {
    final raw = _prefs.getString('shiromeda_chat_queue_$conversationId');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List
          ? decoded.whereType<Map<String, dynamic>>().toList()
          : const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePendingChatMessages(
    String conversationId,
    List<Map<String, dynamic>> items,
  ) {
    final key = 'shiromeda_chat_queue_$conversationId';
    if (items.isEmpty) return _prefs.remove(key);
    return _prefs.setString(key, jsonEncode(items));
  }

  List<Map<String, dynamic>>? getCachedCategories({
    Duration maxAge = const Duration(hours: 24),
  }) {
    final tsIso = _prefs.getString('shiromeda_categories_v1_at');
    if (tsIso != null) {
      final ts = DateTime.tryParse(tsIso);
      if (ts != null && DateTime.now().difference(ts) > maxAge) {
        return null;
      }
    }
    final raw = _prefs.getString('shiromeda_categories_v1');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is List
          ? decoded.whereType<Map<String, dynamic>>().toList()
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheCategories(List<dynamic> items) async {
    await Future.wait([
      _prefs.setString('shiromeda_categories_v1', jsonEncode(items)),
      _prefs.setString(
        'shiromeda_categories_v1_at',
        DateTime.now().toIso8601String(),
      ),
    ]);
  }

  List<Map<String, dynamic>>? getCachedFeaturedCreators() {
    final raw = _prefs.getString('shiromeda_featured_creators_v1');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is List
          ? decoded.whereType<Map<String, dynamic>>().toList()
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheFeaturedCreators(List<dynamic> items) =>
      _prefs.setString('shiromeda_featured_creators_v1', jsonEncode(items));

  Map<String, dynamic>? getCachedAds(String key) {
    final raw = _prefs.getString('shiromeda_ads_$key');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheAds(String key, Map<String, dynamic> payload) =>
      _prefs.setString('shiromeda_ads_$key', jsonEncode(payload));

  bool getNotificationPermissionPrompted() =>
      _prefs.getBool(_notifPermissionPromptedKey) ?? false;

  Future<void> setNotificationPermissionPrompted(bool prompted) =>
      _prefs.setBool(_notifPermissionPromptedKey, prompted);

  Future<void> clearSessionCaches() async {
    await Future.wait([
      clearCachedUser(),
      clearCachedWallet(),
      _prefs.remove(_settingsCacheKey),
    ]);
  }
}

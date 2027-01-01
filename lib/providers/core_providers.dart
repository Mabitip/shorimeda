import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/network/api_client.dart';
import '../core/services/google_auth_service.dart';
import '../core/services/image_compression_service.dart';
import '../core/services/location_service.dart';
import '../core/services/push_notification_service.dart';
import '../core/storage/local_cache_service.dart';
import '../core/storage/secure_token_storage.dart';
import '../repositories/auth_repository.dart';
import '../repositories/chat_repository.dart';
import '../repositories/notification_repository.dart';
import '../repositories/order_repository.dart';
import '../repositories/product_repository.dart';
import '../repositories/settings_repository.dart';
import '../repositories/support_repository.dart';
import '../repositories/wallet_repository.dart';
import '../repositories/wishlist_repository.dart';

/// Overridden in main.dart after SharedPreferences.getInstance().
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

final localCacheServiceProvider = Provider<LocalCacheService>((ref) {
  return LocalCacheService(ref.watch(sharedPreferencesProvider));
});

final secureTokenStorageProvider = Provider<SecureTokenStorage>((ref) {
  return SecureTokenStorage();
});

final imageCompressionServiceProvider =
    Provider<ImageCompressionService>((ref) {
  return ImageCompressionService();
});

final pushNotificationServiceProvider =
    Provider<PushNotificationService>((ref) {
  return PushNotificationService();
});

final googleAuthServiceProvider = Provider<GoogleAuthService>((ref) {
  return GoogleAuthService();
});

/// Incremented whenever the API interceptor detects an unrecoverable 401.
final sessionExpiredTickProvider = NotifierProvider<SessionExpiredTick, int>(
  SessionExpiredTick.new,
);

class SessionExpiredTick extends Notifier<int> {
  @override
  int build() => 0;

  void trigger() => state++;
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStorage = ref.watch(secureTokenStorageProvider);
  return ApiClient(
    tokenStorage: tokenStorage,
    onSessionExpired: () {
      ref.read(sessionExpiredTickProvider.notifier).trigger();
    },
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    apiClient: ref.watch(apiClientProvider),
    tokenStorage: ref.watch(secureTokenStorageProvider),
    imageService: ref.watch(imageCompressionServiceProvider),
    cache: ref.watch(localCacheServiceProvider),
  );
});

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepository(
    apiClient: ref.watch(apiClientProvider),
    cacheService: ref.watch(localCacheServiceProvider),
    imageService: ref.watch(imageCompressionServiceProvider),
  );
});

final locationDetectionServiceProvider = Provider<LocationDetectionService>((ref) {
  return LocationDetectionService(ref.watch(productRepositoryProvider));
});

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  return WalletRepository(
    ref.watch(apiClientProvider),
    ref.watch(localCacheServiceProvider),
    imageService: ref.watch(imageCompressionServiceProvider),
  );
});

final wishlistRepositoryProvider = Provider<WishlistRepository>((ref) {
  return WishlistRepository(ref.watch(apiClientProvider));
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(ref.watch(apiClientProvider));
});

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  return OrderRepository(ref.watch(apiClientProvider));
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(
    ref.watch(apiClientProvider),
    ref.watch(localCacheServiceProvider),
  );
});

final supportRepositoryProvider = Provider<SupportRepository>((ref) {
  return SupportRepository(ref.watch(apiClientProvider));
});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(
    apiClient: ref.watch(apiClientProvider),
    imageService: ref.watch(imageCompressionServiceProvider),
    cacheService: ref.watch(localCacheServiceProvider),
  );
});

import 'package:flutter/foundation.dart';

/// Centralized environment & API configuration.
/// Override at build/run time via:
/// `flutter run --dart-define=API_BASE_URL=https://shiromeda-api.vercel.app`
/// or `--dart-define=USE_LOCAL_API=true` for local port 3000 dev server.
abstract final class ApiConfig {
  static const String _envBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static const bool _useLocalApi = bool.fromEnvironment(
    'USE_LOCAL_API',
    defaultValue: false,
  );

  /// Production Next.js + Neon PostgreSQL backend hosted on Vercel.
  static const String productionBaseUrl = 'https://shiromeda-api.vercel.app';

  /// Resolves the backend API base URL.
  /// Defaults to the live Vercel deployment (`https://shiromeda-api.vercel.app`)
  /// unless overridden via `API_BASE_URL` or `USE_LOCAL_API=true` in debug mode.
  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    if (kDebugMode && _useLocalApi) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        return 'http://10.0.2.2:3000';
      }
      return 'http://localhost:3000';
    }
    return productionBaseUrl;
  }

  /// Enables curated sample catalog fallback only in debug runs when offline
  /// and no cached feed exists. Disabled in release builds.
  static bool get allowSampleCatalog =>
      const bool.fromEnvironment('USE_SAMPLE_DATA', defaultValue: false) ||
      kDebugMode;

  static const Duration connectTimeout = Duration(seconds: 8);
  static const Duration receiveTimeout = Duration(seconds: 15);
  static const Duration sendTimeout = Duration(seconds: 30);

  /// Default page size tuned for fast mobile payloads on 3G/4G networks.
  static const int defaultPageSize = 14;
}

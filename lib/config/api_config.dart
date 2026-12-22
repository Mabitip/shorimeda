import 'package:flutter/foundation.dart';

/// Centralized environment & API configuration.
/// Override at build/run time via:
/// `flutter run --dart-define=API_BASE_URL=https://api.shiromeda.com`
abstract final class ApiConfig {
  static const String _envBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// Resolves the Next.js backend base URL.
  /// In debug builds without an explicit `--dart-define=API_BASE_URL`,
  /// targets the local Next.js + Neon PostgreSQL backend on port 3000
  /// (`10.0.2.2` for Android emulator, `localhost` for iOS/web/desktop).
  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    if (kDebugMode) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        return 'http://10.0.2.2:3000';
      }
      return 'http://localhost:3000';
    }
    return 'https://shiromeda.et';
  }

  /// Enables curated 10-product sample catalog fallback in debug/preview runs
  /// when the Next.js backend is not reachable. Disabled in release builds
  /// unless explicitly passed `--dart-define=USE_SAMPLE_DATA=true`.
  static bool get allowSampleCatalog =>
      const bool.fromEnvironment('USE_SAMPLE_DATA', defaultValue: false) ||
      kDebugMode;

  static const Duration connectTimeout = Duration(seconds: 8);
  static const Duration receiveTimeout = Duration(seconds: 15);
  static const Duration sendTimeout = Duration(seconds: 30);

  /// Default page size tuned for fast mobile payloads on 3G/4G networks.
  static const int defaultPageSize = 14;
}

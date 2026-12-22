import 'package:dio/dio.dart';
import '../../config/api_config.dart';
import '../storage/secure_token_storage.dart';
import 'api_endpoints.dart';

/// Attaches Bearer access token, refreshes seamlessly on 401 using a
/// single-flight QueuedInterceptor, and retries only safe GET requests
/// on transient connectivity failures.
class AuthAndRetryInterceptor extends QueuedInterceptor {
  AuthAndRetryInterceptor({
    required this._tokenStorage,
    required this._mainDio,
    required this._onSessionExpired,
  }) : _refreshDio = Dio(
          BaseOptions(
            baseUrl: ApiConfig.baseUrl,
            connectTimeout: ApiConfig.connectTimeout,
            receiveTimeout: ApiConfig.receiveTimeout,
            headers: const {'Accept': 'application/json'},
          ),
        );

  final SecureTokenStorage _tokenStorage;
  final Dio _mainDio;
  final Dio _refreshDio;
  final void Function() _onSessionExpired;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final skipAuth = options.extra['skipAuth'] == true;
    if (!skipAuth) {
      final token = await _tokenStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;

    // 1. Safe GET exponential-backoff retry (up to 2 retries) for transient drops
    final isSafeGet = options.method.toUpperCase() == 'GET';
    final retryAttempt = (options.extra['retryAttempt'] as int?) ?? 0;
    final isCancelled = err.type == DioExceptionType.cancel ||
        (options.cancelToken?.isCancelled ?? false);
    final isTransient = err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError;

    if (isSafeGet && !isCancelled && retryAttempt < 2 && isTransient) {
      final nextAttempt = retryAttempt + 1;
      options.extra['retryAttempt'] = nextAttempt;
      final backoffMs = nextAttempt == 1 ? 400 : 1000;
      await Future<void>.delayed(Duration(milliseconds: backoffMs));
      if (options.cancelToken?.isCancelled ?? false) {
        return handler.next(err);
      }
      try {
        final response = await _mainDio.fetch(options);
        return handler.resolve(response);
      } catch (_) {
        // Fall through to normal error propagation
      }
    }

    // 2. Single-flight refresh token on 401
    final statusCode = err.response?.statusCode;
    final skipAuth = options.extra['skipAuth'] == true;
    final alreadyRefreshed = options.extra['refreshed'] == true;

    if (statusCode == 401 && !skipAuth && !alreadyRefreshed) {
      final refreshToken = await _tokenStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await _tokenStorage.clearTokens();
        _onSessionExpired();
        return handler.next(err);
      }

      try {
        final refreshRes = await _refreshDio.post<Map<String, dynamic>>(
          ApiEndpoints.refreshToken,
          data: {'refreshToken': refreshToken},
        );
        final data = refreshRes.data?['data'] is Map<String, dynamic>
            ? refreshRes.data!['data'] as Map<String, dynamic>
            : refreshRes.data;

        final newAccess = data?['accessToken']?.toString() ??
            data?['token']?.toString() ??
            '';
        final newRefresh = data?['refreshToken']?.toString();

        if (newAccess.isNotEmpty) {
          await _tokenStorage.saveTokens(
            accessToken: newAccess,
            refreshToken: newRefresh,
          );
          options.extra['refreshed'] = true;
          options.headers['Authorization'] = 'Bearer $newAccess';
          final retryResponse = await _mainDio.fetch(options);
          return handler.resolve(retryResponse);
        }
      } catch (_) {
        // Refresh failed; clear session and notify app
      }

      await _tokenStorage.clearTokens();
      _onSessionExpired();
    }

    handler.next(err);
  }
}

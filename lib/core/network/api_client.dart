import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../config/api_config.dart';
import '../storage/secure_token_storage.dart';
import 'api_exception.dart';
import 'auth_interceptor.dart';

/// Centralized REST API client backed by Dio.
class ApiClient {
  ApiClient({
    required SecureTokenStorage tokenStorage,
    required void Function() onSessionExpired,
  }) : dio = Dio(
          BaseOptions(
            baseUrl: ApiConfig.baseUrl,
            connectTimeout: ApiConfig.connectTimeout,
            receiveTimeout: ApiConfig.receiveTimeout,
            sendTimeout: ApiConfig.sendTimeout,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              if (!kIsWeb) 'Accept-Encoding': 'gzip, deflate',
            },
          ),
        ) {
    dio.interceptors.add(
      AuthAndRetryInterceptor(
        tokenStorage: tokenStorage,
        mainDio: dio,
        onSessionExpired: onSessionExpired,
      ),
    );
    if (kDebugMode) {
      dio.interceptors.add(
        LogInterceptor(
          requestBody: false,
          responseBody: false,
          logPrint: (obj) => debugPrint('[API] $obj'),
        ),
      );
    }
  }

  final Dio dio;
  final Map<String, Future<Response<dynamic>>> _inFlightGets = {};

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool skipAuth = false,
    CancelToken? cancelToken,
  }) async {
    final dedupeKey = cancelToken == null
        ? '$path|${queryParameters?.entries.map((e) => '${e.key}=${e.value}').join('&') ?? ''}|$skipAuth'
        : null;

    if (dedupeKey != null && _inFlightGets.containsKey(dedupeKey)) {
      try {
        final shared = await _inFlightGets[dedupeKey]!;
        return shared as Response<T>;
      } on DioException catch (e) {
        throw ApiException.fromDio(e);
      }
    }

    final future = dio.get<T>(
      path,
      queryParameters: queryParameters,
      cancelToken: cancelToken,
      options: Options(extra: {'skipAuth': skipAuth}),
    );

    if (dedupeKey != null) {
      _inFlightGets[dedupeKey] = future;
    }

    try {
      return await future;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    } finally {
      if (dedupeKey != null) {
        _inFlightGets.remove(dedupeKey);
      }
    }
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool skipAuth = false,
    String? idempotencyKey,
    ProgressCallback? onSendProgress,
    Options? options,
  }) async {
    try {
      final mergedHeaders = <String, dynamic>{
        ...?options?.headers,
        'Idempotency-Key': ?idempotencyKey,
      };
      return await dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        onSendProgress: onSendProgress,
        options: (options ?? Options()).copyWith(
          headers: mergedHeaders,
          extra: {'skipAuth': skipAuth, ...?options?.extra},
        ),
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Response<T>> patch<T>(
    String path, {
    Object? data,
    bool skipAuth = false,
  }) async {
    try {
      return await dio.patch<T>(
        path,
        data: data,
        options: Options(extra: {'skipAuth': skipAuth}),
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Response<T>> put<T>(
    String path, {
    Object? data,
    bool skipAuth = false,
  }) async {
    try {
      return await dio.put<T>(
        path,
        data: data,
        options: Options(extra: {'skipAuth': skipAuth}),
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Response<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      return await dio.delete<T>(
        path,
        data: data,
        queryParameters: queryParameters,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

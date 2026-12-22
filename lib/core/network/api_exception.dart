import 'package:dio/dio.dart';

enum ApiErrorKind {
  network,
  timeout,
  unauthorized,
  forbidden,
  notFound,
  validation,
  insufficientFunds,
  conflict,
  rateLimited,
  server,
  cancelled,
  unknown,
}

class ApiException implements Exception {
  const ApiException({
    required this.message,
    required this.kind,
    this.statusCode,
    this.code,
    this.details,
  });

  final String message;
  final ApiErrorKind kind;
  final int? statusCode;
  final String? code;
  final Map<String, dynamic>? details;

  bool get isNetworkIssue =>
      kind == ApiErrorKind.network || kind == ApiErrorKind.timeout;

  bool get isUnverifiedAccount {
    final c = code?.toUpperCase() ?? '';
    return c == 'ACCOUNT_UNVERIFIED' ||
        c == 'EMAIL_NOT_VERIFIED' ||
        c == 'PHONE_NOT_VERIFIED' ||
        c == 'UNVERIFIED_ACCOUNT';
  }

  bool get isAccountDisabled {
    final c = code?.toUpperCase() ?? '';
    return c == 'ACCOUNT_DISABLED' || c == 'USER_SUSPENDED' || c == 'BANNED';
  }

  bool get isRateLimited =>
      kind == ApiErrorKind.rateLimited || statusCode == 429;

  bool get isOtpExpired => code?.toUpperCase() == 'OTP_EXPIRED';
  bool get isOtpMaxAttempts => code?.toUpperCase() == 'OTP_MAX_ATTEMPTS';

  factory ApiException.fromDio(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          message:
              'Connection timed out. Please check your internet and try again.',
          kind: ApiErrorKind.timeout,
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          message:
              'Unable to reach Shiromeda servers. Check your mobile data or Wi-Fi.',
          kind: ApiErrorKind.network,
        );
      case DioExceptionType.cancel:
        return const ApiException(
          message: 'Request was cancelled.',
          kind: ApiErrorKind.cancelled,
        );
      case DioExceptionType.badResponse:
        return _fromResponse(error.response);
      case DioExceptionType.badCertificate:
        return const ApiException(
          message: 'Secure SSL verification failed.',
          kind: ApiErrorKind.network,
        );
      case DioExceptionType.unknown:
        return ApiException(
          message: error.message ?? 'An unexpected network error occurred.',
          kind: ApiErrorKind.network,
        );
    }
  }

  static ApiException _fromResponse(Response<dynamic>? response) {
    final status = response?.statusCode;
    final data = response?.data;

    String serverMessage = 'Something went wrong. Please try again.';
    String? serverCode;
    Map<String, dynamic>? details;

    if (data is Map<String, dynamic>) {
      serverMessage =
          (data['message'] ?? data['error'] ?? serverMessage).toString();
      serverCode = data['code']?.toString();
      details = data;
    }

    if (serverCode == 'INSUFFICIENT_WALLET_BALANCE' || status == 402) {
      return ApiException(
        message: serverMessage,
        kind: ApiErrorKind.insufficientFunds,
        statusCode: status,
        code: serverCode,
        details: details,
      );
    }

    switch (status) {
      case 400:
      case 422:
        return ApiException(
          message: serverMessage,
          kind: ApiErrorKind.validation,
          statusCode: status,
          code: serverCode,
          details: details,
        );
      case 401:
        return ApiException(
          message: serverMessage,
          kind: ApiErrorKind.unauthorized,
          statusCode: status,
          code: serverCode,
          details: details,
        );
      case 403:
        return ApiException(
          message: serverMessage,
          kind: ApiErrorKind.forbidden,
          statusCode: status,
          code: serverCode,
          details: details,
        );
      case 404:
        return ApiException(
          message: serverMessage,
          kind: ApiErrorKind.notFound,
          statusCode: status,
          code: serverCode,
          details: details,
        );
      case 409:
        return ApiException(
          message: serverMessage,
          kind: ApiErrorKind.conflict,
          statusCode: status,
          code: serverCode,
          details: details,
        );
      case 429:
        return ApiException(
          message: serverMessage == 'Something went wrong. Please try again.'
              ? 'Too many attempts. Please wait a moment and try again.'
              : serverMessage,
          kind: ApiErrorKind.rateLimited,
          statusCode: status,
          code: serverCode,
          details: details,
        );
      default:
        return ApiException(
          message: serverMessage,
          kind: status != null && status >= 500
              ? ApiErrorKind.server
              : ApiErrorKind.unknown,
          statusCode: status,
          code: serverCode,
          details: details,
        );
    }
  }

  @override
  String toString() => message;
}

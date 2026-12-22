import 'dart:io';
import 'package:dio/dio.dart';
import '../config/api_config.dart';
import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/services/image_compression_service.dart';
import '../core/storage/local_cache_service.dart';
import '../core/utils/json_helpers.dart';
import '../models/paginated_response.dart';
import '../models/wallet_model.dart';

class WalletRepository {
  WalletRepository(
    this._api,
    this._cache, {
    this.imageService,
  });

  final ApiClient _api;
  final LocalCacheService _cache;
  final ImageCompressionService? imageService;

  Future<WalletSummary> fetchWalletSummary() async {
    final res = await _api.get<Map<String, dynamic>>(ApiEndpoints.wallet);
    final summary = WalletSummary.fromJson(res.data ?? const {});
    await _cache.cacheWalletSummary(summary.toJson());
    return summary;
  }

  WalletSummary? getCachedWalletSummary() {
    final raw = _cache.getCachedWalletSummary();
    if (raw == null) return null;
    return WalletSummary.fromJson(raw);
  }

  DateTime? getCachedWalletUpdatedAt() => _cache.getCachedWalletUpdatedAt();

  Future<PaginatedResponse<WalletTransaction>> fetchTransactions({
    int page = 1,
    WalletTransactionType? type,
    WalletTransactionStatus? status,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final res = await _api.get<dynamic>(
      ApiEndpoints.walletTransactions,
      queryParameters: {
        'page': page,
        'limit': ApiConfig.defaultPageSize,
        if (type != null) 'type': type.value,
        if (status != null) 'status': status.name,
        if (fromDate != null) 'from': fromDate.toIso8601String(),
        if (toDate != null) 'to': toDate.toIso8601String(),
      },
    );
    return PaginatedResponse<WalletTransaction>.fromJson(
      res.data,
      WalletTransaction.fromJson,
      requestedPage: page,
    );
  }

  Future<WalletTransaction> fetchTransactionDetail(String id) async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.walletTransactionDetail(id),
    );
    final data = JsonHelpers.unwrapData(res.data);
    final txJson = data['transaction'] is Map<String, dynamic>
        ? data['transaction'] as Map<String, dynamic>
        : data;
    return WalletTransaction.fromJson(txJson);
  }

  Future<List<PaymentMethodModel>> fetchPaymentMethods() async {
    final res = await _api.get<dynamic>(ApiEndpoints.paymentMethods);
    final raw = res.data;
    final list = raw is List
        ? raw
        : (JsonHelpers.unwrapData(raw)['methods'] ??
                JsonHelpers.unwrapData(raw)['items']) as List<dynamic>? ??
            const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(PaymentMethodModel.fromJson)
        .where((m) => m.enabled)
        .toList();
  }

  Future<PaymentInitiationResult> initiateTopUp({
    required double amount,
    required String paymentMethodCode,
    required String idempotencyKey,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.initiateTopUp,
      idempotencyKey: idempotencyKey,
      data: {
        'amount': amount,
        'paymentMethod': paymentMethodCode,
        'currency': 'ETB',
      },
    );
    return PaymentInitiationResult.fromJson(res.data ?? const {});
  }

  /// Never trust client WebView return URL alone; always verify with backend.
  Future<PaymentVerificationResult> verifyTopUp(String reference) async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.verifyTopUp(reference),
    );
    return PaymentVerificationResult.fromJson(res.data ?? const {});
  }

  Future<PaginatedResponse<WalletTopUpRequestModel>> listTopUpRequests({
    int page = 1,
    String? status,
  }) async {
    final res = await _api.get<dynamic>(
      ApiEndpoints.topUpRequests,
      queryParameters: {
        'page': page,
        'limit': ApiConfig.defaultPageSize,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return PaginatedResponse<WalletTopUpRequestModel>.fromJson(
      res.data,
      WalletTopUpRequestModel.fromJson,
      requestedPage: page,
    );
  }

  Future<File> _prepareReceiptFile(File input) async {
    final lower = input.path.toLowerCase();
    if (lower.endsWith('.pdf') || imageService == null) {
      return input;
    }
    // Keep high detail resolution (1800px, quality 88) so OCR reads small Tx IDs cleanly.
    return imageService!.compressImage(input, maxDimension: 1800, quality: 88);
  }

  Future<WalletTopUpRequestModel> uploadTopUpReceipt({
    required String paymentProvider,
    required double requestedAmount,
    required File receiptFile,
    required String idempotencyKey,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    final prepared = await _prepareReceiptFile(receiptFile);
    final multipart = await MultipartFile.fromFile(prepared.path);
    final formData = FormData.fromMap({
      'paymentProvider': paymentProvider,
      'requestedAmount': requestedAmount,
      'idempotencyKey': idempotencyKey,
      'receipt': multipart,
    });
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.topUpRequests,
      idempotencyKey: idempotencyKey,
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
      onSendProgress: onSendProgress,
    );
    return WalletTopUpRequestModel.fromJson(res.data ?? const {});
  }

  Future<WalletTopUpRequestModel> replaceTopUpReceipt({
    required String requestId,
    required File receiptFile,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    final prepared = await _prepareReceiptFile(receiptFile);
    final multipart = await MultipartFile.fromFile(prepared.path);
    final formData = FormData.fromMap({'receipt': multipart});
    await _api.post<Map<String, dynamic>>(
      ApiEndpoints.topUpRequestReceipt(requestId),
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
      onSendProgress: onSendProgress,
    );
    return fetchTopUpRequest(requestId);
  }

  Future<WalletTopUpRequestModel> fetchTopUpRequest(String requestId) async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.topUpRequestDetail(requestId),
    );
    return WalletTopUpRequestModel.fromJson(res.data ?? const {});
  }

  Future<void> confirmTopUpSubmission({
    required String requestId,
    required String transactionReference,
    double? confirmedAmount,
    String? senderName,
    String? senderPhone,
    String? transactionDate,
  }) async {
    await _api.post<Map<String, dynamic>>(
      ApiEndpoints.topUpRequestSubmit(requestId),
      data: {
        'transactionReference': transactionReference,
        'confirmedAmount': ?confirmedAmount,
        if (senderName != null && senderName.trim().isNotEmpty)
          'senderName': senderName.trim(),
        if (senderPhone != null && senderPhone.trim().isNotEmpty)
          'senderPhone': senderPhone.trim(),
        if (transactionDate != null && transactionDate.trim().isNotEmpty)
          'transactionDate': transactionDate.trim(),
      },
    );
  }

  Future<void> cancelTopUpRequest(String requestId) async {
    await _api.delete<void>(ApiEndpoints.topUpRequestDetail(requestId));
  }
}

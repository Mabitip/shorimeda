import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../core/network/api_exception.dart';
import '../models/paginated_response.dart';
import '../models/wallet_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

class WalletState {
  const WalletState({
    this.summary,
    this.transactions = const [],
    this.paymentMethods = const [],
    this.topUpRequests = const [],
    this.activeTopUpRequest,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isProcessing = false,
    this.uploadProgress = 0,
    this.processingStage,
    this.hasMore = true,
    this.page = 1,
    this.isFromCache = false,
    this.lastUpdated,
    this.typeFilter,
    this.dateRangeFilter,
    this.error,
  });

  final WalletSummary? summary;
  final List<WalletTransaction> transactions;
  final List<PaymentMethodModel> paymentMethods;
  final List<WalletTopUpRequestModel> topUpRequests;
  final WalletTopUpRequestModel? activeTopUpRequest;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isProcessing;
  final double uploadProgress;
  final String? processingStage;
  final bool hasMore;
  final int page;
  final bool isFromCache;
  final DateTime? lastUpdated;
  final WalletTransactionType? typeFilter;
  final DateTimeRange? dateRangeFilter;
  final String? error;

  WalletState copyWith({
    WalletSummary? summary,
    List<WalletTransaction>? transactions,
    List<PaymentMethodModel>? paymentMethods,
    List<WalletTopUpRequestModel>? topUpRequests,
    WalletTopUpRequestModel? activeTopUpRequest,
    bool clearActiveTopUpRequest = false,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isProcessing,
    double? uploadProgress,
    String? processingStage,
    bool clearProcessingStage = false,
    bool? hasMore,
    int? page,
    bool? isFromCache,
    DateTime? lastUpdated,
    WalletTransactionType? typeFilter,
    bool clearTypeFilter = false,
    DateTimeRange? dateRangeFilter,
    bool clearDateRangeFilter = false,
    String? error,
    bool clearError = false,
  }) {
    return WalletState(
      summary: summary ?? this.summary,
      transactions: transactions ?? this.transactions,
      paymentMethods: paymentMethods ?? this.paymentMethods,
      topUpRequests: topUpRequests ?? this.topUpRequests,
      activeTopUpRequest: clearActiveTopUpRequest
          ? null
          : (activeTopUpRequest ?? this.activeTopUpRequest),
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isProcessing: isProcessing ?? this.isProcessing,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      processingStage: clearProcessingStage
          ? null
          : (processingStage ?? this.processingStage),
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      isFromCache: isFromCache ?? this.isFromCache,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      dateRangeFilter: clearDateRangeFilter
          ? null
          : (dateRangeFilter ?? this.dateRangeFilter),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final walletProvider = NotifierProvider<WalletNotifier, WalletState>(
  WalletNotifier.new,
);

class WalletNotifier extends Notifier<WalletState> {
  static const _uuid = Uuid();

  @override
  WalletState build() {
    return const WalletState();
  }

  Future<void> loadWallet({
    WalletTransactionType? type,
    bool clearType = false,
    DateTimeRange? dateRange,
    bool clearDateRange = false,
  }) async {
    final activeType = clearType ? null : (type ?? state.typeFilter);
    final activeRange =
        clearDateRange ? null : (dateRange ?? state.dateRangeFilter);

    state = state.copyWith(
      isLoading: true,
      typeFilter: activeType,
      clearTypeFilter: clearType,
      dateRangeFilter: activeRange,
      clearDateRangeFilter: clearDateRange,
      clearError: true,
    );

    final repo = ref.read(walletRepositoryProvider);
    try {
      final results = await Future.wait([
        repo.fetchWalletSummary(),
        repo.fetchTransactions(
          page: 1,
          type: activeType,
          fromDate: activeRange?.start,
          toDate: activeRange?.end,
        ),
        repo.fetchPaymentMethods(),
        repo.listTopUpRequests(page: 1),
      ]);

      final summary = results[0] as WalletSummary;
      final txPage = results[1] as PaginatedResponse<WalletTransaction>;
      final methods = results[2] as List<PaymentMethodModel>;
      final reqPage = results[3] as PaginatedResponse<WalletTopUpRequestModel>;

      ref.read(authProvider.notifier).updateLocalWalletBalance(summary.balance);

      state = state.copyWith(
        summary: summary,
        transactions: txPage.items,
        paymentMethods: methods,
        topUpRequests: reqPage.items,
        page: 1,
        hasMore: txPage.hasMore,
        isLoading: false,
        isFromCache: false,
        lastUpdated: DateTime.now(),
      );
    } on ApiException catch (e) {
      // Offline fallback: show cached summary with clear timestamp, never authorizing spend.
      final cached = repo.getCachedWalletSummary();
      state = state.copyWith(
        summary: state.summary ?? cached,
        isFromCache: (state.summary ?? cached) != null,
        lastUpdated: state.lastUpdated ?? repo.getCachedWalletUpdatedAt(),
        isLoading: false,
        error: e.message,
      );
    } catch (_) {
      final cached = repo.getCachedWalletSummary();
      state = state.copyWith(
        summary: state.summary ?? cached,
        isFromCache: (state.summary ?? cached) != null,
        lastUpdated: state.lastUpdated ?? repo.getCachedWalletUpdatedAt(),
        isLoading: false,
        error: 'Unable to refresh wallet details. Please retry.',
      );
    }
  }

  Future<void> loadTransactionsOnly({
    WalletTransactionType? type,
    bool clearType = false,
    DateTimeRange? dateRange,
    bool clearDateRange = false,
  }) async {
    final activeType = clearType ? null : (type ?? state.typeFilter);
    final activeRange =
        clearDateRange ? null : (dateRange ?? state.dateRangeFilter);

    state = state.copyWith(
      isLoading: true,
      typeFilter: activeType,
      clearTypeFilter: clearType,
      dateRangeFilter: activeRange,
      clearDateRangeFilter: clearDateRange,
      clearError: true,
    );

    try {
      final res = await ref.read(walletRepositoryProvider).fetchTransactions(
            page: 1,
            type: activeType,
            fromDate: activeRange?.start,
            toDate: activeRange?.end,
          );
      state = state.copyWith(
        transactions: res.items,
        page: 1,
        hasMore: res.hasMore,
        isLoading: false,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Unable to load wallet transactions.',
      );
    }
  }

  Future<void> loadMoreTransactions() async {
    if (!state.hasMore || state.isLoading || state.isLoadingMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final nextPage = state.page + 1;
      final res = await ref.read(walletRepositoryProvider).fetchTransactions(
            page: nextPage,
            type: state.typeFilter,
            fromDate: state.dateRangeFilter?.start,
            toDate: state.dateRangeFilter?.end,
          );
      state = state.copyWith(
        transactions: [...state.transactions, ...res.items],
        page: nextPage,
        hasMore: res.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<PaymentInitiationResult?> initiateTopUp({
    required double amount,
    required String paymentMethodCode,
    String? idempotencyKey,
  }) async {
    if (state.isProcessing) return null;
    state = state.copyWith(isProcessing: true, clearError: true);
    try {
      final res = await ref.read(walletRepositoryProvider).initiateTopUp(
            amount: amount,
            paymentMethodCode: paymentMethodCode,
            idempotencyKey: idempotencyKey ?? _uuid.v4(),
          );
      state = state.copyWith(isProcessing: false);
      return res;
    } on ApiException catch (e) {
      state = state.copyWith(isProcessing: false, error: e.message);
      return null;
    } catch (_) {
      state = state.copyWith(
        isProcessing: false,
        error: 'Could not initiate wallet top-up. Please try again.',
      );
      return null;
    }
  }

  Future<PaymentVerificationResult?> verifyTopUp(String reference) async {
    if (state.isProcessing) return null;
    state = state.copyWith(isProcessing: true, clearError: true);
    try {
      final res =
          await ref.read(walletRepositoryProvider).verifyTopUp(reference);
      if (res.verified) {
        await loadWallet();
      }
      state = state.copyWith(isProcessing: false);
      return res;
    } on ApiException catch (e) {
      state = state.copyWith(isProcessing: false, error: e.message);
      return null;
    } catch (_) {
      state = state.copyWith(
        isProcessing: false,
        error: 'Unable to verify payment reference.',
      );
      return null;
    }
  }

  Future<WalletTopUpRequestModel?> uploadReceiptAndAnalyze({
    required String paymentProvider,
    required double requestedAmount,
    required File receiptFile,
    String? idempotencyKey,
  }) async {
    if (state.isProcessing) return null;
    state = state.copyWith(
      isProcessing: true,
      uploadProgress: 0,
      processingStage: 'Uploading receipt...',
      clearError: true,
    );

    final repo = ref.read(walletRepositoryProvider);
    try {
      final created = await repo.uploadTopUpReceipt(
        paymentProvider: paymentProvider,
        requestedAmount: requestedAmount,
        receiptFile: receiptFile,
        idempotencyKey: idempotencyKey ?? _uuid.v4(),
        onSendProgress: (sent, total) {
          if (total > 0) {
            state = state.copyWith(uploadProgress: sent / total);
          }
        },
      );

      state = state.copyWith(
        activeTopUpRequest: created,
        uploadProgress: 1,
        processingStage: 'Analyzing receipt with OCR...',
      );

      final analyzed = await _pollOcrCompletion(created.id);
      state = state.copyWith(
        activeTopUpRequest: analyzed,
        isProcessing: false,
        clearProcessingStage: true,
      );
      return analyzed;
    } on ApiException catch (e) {
      state = state.copyWith(
        isProcessing: false,
        clearProcessingStage: true,
        error: e.message,
      );
      return null;
    } catch (_) {
      state = state.copyWith(
        isProcessing: false,
        clearProcessingStage: true,
        error: 'Failed to process receipt upload. Check file and try again.',
      );
      return null;
    }
  }

  Future<WalletTopUpRequestModel?> replaceReceiptAndAnalyze({
    required String requestId,
    required File receiptFile,
  }) async {
    if (state.isProcessing) return null;
    state = state.copyWith(
      isProcessing: true,
      uploadProgress: 0,
      processingStage: 'Replacing receipt...',
      clearError: true,
    );
    final repo = ref.read(walletRepositoryProvider);
    try {
      await repo.replaceTopUpReceipt(
        requestId: requestId,
        receiptFile: receiptFile,
        onSendProgress: (sent, total) {
          if (total > 0) {
            state = state.copyWith(uploadProgress: sent / total);
          }
        },
      );
      state = state.copyWith(
        processingStage: 'Extracting transaction information...',
      );
      final analyzed = await _pollOcrCompletion(requestId);
      state = state.copyWith(
        activeTopUpRequest: analyzed,
        isProcessing: false,
        clearProcessingStage: true,
      );
      return analyzed;
    } on ApiException catch (e) {
      state = state.copyWith(
        isProcessing: false,
        clearProcessingStage: true,
        error: e.message,
      );
      return null;
    } catch (_) {
      state = state.copyWith(
        isProcessing: false,
        clearProcessingStage: true,
        error: 'Failed to replace receipt. Please try again.',
      );
      return null;
    }
  }

  Future<WalletTopUpRequestModel> _pollOcrCompletion(String requestId) async {
    final repo = ref.read(walletRepositoryProvider);
    WalletTopUpRequestModel latest = await repo.fetchTopUpRequest(requestId);
    for (var i = 0; i < 12; i++) {
      if (!latest.isOcrPending) break;
      state = state.copyWith(
        processingStage: i < 4
            ? 'Analyzing receipt...'
            : 'Extracting transaction information...',
      );
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      latest = await repo.fetchTopUpRequest(requestId);
    }
    return latest;
  }

  Future<bool> confirmAndSubmitTopUp({
    required String requestId,
    required String transactionReference,
    double? confirmedAmount,
    String? senderName,
    String? senderPhone,
    String? transactionDate,
  }) async {
    if (state.isProcessing) return false;
    state = state.copyWith(
      isProcessing: true,
      processingStage: 'Checking for duplicate transactions...',
      clearError: true,
    );

    final repo = ref.read(walletRepositoryProvider);
    try {
      await repo.confirmTopUpSubmission(
        requestId: requestId,
        transactionReference: transactionReference,
        confirmedAmount: confirmedAmount,
        senderName: senderName,
        senderPhone: senderPhone,
        transactionDate: transactionDate,
      );
      state = state.copyWith(
        processingStage: 'Submitting for admin verification...',
      );
      await loadWallet();
      state = state.copyWith(
        isProcessing: false,
        clearProcessingStage: true,
        clearActiveTopUpRequest: true,
      );
      return true;
    } on ApiException catch (e) {
      await loadWallet();
      state = state.copyWith(
        isProcessing: false,
        clearProcessingStage: true,
        error: e.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isProcessing: false,
        clearProcessingStage: true,
        error: 'Could not submit verification request. Please try again.',
      );
      return false;
    }
  }

  Future<void> cancelTopUpRequest(String requestId) async {
    try {
      await ref.read(walletRepositoryProvider).cancelTopUpRequest(requestId);
      await loadWallet();
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    } catch (_) {
      state = state.copyWith(error: 'Unable to cancel top-up request.');
    }
  }
}

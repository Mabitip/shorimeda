import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';

@immutable
class WalletSummary {
  const WalletSummary({
    required this.balance,
    this.totalTopUps = 0,
    this.totalPostingDeductions = 0,
    this.pendingAmount = 0,
    this.pendingTopUpCount = 0,
    this.rejectedTopUpCount = 0,
    this.currency = 'ETB',
  });

  final double balance;
  final double totalTopUps;
  final double totalPostingDeductions;
  final double pendingAmount;
  final int pendingTopUpCount;
  final int rejectedTopUpCount;
  final String currency;

  factory WalletSummary.fromJson(Map<String, dynamic> raw) {
    final json = JsonHelpers.unwrapData(raw);
    return WalletSummary(
      balance: JsonHelpers.dbl(json, ['balance', 'availableBalance', 'walletBalance']),
      totalTopUps: JsonHelpers.dbl(json, ['totalTopUps', 'total_top_ups']),
      totalPostingDeductions: JsonHelpers.dbl(
        json,
        ['totalPostingDeductions', 'totalDeductions', 'total_posting_deductions'],
      ),
      pendingAmount: JsonHelpers.dbl(json, ['pendingAmount', 'pending_amount']),
      pendingTopUpCount: JsonHelpers.integer(json, ['pendingTopUpCount', 'pending_top_up_count']),
      rejectedTopUpCount: JsonHelpers.integer(json, ['rejectedTopUpCount', 'rejected_top_up_count']),
      currency: JsonHelpers.str(json, ['currency'], 'ETB'),
    );
  }

  Map<String, dynamic> toJson() => {
        'balance': balance,
        'totalTopUps': totalTopUps,
        'totalPostingDeductions': totalPostingDeductions,
        'pendingAmount': pendingAmount,
        'pendingTopUpCount': pendingTopUpCount,
        'rejectedTopUpCount': rejectedTopUpCount,
        'currency': currency,
      };
}

enum WalletTransactionType {
  topUp('topup', 'Wallet Top-Up'),
  postDeduction('post_deduction', 'Product Posting Fee'),
  refund('refund', 'Refund'),
  payout('payout', 'Payout'),
  other('other', 'Transaction');

  const WalletTransactionType(this.value, this.label);
  final String value;
  final String label;
}

enum WalletTransactionStatus {
  pending('Pending'),
  completed('Successful'),
  failed('Failed'),
  refunded('Refunded'),
  cancelled('Cancelled');

  const WalletTransactionStatus(this.label);
  final String label;
}

@immutable
class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.status,
    required this.description,
    this.reference,
    this.provider,
    this.createdAt,
  });

  final String id;
  final WalletTransactionType type;
  final double amount;
  final WalletTransactionStatus status;
  final String description;
  final String? reference;
  final String? provider;
  final DateTime? createdAt;

  bool get isCredit =>
      type == WalletTransactionType.topUp || type == WalletTransactionType.refund;

  factory WalletTransaction.fromJson(Map<String, dynamic> json) {
    final typeRaw = JsonHelpers.str(json, ['type', 'kind']).toLowerCase();
    final statusRaw = JsonHelpers.str(json, ['status']).toLowerCase();

    final type = switch (typeRaw) {
      'topup' || 'top_up' || 'deposit' || 'credit' => WalletTransactionType.topUp,
      'post_deduction' || 'posting_fee' || 'listing_fee' || 'debit' =>
        WalletTransactionType.postDeduction,
      'refund' => WalletTransactionType.refund,
      'payout' || 'withdrawal' => WalletTransactionType.payout,
      _ => WalletTransactionType.other,
    };

    final status = switch (statusRaw) {
      'completed' || 'success' || 'successful' || 'paid' || 'verified' =>
        WalletTransactionStatus.completed,
      'failed' || 'error' || 'rejected' => WalletTransactionStatus.failed,
      'refunded' => WalletTransactionStatus.refunded,
      'cancelled' || 'canceled' => WalletTransactionStatus.cancelled,
      _ => WalletTransactionStatus.pending,
    };

    return WalletTransaction(
      id: JsonHelpers.str(json, ['id', '_id']),
      type: type,
      amount: JsonHelpers.dbl(json, ['amount']),
      status: status,
      description: JsonHelpers.str(json, ['description', 'title', 'note'], 'Wallet transaction'),
      reference: JsonHelpers.strOrNull(json, ['reference', 'txRef', 'transactionRef']),
      provider: JsonHelpers.strOrNull(json, ['provider', 'paymentMethod']),
      createdAt: JsonHelpers.dateTime(json, ['createdAt', 'created_at']),
    );
  }
}

@immutable
class PaymentMethodModel {
  const PaymentMethodModel({
    required this.id,
    required this.code,
    required this.name,
    this.providerType = 'mobile_money',
    this.description,
    this.iconUrl,
    this.minAmount = 10,
    this.maxAmount = 100000,
    this.feePercent = 0,
    this.flatFee = 0,
    this.presetAmounts = const [50, 100, 200, 500, 1000],
    this.shortCode,
    this.merchantId,
    this.accountName,
    this.accountNumber,
    this.instructions,
    this.enabled = true,
  });

  final String id;
  final String code;
  final String name;
  final String providerType;
  final String? description;
  final String? iconUrl;
  final double minAmount;
  final double maxAmount;
  final double feePercent;
  final double flatFee;
  final List<int> presetAmounts;
  final String? shortCode;
  final String? merchantId;
  final String? accountName;
  final String? accountNumber;
  final String? instructions;
  final bool enabled;

  factory PaymentMethodModel.fromJson(Map<String, dynamic> json) {
    final rawPresets = json['presetAmounts'] ?? json['preset_amounts'];
    final parsedPresets = rawPresets is List
        ? rawPresets
            .map((e) => (e is num ? e.round() : int.tryParse('$e') ?? 0))
            .where((n) => n > 0)
            .toList()
        : const <int>[];

    return PaymentMethodModel(
      id: JsonHelpers.str(json, ['id', 'code']),
      code: JsonHelpers.str(json, ['code', 'id']),
      name: JsonHelpers.str(json, ['name', 'title']),
      providerType: JsonHelpers.str(json, ['providerType', 'provider_type'], 'mobile_money'),
      description: JsonHelpers.strOrNull(json, ['description', 'subtitle']),
      iconUrl: JsonHelpers.strOrNull(json, ['iconUrl', 'logoUrl']),
      minAmount: JsonHelpers.dbl(json, ['minAmount', 'min_amount'], 10),
      maxAmount: JsonHelpers.dbl(json, ['maxAmount', 'max_amount'], 100000),
      feePercent: JsonHelpers.dbl(json, ['feePercent', 'fee_percent'], 0),
      flatFee: JsonHelpers.dbl(json, ['flatFee', 'flat_fee'], 0),
      presetAmounts: parsedPresets.isNotEmpty
          ? parsedPresets
          : const [50, 100, 200, 500, 1000],
      shortCode: JsonHelpers.strOrNull(json, ['shortCode', 'short_code']),
      merchantId: JsonHelpers.strOrNull(json, ['merchantId', 'merchant_id']),
      accountName: JsonHelpers.strOrNull(json, ['accountName', 'account_name']),
      accountNumber: JsonHelpers.strOrNull(json, ['accountNumber', 'account_number']),
      instructions: JsonHelpers.strOrNull(json, ['instructions']),
      enabled: JsonHelpers.boolean(json, ['enabled', 'isActive'], true),
    );
  }
}

@immutable
class PaymentInitiationResult {
  const PaymentInitiationResult({
    required this.reference,
    required this.checkoutUrl,
    this.transactionId,
    this.status = 'pending',
  });

  final String reference;
  final String checkoutUrl;
  final String? transactionId;
  final String status;

  factory PaymentInitiationResult.fromJson(Map<String, dynamic> raw) {
    final json = JsonHelpers.unwrapData(raw);
    return PaymentInitiationResult(
      reference: JsonHelpers.str(json, ['reference', 'txRef', 'transactionRef']),
      checkoutUrl: JsonHelpers.str(json, ['checkoutUrl', 'paymentUrl', 'url']),
      transactionId: JsonHelpers.strOrNull(json, ['transactionId', 'id']),
      status: JsonHelpers.str(json, ['status'], 'pending'),
    );
  }
}

@immutable
class PaymentVerificationResult {
  const PaymentVerificationResult({
    required this.reference,
    required this.verified,
    required this.status,
    this.newBalance,
    this.message,
  });

  final String reference;
  final bool verified;
  final String status;
  final double? newBalance;
  final String? message;

  factory PaymentVerificationResult.fromJson(Map<String, dynamic> raw) {
    final json = JsonHelpers.unwrapData(raw);
    final status = JsonHelpers.str(json, ['status'], 'pending').toLowerCase();
    final verified = JsonHelpers.boolean(json, ['verified', 'paid']) ||
        status == 'completed' ||
        status == 'success' ||
        status == 'successful' ||
        status == 'verified';
    return PaymentVerificationResult(
      reference: JsonHelpers.str(json, ['reference', 'txRef']),
      verified: verified,
      status: status,
      newBalance: json.containsKey('newBalance') || json.containsKey('balance')
          ? JsonHelpers.dbl(json, ['newBalance', 'balance', 'walletBalance'])
          : null,
      message: JsonHelpers.strOrNull(json, ['message']),
    );
  }
}

@immutable
class WalletTopUpRequestModel {
  const WalletTopUpRequestModel({
    required this.id,
    required this.paymentProvider,
    required this.providerName,
    required this.requestedAmount,
    this.feeAmount = 0,
    required this.totalPayable,
    this.currency = 'ETB',
    this.transactionReference,
    this.extractedAmount,
    this.senderName,
    this.senderPhone,
    this.receiverName,
    this.receiverIdentifier,
    this.transactionDate,
    this.transactionTime,
    this.ocrStatus = 'PENDING',
    this.ocrConfidence = 0,
    this.duplicateSignals = const [],
    this.suspiciousSignals = const [],
    required this.verificationStatus,
    this.lockedForUserEdit = false,
    this.adminNote,
    this.rejectionReason,
    this.receiptUrl,
    this.createdAt,
  });

  final String id;
  final String paymentProvider;
  final String providerName;
  final double requestedAmount;
  final double feeAmount;
  final double totalPayable;
  final String currency;
  final String? transactionReference;
  final double? extractedAmount;
  final String? senderName;
  final String? senderPhone;
  final String? receiverName;
  final String? receiverIdentifier;
  final String? transactionDate;
  final String? transactionTime;
  final String ocrStatus;
  final double ocrConfidence;
  final List<String> duplicateSignals;
  final List<String> suspiciousSignals;
  final String verificationStatus;
  final bool lockedForUserEdit;
  final String? adminNote;
  final String? rejectionReason;
  final String? receiptUrl;
  final DateTime? createdAt;

  bool get isOcrPending =>
      ocrStatus == 'PENDING' || ocrStatus == 'PROCESSING';

  bool get isPendingAdminReview =>
      verificationStatus == 'PENDING_REVIEW' ||
      verificationStatus == 'UNDER_REVIEW' ||
      verificationStatus == 'SUSPICIOUS';

  bool get isRejected =>
      verificationStatus == 'REJECTED' ||
      verificationStatus == 'DUPLICATE_DETECTED';

  String get humanStatusLabel => switch (verificationStatus) {
        'DRAFT' => 'Draft',
        'UPLOADED' => 'Ready to Submit',
        'OCR_PROCESSING' => 'Analyzing Receipt',
        'OCR_FAILED' => 'Manual Review Needed',
        'PENDING_REVIEW' => 'Pending Admin Review',
        'UNDER_REVIEW' => 'Under Finance Review',
        'APPROVED' => 'Approved & Credited',
        'REJECTED' => 'Rejected',
        'DUPLICATE_DETECTED' => 'Duplicate Blocked',
        'SUSPICIOUS' => 'Flagged for Review',
        'CANCELLED' => 'Cancelled',
        'EXPIRED' => 'Expired',
        _ => verificationStatus,
      };

  factory WalletTopUpRequestModel.fromJson(Map<String, dynamic> raw) {
    final json = JsonHelpers.unwrapData(raw);
    return WalletTopUpRequestModel(
      id: JsonHelpers.str(json, ['id']),
      paymentProvider: JsonHelpers.str(json, ['paymentProvider', 'payment_provider']),
      providerName: JsonHelpers.str(json, ['providerName', 'provider_name'], 'Payment'),
      requestedAmount: JsonHelpers.dbl(json, ['requestedAmount', 'requested_amount']),
      feeAmount: JsonHelpers.dbl(json, ['feeAmount', 'fee_amount']),
      totalPayable: JsonHelpers.dbl(json, ['totalPayable', 'total_payable']),
      currency: JsonHelpers.str(json, ['currency'], 'ETB'),
      transactionReference: JsonHelpers.strOrNull(
        json,
        ['transactionReference', 'transaction_reference'],
      ),
      extractedAmount: json['extractedAmount'] != null
          ? JsonHelpers.dbl(json, ['extractedAmount'])
          : null,
      senderName: JsonHelpers.strOrNull(json, ['senderName', 'sender_name']),
      senderPhone: JsonHelpers.strOrNull(json, ['senderPhone', 'sender_phone']),
      receiverName: JsonHelpers.strOrNull(json, ['receiverName', 'receiver_name']),
      receiverIdentifier: JsonHelpers.strOrNull(
        json,
        ['receiverIdentifier', 'receiver_identifier'],
      ),
      transactionDate: JsonHelpers.strOrNull(
        json,
        ['transactionDate', 'transaction_date'],
      ),
      transactionTime: JsonHelpers.strOrNull(
        json,
        ['transactionTime', 'transaction_time'],
      ),
      ocrStatus: JsonHelpers.str(json, ['ocrStatus', 'ocr_status'], 'PENDING'),
      ocrConfidence: JsonHelpers.dbl(json, ['ocrConfidence', 'ocr_confidence']),
      duplicateSignals: JsonHelpers.stringList(json, ['duplicateSignals']),
      suspiciousSignals: JsonHelpers.stringList(json, ['suspiciousSignals']),
      verificationStatus: JsonHelpers.str(
        json,
        ['verificationStatus', 'verification_status'],
        'UPLOADED',
      ),
      lockedForUserEdit: JsonHelpers.boolean(json, ['lockedForUserEdit']),
      adminNote: JsonHelpers.strOrNull(json, ['adminNote', 'admin_note']),
      rejectionReason: JsonHelpers.strOrNull(
        json,
        ['rejectionReason', 'rejection_reason'],
      ),
      receiptUrl: JsonHelpers.strOrNull(json, ['receiptUrl']),
      createdAt: JsonHelpers.dateTime(json, ['createdAt', 'created_at']),
    );
  }
}

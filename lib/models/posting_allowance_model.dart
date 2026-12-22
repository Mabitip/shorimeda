import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';

/// Server-authoritative daily free posting allowance & paid post fee.
/// Never computed or persisted locally across app reinstalls.
@immutable
class PostingAllowance {
  const PostingAllowance({
    required this.dailyFreeLimit,
    required this.usedFreeToday,
    required this.remainingFreeToday,
    required this.paidPostFeeEtb,
    required this.walletBalanceEtb,
    this.resetsAt,
  });

  final int dailyFreeLimit;
  final int usedFreeToday;
  final int remainingFreeToday;
  final double paidPostFeeEtb;
  final double walletBalanceEtb;
  final DateTime? resetsAt;

  bool get canPostForFree => remainingFreeToday > 0;
  bool get requiresWalletPayment => remainingFreeToday <= 0;
  bool get hasSufficientBalance => walletBalanceEtb >= paidPostFeeEtb;

  factory PostingAllowance.fromJson(Map<String, dynamic> raw) {
    final json = JsonHelpers.unwrapData(raw);
    final limit = JsonHelpers.integer(json, ['dailyFreeLimit', 'daily_free_limit'], 2);
    final used = JsonHelpers.integer(json, ['usedFreeToday', 'used_free_today']);
    final remaining = json.containsKey('remainingFreeToday') ||
            json.containsKey('remaining_free_today')
        ? JsonHelpers.integer(json, ['remainingFreeToday', 'remaining_free_today'])
        : (limit - used).clamp(0, limit);

    return PostingAllowance(
      dailyFreeLimit: limit,
      usedFreeToday: used,
      remainingFreeToday: remaining,
      paidPostFeeEtb: JsonHelpers.dbl(json, ['paidPostFeeEtb', 'postFee', 'postingFee']),
      walletBalanceEtb: JsonHelpers.dbl(json, ['walletBalanceEtb', 'walletBalance', 'balance']),
      resetsAt: JsonHelpers.dateTime(json, ['resetsAt', 'resets_at']),
    );
  }
}

import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';

@immutable
class SupportFaqItem {
  const SupportFaqItem({
    required this.category,
    required this.question,
    required this.answer,
  });

  final String category;
  final String question;
  final String answer;

  factory SupportFaqItem.fromJson(Map<String, dynamic> json) {
    return SupportFaqItem(
      category: JsonHelpers.str(json, ['category'], 'General'),
      question: JsonHelpers.str(json, ['question', 'title']),
      answer: JsonHelpers.str(json, ['answer', 'body']),
    );
  }
}

@immutable
class SupportChannel {
  const SupportChannel({
    required this.type,
    required this.label,
    required this.value,
    this.actionUrl,
  });

  final String type;
  final String label;
  final String value;
  final String? actionUrl;

  factory SupportChannel.fromJson(Map<String, dynamic> json) {
    return SupportChannel(
      type: JsonHelpers.str(json, ['type'], 'email'),
      label: JsonHelpers.str(json, ['label', 'name']),
      value: JsonHelpers.str(json, ['value', 'contact']),
      actionUrl: JsonHelpers.strOrNull(json, ['actionUrl', 'url']),
    );
  }
}

@immutable
class SupportConfig {
  const SupportConfig({
    this.channels = defaultChannels,
    this.faqs = defaultFaqs,
  });

  final List<SupportChannel> channels;
  final List<SupportFaqItem> faqs;

  static const defaultChannels = [
    SupportChannel(
      type: 'email',
      label: 'Email Support',
      value: 'support@shiromeda.et',
      actionUrl: 'mailto:support@shiromeda.et',
    ),
    SupportChannel(
      type: 'phone',
      label: 'Customer Care Phone',
      value: '+251 11 000 0000',
      actionUrl: 'tel:+251110000000',
    ),
  ];

  static const defaultFaqs = [
    SupportFaqItem(
      category: 'Wallet & Payments',
      question: 'How do I top up my Shiromeda ETB wallet?',
      answer:
          'Go to Account -> My Wallet -> Top Up Wallet, choose an amount (or tap 50, 100, 200, 500, or 1,000 ETB), select Telebirr or another active payment gateway, complete checkout, and verify the transaction.',
    ),
    SupportFaqItem(
      category: 'Wallet & Payments',
      question: 'What if my Telebirr top-up shows Pending?',
      answer:
          'Open Transaction History, select the pending transaction, and tap "Verify Transaction Status" so Shiromeda re-checks directly with the payment gateway.',
    ),
    SupportFaqItem(
      category: 'Product Posting',
      question: 'How does the daily free product posting allowance work?',
      answer:
          'Every account receives 2 free product posts per calendar day, enforced by the Shiromeda backend. After 2/2 free posts are used, additional posts deduct the backend-configured ETB fee from your wallet.',
    ),
    SupportFaqItem(
      category: 'Product Posting',
      question: 'Why was my listing rejected or expired?',
      answer:
          'Open My Products and check the Rejected or Expired tab. Rejected listings display the moderator reason so you can edit and resubmit. Expired listings can be reposted according to daily posting rules.',
    ),
    SupportFaqItem(
      category: 'Account & Security',
      question: 'How do I recover a forgotten password or change my password?',
      answer:
          'Use "Forgot Password?" on the Login screen to verify via 6-digit OTP and set a new password. Signed-in users can update their password under Account -> Change Password.',
    ),
    SupportFaqItem(
      category: 'Privacy & Security',
      question: 'How does Shiromeda protect my credentials and wallet?',
      answer:
          'Access and refresh tokens are stored in encrypted device storage. All wallet balances, top-up verifications, and posting deductions are authorized atomically by the backend server.',
    ),
  ];

  factory SupportConfig.fromJson(Map<String, dynamic> raw) {
    final json = JsonHelpers.unwrapData(raw);
    final rawChannels = json['channels'];
    final rawFaqs = json['faqs'];

    final channels = rawChannels is List && rawChannels.isNotEmpty
        ? rawChannels
            .whereType<Map<String, dynamic>>()
            .map(SupportChannel.fromJson)
            .toList()
        : defaultChannels;

    final faqs = rawFaqs is List && rawFaqs.isNotEmpty
        ? rawFaqs
            .whereType<Map<String, dynamic>>()
            .map(SupportFaqItem.fromJson)
            .toList()
        : defaultFaqs;

    return SupportConfig(channels: channels, faqs: faqs);
  }
}

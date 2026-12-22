import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';

enum NotificationCategoryTab {
  all('all', 'All'),
  unread('unread', 'Unread'),
  orders('orders', 'Orders'),
  messages('messages', 'Messages'),
  wallet('wallet', 'Wallet'),
  products('products', 'Products'),
  promotions('promotions', 'Promotions'),
  system('system', 'System');

  const NotificationCategoryTab(this.value, this.label);
  final String value;
  final String label;
}

enum NotificationType {
  walletTopUp,
  walletTopUpPending,
  walletTransaction,
  productApproved,
  productRejected,
  productSold,
  productStatus,
  newOrder,
  orderUpdate,
  rentalUpdate,
  newMessage,
  securityAlert,
  promotion,
  announcement,
}

@immutable
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.category = 'system',
    this.priority = 'normal',
    this.isRead = false,
    this.targetId,
    this.targetType,
    this.deepLink,
    this.imageUrl,
    this.createdAt,
  });

  final String id;
  final NotificationType type;
  final String category;
  final String priority;
  final String title;
  final String body;
  final bool isRead;
  final String? targetId;
  final String? targetType;
  final String? deepLink;
  final String? imageUrl;
  final DateTime? createdAt;

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    final rawType = JsonHelpers.str(json, ['type']).toLowerCase();
    final type = switch (rawType) {
      'wallet_topup' ||
      'topup_confirmed' ||
      'wallet_topup_success' =>
        NotificationType.walletTopUp,
      'wallet_topup_pending' || 'topup_pending' =>
        NotificationType.walletTopUpPending,
      'wallet_transaction' => NotificationType.walletTransaction,
      'product_approved' ||
      'listing_approved' ||
      'product_published' =>
        NotificationType.productApproved,
      'product_rejected' || 'listing_rejected' =>
        NotificationType.productRejected,
      'product_sold' || 'listing_sold' => NotificationType.productSold,
      'product_status' ||
      'product_submitted' ||
      'product_suspended' ||
      'product_expired' ||
      'product_restored' =>
        NotificationType.productStatus,
      'new_order' => NotificationType.newOrder,
      'order_update' || 'order_status' => NotificationType.orderUpdate,
      'rental_request' || 'rental_update' => NotificationType.rentalUpdate,
      'new_message' || 'chat_message' || 'message_reply' =>
        NotificationType.newMessage,
      'security_alert' ||
      'account_security' ||
      'account_created' ||
      'account_suspended' ||
      'account_restored' =>
        NotificationType.securityAlert,
      'promotional' || 'promotion' || 'special_offer' =>
        NotificationType.promotion,
      _ => NotificationType.announcement,
    };

    return NotificationItem(
      id: JsonHelpers.str(json, ['id', '_id']),
      type: type,
      category: JsonHelpers.str(json, ['category'], 'system').toLowerCase(),
      priority: JsonHelpers.str(json, ['priority'], 'normal').toLowerCase(),
      title: JsonHelpers.str(json, ['title']),
      body: JsonHelpers.str(json, ['body', 'message', 'description']),
      isRead: JsonHelpers.boolean(json, ['isRead', 'is_read', 'read']),
      targetId: JsonHelpers.strOrNull(
        json,
        ['targetId', 'orderId', 'productId', 'conversationId', 'referenceId'],
      ),
      targetType: JsonHelpers.strOrNull(json, ['targetType']),
      deepLink: JsonHelpers.strOrNull(json, ['deepLink', 'deep_link']),
      imageUrl: JsonHelpers.strOrNull(json, ['imageUrl', 'image_url']),
      createdAt: JsonHelpers.dateTime(json, ['createdAt', 'created_at']),
    );
  }

  NotificationItem copyWith({bool? isRead}) {
    return NotificationItem(
      id: id,
      type: type,
      category: category,
      priority: priority,
      title: title,
      body: body,
      isRead: isRead ?? this.isRead,
      targetId: targetId,
      targetType: targetType,
      deepLink: deepLink,
      imageUrl: imageUrl,
      createdAt: createdAt,
    );
  }
}

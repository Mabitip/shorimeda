import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';
import 'product_model.dart';

enum InboxFilter {
  all('all', 'All'),
  unread('unread', 'Unread'),
  archived('archived', 'Archived');

  const InboxFilter(this.value, this.label);
  final String value;
  final String label;
}

@immutable
class ChatParticipant {
  const ChatParticipant({
    required this.id,
    required this.fullName,
    this.avatarUrl,
    this.isVerified = false,
    this.isOnline = false,
    this.lastSeenAt,
  });

  final String id;
  final String fullName;
  final String? avatarUrl;
  final bool isVerified;
  final bool isOnline;
  final DateTime? lastSeenAt;

  factory ChatParticipant.fromJson(Map<String, dynamic> json) {
    return ChatParticipant(
      id: JsonHelpers.str(json, ['id', 'userId']),
      fullName: JsonHelpers.str(json, ['fullName', 'full_name'], 'Shiromeda User'),
      avatarUrl: JsonHelpers.strOrNull(json, ['avatarUrl', 'avatar_url']),
      isVerified: JsonHelpers.boolean(json, ['isVerified', 'is_verified']),
      isOnline: JsonHelpers.boolean(json, ['isOnline', 'is_online']),
      lastSeenAt: JsonHelpers.dateTime(json, ['lastSeenAt', 'last_seen_at']),
    );
  }
}

@immutable
class ChatProductSummary {
  const ChatProductSummary({
    required this.id,
    required this.title,
    required this.price,
    required this.listingType,
    this.rentPeriod,
    this.thumbnailUrl,
    this.status = ProductStatus.active,
  });

  final String id;
  final String title;
  final double price;
  final ListingType listingType;
  final String? rentPeriod;
  final String? thumbnailUrl;
  final ProductStatus status;

  factory ChatProductSummary.fromJson(Map<String, dynamic> json) {
    return ChatProductSummary(
      id: JsonHelpers.str(json, ['id']),
      title: JsonHelpers.str(json, ['title'], 'Shiromeda Product'),
      price: JsonHelpers.dbl(json, ['price']),
      listingType: ListingType.fromString(
        JsonHelpers.strOrNull(json, ['listingType', 'listing_type']),
      ),
      rentPeriod: JsonHelpers.strOrNull(json, ['rentPeriod', 'rent_period']),
      thumbnailUrl: JsonHelpers.strOrNull(json, ['thumbnailUrl', 'thumbnail_url']),
      status: ProductStatus.fromString(JsonHelpers.strOrNull(json, ['status'])),
    );
  }
}

@immutable
class ChatAttachment {
  const ChatAttachment({
    required this.fileUrl,
    this.fileType = 'image/jpeg',
    this.fileSize = 0,
  });

  final String fileUrl;
  final String fileType;
  final int fileSize;

  Map<String, dynamic> toJson() => {
        'fileUrl': fileUrl,
        'fileType': fileType,
        'fileSize': fileSize,
      };

  factory ChatAttachment.fromJson(Map<String, dynamic> json) {
    return ChatAttachment(
      fileUrl: JsonHelpers.str(json, ['fileUrl', 'file_url', 'url']),
      fileType: JsonHelpers.str(json, ['fileType', 'file_type'], 'image/jpeg'),
      fileSize: JsonHelpers.integer(json, ['fileSize', 'file_size']),
    );
  }
}

@immutable
class ChatReplyPreview {
  const ChatReplyPreview({
    required this.id,
    required this.senderId,
    required this.messageText,
  });

  final String id;
  final String senderId;
  final String messageText;

  factory ChatReplyPreview.fromJson(Map<String, dynamic> json) {
    return ChatReplyPreview(
      id: JsonHelpers.str(json, ['id']),
      senderId: JsonHelpers.str(json, ['senderId', 'sender_id']),
      messageText: JsonHelpers.str(json, ['messageText', 'message_text']),
    );
  }
}

@immutable
class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.messageType,
    required this.messageText,
    this.attachments = const [],
    this.replyToMessageId,
    this.replyTo,
    this.clientMessageId,
    this.deliveryStatus = 'sent',
    this.isDeleted = false,
    required this.createdAt,
    this.isPending = false,
    this.hasFailed = false,
    this.localAttachmentPaths = const [],
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String messageType;
  final String messageText;
  final List<ChatAttachment> attachments;
  final String? replyToMessageId;
  final ChatReplyPreview? replyTo;
  final String? clientMessageId;
  final String deliveryStatus;
  final bool isDeleted;
  final DateTime createdAt;
  final bool isPending;
  final bool hasFailed;
  final List<String> localAttachmentPaths;

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final rawAtts = (json['attachments'] as List<dynamic>?) ?? const [];
    final rawReply = json['replyTo'];
    return ChatMessageModel(
      id: JsonHelpers.str(json, ['id']),
      conversationId: JsonHelpers.str(json, ['conversationId', 'conversation_id']),
      senderId: JsonHelpers.str(json, ['senderId', 'sender_id']),
      messageType: JsonHelpers.str(json, ['messageType', 'message_type'], 'text'),
      messageText: JsonHelpers.str(json, ['messageText', 'message_text']),
      attachments: rawAtts
          .whereType<Map<String, dynamic>>()
          .map(ChatAttachment.fromJson)
          .toList(),
      replyToMessageId: JsonHelpers.strOrNull(
        json,
        ['replyToMessageId', 'reply_to_message_id'],
      ),
      replyTo: rawReply is Map<String, dynamic>
          ? ChatReplyPreview.fromJson(rawReply)
          : null,
      clientMessageId: JsonHelpers.strOrNull(
        json,
        ['clientMessageId', 'client_message_id'],
      ),
      deliveryStatus: JsonHelpers.str(
        json,
        ['deliveryStatus', 'delivery_status'],
        'sent',
      ),
      isDeleted: JsonHelpers.boolean(json, ['isDeleted', 'is_deleted']),
      createdAt:
          JsonHelpers.dateTime(json, ['createdAt', 'created_at']) ?? DateTime.now(),
    );
  }
}

@immutable
class ConversationModel {
  const ConversationModel({
    required this.id,
    required this.buyerId,
    required this.vendorId,
    this.productId,
    required this.otherParticipant,
    this.product,
    this.lastMessageText,
    this.lastMessageSenderId,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.muted = false,
    this.archived = false,
    this.blocked = false,
    this.blockedByMe = false,
  });

  final String id;
  final String buyerId;
  final String vendorId;
  final String? productId;
  final ChatParticipant otherParticipant;
  final ChatProductSummary? product;
  final String? lastMessageText;
  final String? lastMessageSenderId;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool muted;
  final bool archived;
  final bool blocked;
  final bool blockedByMe;

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    final otherRaw = json['otherParticipant'];
    final prodRaw = json['product'];
    final lastMsgRaw = json['lastMessage'];
    return ConversationModel(
      id: JsonHelpers.str(json, ['id']),
      buyerId: JsonHelpers.str(json, ['buyerId', 'buyer_id']),
      vendorId: JsonHelpers.str(json, ['vendorId', 'vendor_id']),
      productId: JsonHelpers.strOrNull(json, ['productId', 'product_id']),
      otherParticipant: otherRaw is Map<String, dynamic>
          ? ChatParticipant.fromJson(otherRaw)
          : const ChatParticipant(id: '', fullName: 'Shiromeda User'),
      product: prodRaw is Map<String, dynamic>
          ? ChatProductSummary.fromJson(prodRaw)
          : null,
      lastMessageText: lastMsgRaw is Map<String, dynamic>
          ? JsonHelpers.strOrNull(lastMsgRaw, ['messageText', 'message_text'])
          : null,
      lastMessageSenderId: lastMsgRaw is Map<String, dynamic>
          ? JsonHelpers.strOrNull(lastMsgRaw, ['senderId', 'sender_id'])
          : null,
      lastMessageAt:
          JsonHelpers.dateTime(json, ['lastMessageAt', 'last_message_at']),
      unreadCount: JsonHelpers.integer(json, ['unreadCount', 'unread_count']),
      muted: JsonHelpers.boolean(json, ['muted']),
      archived: JsonHelpers.boolean(json, ['archived']),
      blocked: JsonHelpers.boolean(json, ['blocked']),
      blockedByMe: JsonHelpers.boolean(json, ['blockedByMe']),
    );
  }
}

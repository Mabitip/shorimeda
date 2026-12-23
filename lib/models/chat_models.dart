import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';
import 'product_model.dart';

enum InboxFilter {
  all('all', 'All'),
  unread('unread', 'Unread'),
  rent('rent', 'Rent'),
  buy('buy', 'Buy'),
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
    this.availabilityStatus,
  });

  final String id;
  final String title;
  final double price;
  final ListingType listingType;
  final String? rentPeriod;
  final String? thumbnailUrl;
  final ProductStatus status;
  final String? availabilityStatus;

  bool get isAvailable {
    final avail = (availabilityStatus ?? '').toLowerCase();
    if (avail == 'sold' || avail == 'unavailable' || avail == 'rented') {
      return false;
    }
    return status == ProductStatus.active;
  }

  String get availabilityLabel {
    final avail = (availabilityStatus ?? '').trim();
    if (avail.isNotEmpty) {
      final lower = avail.toLowerCase();
      if (lower == 'available') return 'Available';
      if (lower == 'rented') return 'Currently Rented';
      if (lower == 'sold') return 'Sold Out';
      if (lower == 'unavailable') return 'Unavailable';
    }
    if (status == ProductStatus.sold) return 'Sold Out';
    if (status == ProductStatus.expired) return 'Expired';
    if (status != ProductStatus.active) return 'Unavailable';
    return 'Available';
  }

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
      availabilityStatus: JsonHelpers.strOrNull(
        json,
        ['availabilityStatus', 'availability_status'],
      ),
    );
  }
}

@immutable
class ChatAttachment {
  const ChatAttachment({
    required this.fileUrl,
    this.fileType = 'image/jpeg',
    this.fileSize = 0,
    this.fileName,
    this.thumbnailUrl,
    this.durationSeconds,
  });

  final String fileUrl;
  final String fileType;
  final int fileSize;
  final String? fileName;
  final String? thumbnailUrl;
  final int? durationSeconds;

  bool get isImage => fileType.toLowerCase().startsWith('image/');
  bool get isVideo => fileType.toLowerCase().startsWith('video/');
  bool get isVoice =>
      fileType.toLowerCase().startsWith('audio/') || durationSeconds != null;
  bool get isDocument => !isImage && !isVideo && !isVoice;

  String get displayFileName {
    if (fileName != null && fileName!.trim().isNotEmpty) {
      return fileName!.trim();
    }
    final clean = fileUrl.split('?').first;
    final last = clean.split('/').where((s) => s.isNotEmpty).lastOrNull;
    return last ?? 'Attachment';
  }

  Map<String, dynamic> toJson() => {
        'fileUrl': fileUrl,
        'fileType': fileType,
        'fileSize': fileSize,
        if (fileName != null) 'fileName': fileName,
        if (thumbnailUrl != null) 'thumbnailUrl': thumbnailUrl,
        if (durationSeconds != null) 'durationSeconds': durationSeconds,
      };

  factory ChatAttachment.fromJson(Map<String, dynamic> json) {
    final dur = JsonHelpers.integer(json, ['durationSeconds', 'duration_seconds']);
    return ChatAttachment(
      fileUrl: JsonHelpers.str(json, ['fileUrl', 'file_url', 'url']),
      fileType: JsonHelpers.str(json, ['fileType', 'file_type'], 'image/jpeg'),
      fileSize: JsonHelpers.integer(json, ['fileSize', 'file_size']),
      fileName: JsonHelpers.strOrNull(json, ['fileName', 'file_name', 'name']),
      thumbnailUrl: JsonHelpers.strOrNull(json, ['thumbnailUrl', 'thumbnail_url']),
      durationSeconds: dur > 0 ? dur : null,
    );
  }
}

@immutable
class ChatReaction {
  const ChatReaction({
    required this.reaction,
    this.count = 1,
    this.reactedByMe = false,
  });

  final String reaction;
  final int count;
  final bool reactedByMe;

  factory ChatReaction.fromJson(Map<String, dynamic> json) {
    return ChatReaction(
      reaction: JsonHelpers.str(json, ['reaction']),
      count: JsonHelpers.integer(json, ['count'], 1),
      reactedByMe: JsonHelpers.boolean(json, ['reactedByMe', 'reacted_by_me']),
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
    this.isPinned = false,
    this.forwardedFromId,
    this.editedAt,
    this.reactions = const [],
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
  final bool isPinned;
  final String? forwardedFromId;
  final DateTime? editedAt;
  final List<ChatReaction> reactions;
  final DateTime createdAt;
  final bool isPending;
  final bool hasFailed;
  final List<String> localAttachmentPaths;

  bool get isEdited => editedAt != null;
  bool get isForwarded => forwardedFromId != null && forwardedFromId!.isNotEmpty;

  ChatMessageModel copyWith({
    String? id,
    String? messageText,
    List<ChatAttachment>? attachments,
    String? deliveryStatus,
    bool? isDeleted,
    bool? isPinned,
    DateTime? editedAt,
    List<ChatReaction>? reactions,
    bool? isPending,
    bool? hasFailed,
  }) {
    return ChatMessageModel(
      id: id ?? this.id,
      conversationId: conversationId,
      senderId: senderId,
      messageType: messageType,
      messageText: messageText ?? this.messageText,
      attachments: attachments ?? this.attachments,
      replyToMessageId: replyToMessageId,
      replyTo: replyTo,
      clientMessageId: clientMessageId,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      isDeleted: isDeleted ?? this.isDeleted,
      isPinned: isPinned ?? this.isPinned,
      forwardedFromId: forwardedFromId,
      editedAt: editedAt ?? this.editedAt,
      reactions: reactions ?? this.reactions,
      createdAt: createdAt,
      isPending: isPending ?? this.isPending,
      hasFailed: hasFailed ?? this.hasFailed,
      localAttachmentPaths: localAttachmentPaths,
    );
  }

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final rawAtts = (json['attachments'] as List<dynamic>?) ?? const [];
    final rawReactions = (json['reactions'] as List<dynamic>?) ?? const [];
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
      isPinned: JsonHelpers.boolean(json, ['isPinned', 'is_pinned']),
      forwardedFromId: JsonHelpers.strOrNull(
        json,
        ['forwardedFromId', 'forwarded_from_id'],
      ),
      editedAt: JsonHelpers.dateTime(json, ['editedAt', 'edited_at']),
      reactions: rawReactions
          .whereType<Map<String, dynamic>>()
          .map(ChatReaction.fromJson)
          .toList(),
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
    this.isPinned = false,
    this.markedUnread = false,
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
  final bool isPinned;
  final bool markedUnread;

  ConversationModel copyWith({
    int? unreadCount,
    bool? muted,
    bool? archived,
    bool? blocked,
    bool? blockedByMe,
    bool? isPinned,
    bool? markedUnread,
    String? lastMessageText,
    DateTime? lastMessageAt,
  }) {
    return ConversationModel(
      id: id,
      buyerId: buyerId,
      vendorId: vendorId,
      productId: productId,
      otherParticipant: otherParticipant,
      product: product,
      lastMessageText: lastMessageText ?? this.lastMessageText,
      lastMessageSenderId: lastMessageSenderId,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
      muted: muted ?? this.muted,
      archived: archived ?? this.archived,
      blocked: blocked ?? this.blocked,
      blockedByMe: blockedByMe ?? this.blockedByMe,
      isPinned: isPinned ?? this.isPinned,
      markedUnread: markedUnread ?? this.markedUnread,
    );
  }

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
      isPinned: JsonHelpers.boolean(json, ['isPinned', 'is_pinned']),
      markedUnread: JsonHelpers.boolean(json, ['markedUnread', 'marked_unread']),
    );
  }
}

@immutable
class SavedReplyModel {
  const SavedReplyModel({
    required this.id,
    required this.title,
    required this.content,
    this.isDefault = false,
    this.createdAt,
  });

  final String id;
  final String title;
  final String content;
  final bool isDefault;
  final DateTime? createdAt;

  factory SavedReplyModel.fromJson(Map<String, dynamic> json) {
    return SavedReplyModel(
      id: JsonHelpers.str(json, ['id']),
      title: JsonHelpers.str(json, ['title']),
      content: JsonHelpers.str(json, ['content']),
      isDefault: JsonHelpers.boolean(json, ['isDefault', 'is_default']),
      createdAt: JsonHelpers.dateTime(json, ['createdAt', 'created_at']),
    );
  }
}

@immutable
class ChatPrivacySettings {
  const ChatPrivacySettings({
    this.showOnlineStatus = true,
    this.showLastSeen = true,
    this.readReceiptsEnabled = true,
    this.allowMessagesFrom = 'everyone',
  });

  final bool showOnlineStatus;
  final bool showLastSeen;
  final bool readReceiptsEnabled;
  final String allowMessagesFrom;

  ChatPrivacySettings copyWith({
    bool? showOnlineStatus,
    bool? showLastSeen,
    bool? readReceiptsEnabled,
    String? allowMessagesFrom,
  }) {
    return ChatPrivacySettings(
      showOnlineStatus: showOnlineStatus ?? this.showOnlineStatus,
      showLastSeen: showLastSeen ?? this.showLastSeen,
      readReceiptsEnabled: readReceiptsEnabled ?? this.readReceiptsEnabled,
      allowMessagesFrom: allowMessagesFrom ?? this.allowMessagesFrom,
    );
  }

  factory ChatPrivacySettings.fromJson(Map<String, dynamic> json) {
    return ChatPrivacySettings(
      showOnlineStatus:
          JsonHelpers.boolean(json, ['showOnlineStatus', 'show_online_status'], true),
      showLastSeen:
          JsonHelpers.boolean(json, ['showLastSeen', 'show_last_seen'], true),
      readReceiptsEnabled: JsonHelpers.boolean(
        json,
        ['readReceiptsEnabled', 'read_receipts_enabled'],
        true,
      ),
      allowMessagesFrom: JsonHelpers.str(
        json,
        ['allowMessagesFrom', 'allow_messages_from'],
        'everyone',
      ),
    );
  }
}

@immutable
class BlockedUserModel {
  const BlockedUserModel({
    required this.userId,
    required this.fullName,
    this.avatarUrl,
    this.blockedAt,
  });

  final String userId;
  final String fullName;
  final String? avatarUrl;
  final DateTime? blockedAt;

  factory BlockedUserModel.fromJson(Map<String, dynamic> json) {
    return BlockedUserModel(
      userId: JsonHelpers.str(json, ['userId', 'user_id', 'id']),
      fullName: JsonHelpers.str(json, ['fullName', 'full_name'], 'Shiromeda User'),
      avatarUrl: JsonHelpers.strOrNull(json, ['avatarUrl', 'avatar_url']),
      blockedAt: JsonHelpers.dateTime(json, ['blockedAt', 'blocked_at']),
    );
  }
}

@immutable
class ChatSseEvent {
  const ChatSseEvent({
    required this.event,
    required this.data,
  });

  final String event;
  final Map<String, dynamic> data;
}

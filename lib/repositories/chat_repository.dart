import 'dart:io';
import 'package:dio/dio.dart';
import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/services/image_compression_service.dart';
import '../core/storage/local_cache_service.dart';
import '../core/utils/json_helpers.dart';
import '../models/chat_models.dart';

class ChatMessagesPage {
  const ChatMessagesPage({
    required this.items,
    required this.otherTyping,
    this.otherLastReadAt,
    required this.hasMore,
  });

  final List<ChatMessageModel> items;
  final bool otherTyping;
  final DateTime? otherLastReadAt;
  final bool hasMore;
}

class ChatRepository {
  ChatRepository({
    required ApiClient apiClient,
    required this.imageService,
    required LocalCacheService cacheService,
  })  : _api = apiClient,
        _cache = cacheService;

  final ApiClient _api;
  final ImageCompressionService imageService;
  final LocalCacheService _cache;

  Future<ConversationModel> startOrGetConversation({
    required String productId,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.conversations,
      data: {'productId': productId},
    );
    return ConversationModel.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<ConversationModel> fetchConversation(String conversationId) async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.conversationDetail(conversationId),
    );
    return ConversationModel.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<List<ConversationModel>> fetchConversations({
    InboxFilter filter = InboxFilter.all,
    String search = '',
    int page = 1,
  }) async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.conversations,
      queryParameters: {
        'filter': filter.value,
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
        'limit': 25,
      },
    );
    final raw = JsonHelpers.unwrapData(res.data);
    final items = (raw['items'] as List<dynamic>?) ?? const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(ConversationModel.fromJson)
        .toList();
  }

  Future<int> fetchUnreadCount() async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.unreadMessageCount,
    );
    final data = JsonHelpers.unwrapData(res.data);
    return JsonHelpers.integer(data, ['unreadCount', 'unread_count']);
  }

  Future<ChatMessagesPage> fetchMessages(
    String conversationId, {
    DateTime? after,
    DateTime? before,
    int limit = 30,
  }) async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.conversationMessages(conversationId),
      queryParameters: {
        if (after != null) 'after': after.toUtc().toIso8601String(),
        if (before != null) 'before': before.toUtc().toIso8601String(),
        'limit': limit,
      },
    );
    final data = JsonHelpers.unwrapData(res.data);
    final rawItems = (data['items'] as List<dynamic>?) ?? const [];
    return ChatMessagesPage(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(ChatMessageModel.fromJson)
          .toList(),
      otherTyping: JsonHelpers.boolean(data, ['otherTyping']),
      otherLastReadAt: JsonHelpers.dateTime(data, ['otherLastReadAt']),
      hasMore: JsonHelpers.boolean(data, ['hasMore']),
    );
  }

  Future<List<ChatAttachment>> uploadChatImages(List<File> files) async {
    final compressed = await imageService.compressMany(files);
    final multipart = await Future.wait(
      compressed.map((f) => MultipartFile.fromFile(f.path)),
    );
    final formData = FormData.fromMap({'files': multipart});
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.uploadChatImages,
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    final data = JsonHelpers.unwrapData(res.data);
    final rawAtts = (data['attachments'] as List<dynamic>?) ?? const [];
    return rawAtts
        .whereType<Map<String, dynamic>>()
        .map(ChatAttachment.fromJson)
        .toList();
  }

  Future<ChatMessageModel> sendMessage({
    required String conversationId,
    required String messageType,
    required String messageText,
    List<ChatAttachment> attachments = const [],
    String? replyToMessageId,
    required String clientMessageId,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.conversationMessages(conversationId),
      data: {
        'messageType': messageType,
        'messageText': messageText,
        'attachments': attachments.map((a) => a.toJson()).toList(),
        'replyToMessageId': ?replyToMessageId,
        'clientMessageId': clientMessageId,
      },
    );
    return ChatMessageModel.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<void> markConversationRead(String conversationId) async {
    await _api.patch<void>(ApiEndpoints.markConversationRead(conversationId));
  }

  Future<ConversationModel> updateConversationState(
    String conversationId, {
    bool? muted,
    bool? archived,
    bool? blocked,
    bool? isTyping,
  }) async {
    final res = await _api.patch<Map<String, dynamic>>(
      ApiEndpoints.conversationDetail(conversationId),
      data: {
        'muted': ?muted,
        'archived': ?archived,
        'blocked': ?blocked,
        'isTyping': ?isTyping,
      },
    );
    return ConversationModel.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<void> deleteOwnMessage({
    required String conversationId,
    required String messageId,
  }) async {
    await _api.delete<void>(
      ApiEndpoints.deleteConversationMessage(conversationId, messageId),
    );
  }

  Future<void> reportConversation({
    required String conversationId,
    String? messageId,
    required String reason,
    String? details,
  }) async {
    await _api.post<void>(
      ApiEndpoints.reportConversation(conversationId),
      data: {
        'messageId': ?messageId,
        'reason': reason,
        if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
      },
    );
  }

  List<Map<String, dynamic>> getPendingQueue(String conversationId) =>
      _cache.getPendingChatMessages(conversationId);

  Future<void> savePendingQueue(
    String conversationId,
    List<Map<String, dynamic>> items,
  ) =>
      _cache.savePendingChatMessages(conversationId, items);
}

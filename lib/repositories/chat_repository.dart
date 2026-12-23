import 'dart:async';
import 'dart:convert';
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

  static const _imageExtensions = {'jpg', 'jpeg', 'png', 'webp', 'heic', 'gif'};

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
        'limit': 30,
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
    String? query,
    int limit = 30,
  }) async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.conversationMessages(conversationId),
      queryParameters: {
        if (after != null) 'after': after.toUtc().toIso8601String(),
        if (before != null) 'before': before.toUtc().toIso8601String(),
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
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

  Future<List<ChatAttachment>> uploadChatImages(List<File> files) =>
      uploadChatAttachments(files);

  Future<List<ChatAttachment>> uploadChatAttachments(
    List<File> files, {
    int? durationSeconds,
    void Function(double progress)? onProgress,
  }) async {
    final imageFiles = <File>[];
    final otherFiles = <File>[];

    for (final file in files) {
      final ext = file.path.split('.').last.toLowerCase();
      if (_imageExtensions.contains(ext)) {
        imageFiles.add(file);
      } else {
        otherFiles.add(file);
      }
    }

    final compressedImages =
        imageFiles.isNotEmpty ? await imageService.compressMany(imageFiles) : <File>[];
    final readyFiles = <File>[...compressedImages, ...otherFiles];

    final multipart = await Future.wait(
      readyFiles.map(
        (f) => MultipartFile.fromFile(
          f.path,
          filename: f.uri.pathSegments.isNotEmpty
              ? f.uri.pathSegments.last
              : 'attachment',
        ),
      ),
    );
    final formData = FormData.fromMap({
      'files': multipart,
      if (durationSeconds != null && durationSeconds > 0)
        'durationSeconds': durationSeconds.toString(),
    });
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.uploadChatImages,
      data: formData,
      onSendProgress: (sent, total) {
        if (total > 0 && onProgress != null) {
          onProgress((sent / total).clamp(0.0, 1.0));
        }
      },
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

  Future<ChatMessageModel> editMessage({
    required String conversationId,
    required String messageId,
    required String messageText,
  }) async {
    final res = await _api.patch<Map<String, dynamic>>(
      ApiEndpoints.conversationMessageDetail(conversationId, messageId),
      data: {'messageText': messageText},
    );
    return ChatMessageModel.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<ChatMessageModel> pinMessage({
    required String conversationId,
    required String messageId,
    required bool isPinned,
  }) async {
    final res = await _api.patch<Map<String, dynamic>>(
      ApiEndpoints.conversationMessageDetail(conversationId, messageId),
      data: {'isPinned': isPinned},
    );
    return ChatMessageModel.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<ChatMessageModel> toggleReaction({
    required String conversationId,
    required String messageId,
    required String reaction,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.conversationMessageReactions(conversationId, messageId),
      data: {'reaction': reaction},
    );
    return ChatMessageModel.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<ChatMessageModel> forwardMessage({
    required String sourceConversationId,
    required String messageId,
    required String targetConversationId,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.conversationMessageForward(sourceConversationId, messageId),
      data: {'targetConversationId': targetConversationId},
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
    bool? pinned,
    bool? markedUnread,
  }) async {
    final res = await _api.patch<Map<String, dynamic>>(
      ApiEndpoints.conversationDetail(conversationId),
      data: {
        'muted': ?muted,
        'archived': ?archived,
        'blocked': ?blocked,
        'isTyping': ?isTyping,
        'pinned': ?pinned,
        'markedUnread': ?markedUnread,
      },
    );
    return ConversationModel.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<void> deleteConversation(String conversationId) async {
    await _api.delete<void>(ApiEndpoints.conversationDetail(conversationId));
  }

  Future<void> deleteOwnMessage({
    required String conversationId,
    required String messageId,
    String scope = 'everyone',
  }) async {
    await _api.delete<void>(
      ApiEndpoints.deleteConversationMessage(conversationId, messageId),
      queryParameters: {'scope': scope},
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

  Stream<ChatSseEvent> subscribeConversationEvents(
    String conversationId, {
    DateTime? after,
    CancelToken? cancelToken,
  }) async* {
    final response = await _api.dio.get<ResponseBody>(
      ApiEndpoints.conversationEvents(conversationId),
      queryParameters: {
        if (after != null) 'after': after.toUtc().toIso8601String(),
      },
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        receiveTimeout: const Duration(seconds: 60),
        headers: const {'Accept': 'text/event-stream'},
      ),
    );

    final body = response.data;
    if (body == null) return;

    var currentEvent = 'message';
    final dataLines = <String>[];

    final lines = body.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in lines) {
      if (line.isEmpty) {
        if (dataLines.isNotEmpty) {
          final payloadStr = dataLines.join('\n');
          dataLines.clear();
          try {
            final decoded = jsonDecode(payloadStr);
            if (decoded is Map<String, dynamic>) {
              yield ChatSseEvent(event: currentEvent, data: decoded);
            }
          } catch (_) {}
          currentEvent = 'message';
        }
        continue;
      }
      if (line.startsWith(':')) continue;
      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trim());
      }
    }
  }

  Future<List<SavedReplyModel>> fetchSavedReplies() async {
    final res = await _api.get<Map<String, dynamic>>(ApiEndpoints.chatSavedReplies);
    final raw = JsonHelpers.unwrapData(res.data);
    final items = (raw['items'] as List<dynamic>?) ?? const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(SavedReplyModel.fromJson)
        .toList();
  }

  Future<SavedReplyModel> createSavedReply({
    required String title,
    required String content,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.chatSavedReplies,
      data: {'title': title.trim(), 'content': content.trim()},
    );
    return SavedReplyModel.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<void> deleteSavedReply(String id) async {
    await _api.delete<void>(ApiEndpoints.deleteChatSavedReply(id));
  }

  Future<ChatPrivacySettings> fetchPrivacySettings() async {
    final res = await _api.get<Map<String, dynamic>>(ApiEndpoints.chatPrivacy);
    return ChatPrivacySettings.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<ChatPrivacySettings> updatePrivacySettings(
    ChatPrivacySettings settings,
  ) async {
    final res = await _api.patch<Map<String, dynamic>>(
      ApiEndpoints.chatPrivacy,
      data: {
        'showOnlineStatus': settings.showOnlineStatus,
        'showLastSeen': settings.showLastSeen,
        'readReceiptsEnabled': settings.readReceiptsEnabled,
        'allowMessagesFrom': settings.allowMessagesFrom,
      },
    );
    return ChatPrivacySettings.fromJson(JsonHelpers.unwrapData(res.data));
  }

  Future<List<BlockedUserModel>> fetchBlockedUsers() async {
    final res = await _api.get<Map<String, dynamic>>(ApiEndpoints.chatBlockedUsers);
    final raw = JsonHelpers.unwrapData(res.data);
    final items = (raw['items'] as List<dynamic>?) ?? const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(BlockedUserModel.fromJson)
        .toList();
  }

  Future<void> setUserBlocked({
    required String userId,
    required bool blocked,
  }) async {
    await _api.patch<void>(
      ApiEndpoints.chatBlockUser(userId),
      data: {'blocked': blocked},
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

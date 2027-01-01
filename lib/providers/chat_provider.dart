import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../core/network/api_exception.dart';
import '../core/utils/local_media_helper.dart';
import '../models/chat_models.dart';
import '../repositories/chat_repository.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

/// Tracks the conversation currently open on screen so foreground push banners
/// do not interrupt an active chat thread.
final activeConversationIdProvider =
    NotifierProvider<ActiveConversationIdNotifier, String?>(
  ActiveConversationIdNotifier.new,
);

class ActiveConversationIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setActive(String? id) {
    state = id;
  }
}

class InboxState {
  const InboxState({
    this.conversations = const [],
    this.filter = InboxFilter.all,
    this.search = '',
    this.unreadTotal = 0,
    this.isLoading = false,
    this.error,
  });

  final List<ConversationModel> conversations;
  final InboxFilter filter;
  final String search;
  final int unreadTotal;
  final bool isLoading;
  final String? error;

  InboxState copyWith({
    List<ConversationModel>? conversations,
    InboxFilter? filter,
    String? search,
    int? unreadTotal,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return InboxState(
      conversations: conversations ?? this.conversations,
      filter: filter ?? this.filter,
      search: search ?? this.search,
      unreadTotal: unreadTotal ?? this.unreadTotal,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final inboxProvider = NotifierProvider<InboxNotifier, InboxState>(
  InboxNotifier.new,
);

class InboxNotifier extends Notifier<InboxState> {
  Timer? _pollTimer;
  Timer? _searchDebounce;

  @override
  InboxState build() {
    ref.onDispose(() {
      _pollTimer?.cancel();
      _searchDebounce?.cancel();
    });

    final auth = ref.watch(authProvider);
    if (auth.isAuthenticated) {
      Future.microtask(() {
        loadConversations();
        refreshUnreadCount();
      });
      _startAdaptivePoll();
    } else {
      _pollTimer?.cancel();
    }
    return const InboxState();
  }

  void _startAdaptivePoll() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (ref.read(authProvider).isAuthenticated) {
        refreshUnreadCount();
      }
    });
  }

  Future<void> refreshUnreadCount() async {
    if (!ref.read(authProvider).isAuthenticated) return;
    try {
      final count = await ref.read(chatRepositoryProvider).fetchUnreadCount();
      state = state.copyWith(unreadTotal: count);
    } catch (_) {}
  }

  Future<void> loadConversations() async {
    if (!ref.read(authProvider).isAuthenticated) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final items = await ref.read(chatRepositoryProvider).fetchConversations(
            filter: state.filter,
            search: state.search,
          );
      state = state.copyWith(conversations: items, isLoading: false);
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    }
  }

  void setFilter(InboxFilter filter) {
    if (state.filter == filter) return;
    state = state.copyWith(filter: filter);
    loadConversations();
  }

  void onSearchChanged(String val) {
    state = state.copyWith(search: val);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), loadConversations);
  }

  Future<ConversationModel?> openProductChat(String productId) async {
    try {
      final conv = await ref
          .read(chatRepositoryProvider)
          .startOrGetConversation(productId: productId);
      await loadConversations();
      return conv;
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
      return null;
    }
  }

  Future<void> togglePinConversation(ConversationModel conv) async {
    try {
      await ref.read(chatRepositoryProvider).updateConversationState(
            conv.id,
            pinned: !conv.isPinned,
          );
      await loadConversations();
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  Future<void> toggleMarkUnread(ConversationModel conv) async {
    final next = !(conv.markedUnread || conv.unreadCount > 0);
    try {
      await ref.read(chatRepositoryProvider).updateConversationState(
            conv.id,
            markedUnread: next,
          );
      await Future.wait([loadConversations(), refreshUnreadCount()]);
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  Future<void> toggleMuteConversation(ConversationModel conv) async {
    try {
      await ref.read(chatRepositoryProvider).updateConversationState(
            conv.id,
            muted: !conv.muted,
          );
      await loadConversations();
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  Future<void> toggleArchiveConversation(ConversationModel conv) async {
    try {
      await ref.read(chatRepositoryProvider).updateConversationState(
            conv.id,
            archived: !conv.archived,
          );
      await loadConversations();
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  Future<void> deleteConversation(String conversationId) async {
    try {
      await ref.read(chatRepositoryProvider).deleteConversation(conversationId);
      state = state.copyWith(
        conversations:
            state.conversations.where((c) => c.id != conversationId).toList(),
      );
      await refreshUnreadCount();
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }
}

final savedRepliesProvider =
    NotifierProvider<SavedRepliesNotifier, AsyncValue<List<SavedReplyModel>>>(
  SavedRepliesNotifier.new,
);

class SavedRepliesNotifier extends Notifier<AsyncValue<List<SavedReplyModel>>> {
  @override
  AsyncValue<List<SavedReplyModel>> build() {
    final auth = ref.watch(authProvider);
    if (auth.isAuthenticated) {
      Future.microtask(load);
    }
    return const AsyncValue.loading();
  }

  Future<void> load() async {
    if (!ref.read(authProvider).isAuthenticated) return;
    try {
      final items = await ref.read(chatRepositoryProvider).fetchSavedReplies();
      state = AsyncValue.data(items);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> addReply({required String title, required String content}) async {
    final created = await ref
        .read(chatRepositoryProvider)
        .createSavedReply(title: title, content: content);
    final current = state.value ?? const [];
    state = AsyncValue.data([created, ...current]);
  }

  Future<void> deleteReply(String id) async {
    await ref.read(chatRepositoryProvider).deleteSavedReply(id);
    final current = state.value ?? const [];
    state = AsyncValue.data(current.where((r) => r.id != id).toList());
  }
}

final chatPrivacyProvider =
    NotifierProvider<ChatPrivacyNotifier, AsyncValue<ChatPrivacySettings>>(
  ChatPrivacyNotifier.new,
);

class ChatPrivacyNotifier extends Notifier<AsyncValue<ChatPrivacySettings>> {
  @override
  AsyncValue<ChatPrivacySettings> build() {
    final auth = ref.watch(authProvider);
    if (auth.isAuthenticated) {
      Future.microtask(load);
    }
    return const AsyncValue.loading();
  }

  Future<void> load() async {
    try {
      final data = await ref.read(chatRepositoryProvider).fetchPrivacySettings();
      state = AsyncValue.data(data);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateSettings(ChatPrivacySettings next) async {
    state = AsyncValue.data(next);
    try {
      final saved =
          await ref.read(chatRepositoryProvider).updatePrivacySettings(next);
      state = AsyncValue.data(saved);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final blockedUsersProvider =
    NotifierProvider<BlockedUsersNotifier, AsyncValue<List<BlockedUserModel>>>(
  BlockedUsersNotifier.new,
);

class BlockedUsersNotifier extends Notifier<AsyncValue<List<BlockedUserModel>>> {
  @override
  AsyncValue<List<BlockedUserModel>> build() {
    final auth = ref.watch(authProvider);
    if (auth.isAuthenticated) {
      Future.microtask(load);
    }
    return const AsyncValue.loading();
  }

  Future<void> load() async {
    try {
      final list = await ref.read(chatRepositoryProvider).fetchBlockedUsers();
      state = AsyncValue.data(list);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> unblock(String userId) async {
    await ref
        .read(chatRepositoryProvider)
        .setUserBlocked(userId: userId, blocked: false);
    final current = state.value ?? const [];
    state = AsyncValue.data(current.where((u) => u.userId != userId).toList());
    ref.read(inboxProvider.notifier).loadConversations();
  }
}

class ChatThreadState {
  const ChatThreadState({
    this.conversation,
    this.messages = const [],
    this.searchResults,
    this.searchQuery = '',
    this.otherTyping = false,
    this.otherLastReadAt,
    this.isLoading = true,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.isSseConnected = false,
    this.uploadProgress,
    this.replyTo,
    this.editingMessage,
    this.error,
  });

  final ConversationModel? conversation;
  final List<ChatMessageModel> messages;
  final List<ChatMessageModel>? searchResults;
  final String searchQuery;
  final bool otherTyping;
  final DateTime? otherLastReadAt;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final bool isSseConnected;
  final double? uploadProgress;
  final ChatMessageModel? replyTo;
  final ChatMessageModel? editingMessage;
  final String? error;

  List<ChatMessageModel> get displayMessages => searchResults ?? messages;
  List<ChatMessageModel> get pinnedMessages =>
      messages.where((m) => m.isPinned && !m.isDeleted).toList();

  ChatThreadState copyWith({
    ConversationModel? conversation,
    List<ChatMessageModel>? messages,
    List<ChatMessageModel>? searchResults,
    bool clearSearchResults = false,
    String? searchQuery,
    bool? otherTyping,
    DateTime? otherLastReadAt,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    bool? isSseConnected,
    double? uploadProgress,
    bool clearUploadProgress = false,
    ChatMessageModel? replyTo,
    bool clearReplyTo = false,
    ChatMessageModel? editingMessage,
    bool clearEditingMessage = false,
    String? error,
    bool clearError = false,
  }) {
    return ChatThreadState(
      conversation: conversation ?? this.conversation,
      messages: messages ?? this.messages,
      searchResults:
          clearSearchResults ? null : (searchResults ?? this.searchResults),
      searchQuery: searchQuery ?? this.searchQuery,
      otherTyping: otherTyping ?? this.otherTyping,
      otherLastReadAt: otherLastReadAt ?? this.otherLastReadAt,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      isSseConnected: isSseConnected ?? this.isSseConnected,
      uploadProgress:
          clearUploadProgress ? null : (uploadProgress ?? this.uploadProgress),
      replyTo: clearReplyTo ? null : (replyTo ?? this.replyTo),
      editingMessage:
          clearEditingMessage ? null : (editingMessage ?? this.editingMessage),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final chatThreadProvider = NotifierProvider.family<ChatThreadNotifier,
    ChatThreadState, String>(ChatThreadNotifier.new);

class ChatThreadNotifier extends Notifier<ChatThreadState> {
  ChatThreadNotifier(this.conversationId);

  final String conversationId;
  final _uuid = const Uuid();
  Timer? _fallbackPollTimer;
  Timer? _typingClearTimer;
  Timer? _sseReconnectTimer;
  CancelToken? _sseCancelToken;
  StreamSubscription<ChatSseEvent>? _sseSub;
  bool _isForeground = true;
  bool _disposed = false;
  int _sseRetryAttempt = 0;

  @override
  ChatThreadState build() {
    ref.onDispose(() {
      _disposed = true;
      _fallbackPollTimer?.cancel();
      _typingClearTimer?.cancel();
      _sseReconnectTimer?.cancel();
      _stopSseStream();
    });
    Future.microtask(loadInitial);
    return const ChatThreadState();
  }

  void setAppLifecycleState(AppLifecycleState lifecycle) {
    final active = lifecycle == AppLifecycleState.resumed;
    if (active == _isForeground) return;
    _isForeground = active;
    if (active) {
      pollIncremental();
      _startSseStream();
    } else {
      _fallbackPollTimer?.cancel();
      _sseReconnectTimer?.cancel();
      _stopSseStream();
    }
  }

  void _scheduleFallbackPolling({bool sseHealthy = false}) {
    _fallbackPollTimer?.cancel();
    if (!_isForeground || _disposed) return;
    // When SSE is active we poll only lightly every 18s for resilience;
    // when SSE is unavailable/disconnected we poll every 4s.
    final interval =
        sseHealthy ? const Duration(seconds: 18) : const Duration(seconds: 4);
    _fallbackPollTimer = Timer.periodic(interval, (_) {
      pollIncremental();
    });
  }

  void _stopSseStream() {
    _sseSub?.cancel();
    _sseSub = null;
    _sseCancelToken?.cancel('thread paused or disposed');
    _sseCancelToken = null;
    if (!_disposed && state.isSseConnected) {
      state = state.copyWith(isSseConnected: false);
    }
  }

  void _startSseStream() {
    if (_disposed || !_isForeground || kIsWeb) {
      // On web, browser EventSource/Dio streaming buffers differently; fallback polling handles cleanly.
      _scheduleFallbackPolling(sseHealthy: false);
      return;
    }
    if (!ref.read(authProvider).isAuthenticated) return;

    _stopSseStream();
    final cancelToken = CancelToken();
    _sseCancelToken = cancelToken;

    final confirmed =
        state.messages.where((m) => !m.isPending && !m.hasFailed).toList();
    final after = confirmed.isNotEmpty
        ? confirmed.last.createdAt.subtract(const Duration(seconds: 2))
        : null;

    final stream = ref.read(chatRepositoryProvider).subscribeConversationEvents(
          conversationId,
          after: after,
          cancelToken: cancelToken,
        );

    _sseSub = stream.listen(
      (event) {
        if (_disposed) return;
        _sseRetryAttempt = 0;
        if (!state.isSseConnected) {
          state = state.copyWith(isSseConnected: true);
          _scheduleFallbackPolling(sseHealthy: true);
        }
        _handleSseEvent(event);
      },
      onError: (_) {
        if (_disposed) return;
        state = state.copyWith(isSseConnected: false);
        _scheduleFallbackPolling(sseHealthy: false);
        _scheduleSseReconnect();
      },
      onDone: () {
        if (_disposed) return;
        state = state.copyWith(isSseConnected: false);
        if (_isForeground) {
          _scheduleSseReconnect(immediate: true);
        }
      },
      cancelOnError: true,
    );

    _scheduleFallbackPolling(sseHealthy: state.isSseConnected);
  }

  void _scheduleSseReconnect({bool immediate = false}) {
    _sseReconnectTimer?.cancel();
    if (_disposed || !_isForeground) return;
    final delaySeconds = immediate ? 1 : (1 << _sseRetryAttempt).clamp(1, 16);
    _sseRetryAttempt = (_sseRetryAttempt + 1).clamp(0, 4);
    _sseReconnectTimer = Timer(Duration(seconds: delaySeconds), _startSseStream);
  }

  void _handleSseEvent(ChatSseEvent event) {
    if (event.event == 'messages') {
      final rawItems = (event.data['items'] as List<dynamic>?) ?? const [];
      final incoming = rawItems
          .whereType<Map<String, dynamic>>()
          .map(ChatMessageModel.fromJson)
          .toList();
      if (incoming.isNotEmpty) {
        state = state.copyWith(
          messages: _mergeMessages(state.messages, incoming),
        );
        markRead();
      }
    } else if (event.event == 'presence') {
      final typing = event.data['otherTyping'] == true;
      final readIso = event.data['otherLastReadAt']?.toString();
      state = state.copyWith(
        otherTyping: typing,
        otherLastReadAt:
            readIso != null ? DateTime.tryParse(readIso) : state.otherLastReadAt,
      );
    }
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final repo = ref.read(chatRepositoryProvider);
    try {
      final results = await Future.wait([
        repo.fetchConversation(conversationId),
        repo.fetchMessages(conversationId, limit: 30),
      ]);
      final conv = results[0] as ConversationModel;
      final page = results[1] as ChatMessagesPage;
      final queued = _loadPendingFromDisk();

      state = state.copyWith(
        conversation: conv,
        messages: _mergeMessages(page.items, queued),
        otherTyping: page.otherTyping,
        otherLastReadAt: page.otherLastReadAt,
        hasMore: page.hasMore,
        isLoading: false,
      );
      await markRead();
      await flushPendingQueue();
      _startSseStream();
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    }
  }

  Future<void> pollIncremental() async {
    if (!ref.read(authProvider).isAuthenticated || state.isLoading || _disposed) {
      return;
    }
    final repo = ref.read(chatRepositoryProvider);
    try {
      final confirmed =
          state.messages.where((m) => !m.isPending && !m.hasFailed).toList();
      final after = confirmed.isNotEmpty
          ? confirmed.last.createdAt.subtract(const Duration(seconds: 2))
          : null;
      final page = await repo.fetchMessages(conversationId, after: after);
      if (page.items.isNotEmpty) {
        final merged = _mergeMessages(state.messages, page.items);
        state = state.copyWith(
          messages: merged,
          otherTyping: page.otherTyping,
          otherLastReadAt: page.otherLastReadAt,
        );
        await markRead();
      } else if (page.otherTyping != state.otherTyping ||
          page.otherLastReadAt != state.otherLastReadAt) {
        state = state.copyWith(
          otherTyping: page.otherTyping,
          otherLastReadAt: page.otherLastReadAt,
        );
      }
    } catch (_) {}
  }

  Future<void> loadOlderMessages() async {
    if (state.isLoadingMore || !state.hasMore || state.messages.isEmpty) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final oldest = state.messages.first.createdAt;
      final page = await ref
          .read(chatRepositoryProvider)
          .fetchMessages(conversationId, before: oldest, limit: 30);
      state = state.copyWith(
        messages: _mergeMessages(page.items, state.messages),
        hasMore: page.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> searchMessages(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) {
      clearSearch();
      return;
    }
    state = state.copyWith(searchQuery: clean);
    try {
      final page = await ref
          .read(chatRepositoryProvider)
          .fetchMessages(conversationId, query: clean, limit: 50);
      state = state.copyWith(searchResults: page.items);
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  void clearSearch() {
    state = state.copyWith(clearSearchResults: true, searchQuery: '');
  }

  Future<void> markRead() async {
    try {
      await ref.read(chatRepositoryProvider).markConversationRead(conversationId);
      ref.read(inboxProvider.notifier).refreshUnreadCount();
    } catch (_) {}
  }

  void setReplyTo(ChatMessageModel? message) {
    if (message == null) {
      state = state.copyWith(clearReplyTo: true);
    } else {
      state = state.copyWith(replyTo: message, clearEditingMessage: true);
    }
  }

  void startEditing(ChatMessageModel? message) {
    if (message == null) {
      state = state.copyWith(clearEditingMessage: true);
    } else {
      state = state.copyWith(editingMessage: message, clearReplyTo: true);
    }
  }

  Future<void> submitEditMessage(String newText) async {
    final target = state.editingMessage;
    final clean = newText.trim();
    if (target == null || clean.isEmpty) return;

    state = state.copyWith(clearEditingMessage: true, clearError: true);
    try {
      final updated = await ref.read(chatRepositoryProvider).editMessage(
            conversationId: conversationId,
            messageId: target.id,
            messageText: clean,
          );
      state = state.copyWith(
        messages: _mergeMessages(state.messages, [updated]),
      );
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  DateTime? _lastTypingSentAt;

  void notifyTyping() {
    final now = DateTime.now();
    if (_lastTypingSentAt == null ||
        now.difference(_lastTypingSentAt!).inMilliseconds >= 2000) {
      _lastTypingSentAt = now;
      unawaited(_setTypingFlag(true));
    }
    _typingClearTimer?.cancel();
    _typingClearTimer = Timer(const Duration(seconds: 4), () {
      _lastTypingSentAt = null;
      unawaited(_setTypingFlag(false));
    });
  }

  Future<void> _setTypingFlag(bool isTyping) async {
    try {
      await ref
          .read(chatRepositoryProvider)
          .updateConversationState(conversationId, isTyping: isTyping);
    } catch (_) {}
  }

  Future<void> sendTextOrImages({
    required String text,
    List<File> imageFiles = const [],
  }) async {
    final msgType = imageFiles.length > 1
        ? 'multi_image'
        : (imageFiles.length == 1 ? 'image' : 'text');
    await sendAttachments(
      files: imageFiles,
      messageType: msgType,
      caption: text,
    );
  }

  Future<void> sendAttachments({
    required List<File> files,
    required String messageType,
    String caption = '',
    int? durationSeconds,
  }) async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null || userId.isEmpty) return;
    final cleanText = caption.trim();
    if (cleanText.isEmpty && files.isEmpty) return;

    final clientId = _uuid.v4();
    final reply = state.replyTo;

    final optimistic = ChatMessageModel(
      id: 'local-$clientId',
      conversationId: conversationId,
      senderId: userId,
      messageType: messageType,
      messageText: cleanText,
      replyToMessageId: reply?.id,
      replyTo: reply != null
          ? ChatReplyPreview(
              id: reply.id,
              senderId: reply.senderId,
              messageText: reply.messageText,
            )
          : null,
      clientMessageId: clientId,
      deliveryStatus: 'sending',
      createdAt: DateTime.now(),
      isPending: true,
      localAttachmentPaths: files.map((f) => f.path).toList(),
    );

    state = state.copyWith(
      messages: [...state.messages, optimistic],
      clearReplyTo: true,
      clearError: true,
    );
    await _persistPendingMessage(optimistic);
    await _deliverPending(optimistic, durationSeconds: durationSeconds);
  }

  Future<void> retryFailedMessage(ChatMessageModel msg) async {
    final retrying = msg.copyWith(
      deliveryStatus: 'sending',
      isPending: true,
      hasFailed: false,
    );
    state = state.copyWith(
      messages: state.messages
          .map((m) => m.clientMessageId == msg.clientMessageId ? retrying : m)
          .toList(),
    );
    await _deliverPending(retrying);
  }

  Future<void> _deliverPending(
    ChatMessageModel msg, {
    int? durationSeconds,
  }) async {
    final repo = ref.read(chatRepositoryProvider);
    try {
      var attachments = msg.attachments;
      if (msg.localAttachmentPaths.isNotEmpty && attachments.isEmpty) {
        final files = msg.localAttachmentPaths
            .where(LocalMediaHelper.existsSync)
            .map(File.new)
            .toList();
        if (files.isNotEmpty) {
          attachments = await repo.uploadChatAttachments(
            files,
            durationSeconds: durationSeconds,
            onProgress: (p) {
              if (!_disposed) {
                state = state.copyWith(uploadProgress: p);
              }
            },
          );
          if (!_disposed) {
            state = state.copyWith(clearUploadProgress: true);
          }
        }
      }

      final sent = await repo.sendMessage(
        conversationId: conversationId,
        messageType: msg.messageType,
        messageText: msg.messageText,
        attachments: attachments,
        replyToMessageId: msg.replyToMessageId,
        clientMessageId: msg.clientMessageId ?? msg.id,
      );

      await _removePendingMessage(msg.clientMessageId ?? msg.id);
      final updated = state.messages
          .where((m) => m.clientMessageId != msg.clientMessageId && m.id != sent.id)
          .toList()
        ..add(sent)
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

      state = state.copyWith(messages: updated, clearUploadProgress: true);
      ref.read(inboxProvider.notifier).loadConversations();
    } on ApiException catch (e) {
      final failed = msg.copyWith(
        deliveryStatus: 'failed',
        isPending: false,
        hasFailed: true,
      );
      state = state.copyWith(
        messages: state.messages
            .map((m) => m.clientMessageId == msg.clientMessageId ? failed : m)
            .toList(),
        clearUploadProgress: true,
        error: e.message,
      );
    }
  }

  Future<void> flushPendingQueue() async {
    final pending = state.messages.where((m) => m.hasFailed || m.isPending).toList();
    for (final item in pending) {
      await retryFailedMessage(item);
    }
  }

  Future<void> togglePinMessage(ChatMessageModel msg) async {
    try {
      final updated = await ref.read(chatRepositoryProvider).pinMessage(
            conversationId: conversationId,
            messageId: msg.id,
            isPinned: !msg.isPinned,
          );
      state = state.copyWith(
        messages: _mergeMessages(state.messages, [updated]),
      );
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  Future<void> toggleReaction(String messageId, String emoji) async {
    try {
      final updated = await ref.read(chatRepositoryProvider).toggleReaction(
            conversationId: conversationId,
            messageId: messageId,
            reaction: emoji,
          );
      state = state.copyWith(
        messages: _mergeMessages(state.messages, [updated]),
      );
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  Future<void> forwardMessageTo({
    required String messageId,
    required String targetConversationId,
  }) async {
    await ref.read(chatRepositoryProvider).forwardMessage(
          sourceConversationId: conversationId,
          messageId: messageId,
          targetConversationId: targetConversationId,
        );
    ref.read(inboxProvider.notifier).loadConversations();
  }

  Future<void> deleteMessage(
    String messageId, {
    String scope = 'me',
  }) async {
    try {
      await ref.read(chatRepositoryProvider).deleteOwnMessage(
            conversationId: conversationId,
            messageId: messageId,
            scope: scope,
          );
      if (scope == 'me') {
        state = state.copyWith(
          messages: state.messages.where((m) => m.id != messageId).toList(),
        );
      } else {
        state = state.copyWith(
          messages: state.messages.map((m) {
            if (m.id != messageId) return m;
            return m.copyWith(
              messageText: 'This message was deleted',
              attachments: const [],
              isDeleted: true,
              isPinned: false,
            );
          }).toList(),
        );
      }
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  Future<void> toggleMute() async {
    final current = state.conversation;
    if (current == null) return;
    final updated = await ref
        .read(chatRepositoryProvider)
        .updateConversationState(conversationId, muted: !current.muted);
    state = state.copyWith(conversation: updated);
  }

  Future<void> togglePinConversation() async {
    final current = state.conversation;
    if (current == null) return;
    final updated = await ref
        .read(chatRepositoryProvider)
        .updateConversationState(conversationId, pinned: !current.isPinned);
    state = state.copyWith(conversation: updated);
    ref.read(inboxProvider.notifier).loadConversations();
  }

  Future<void> toggleArchive() async {
    final current = state.conversation;
    if (current == null) return;
    final updated = await ref
        .read(chatRepositoryProvider)
        .updateConversationState(conversationId, archived: !current.archived);
    state = state.copyWith(conversation: updated);
    ref.read(inboxProvider.notifier).loadConversations();
  }

  Future<void> toggleBlock() async {
    final current = state.conversation;
    if (current == null) return;
    final nextBlock = !current.blockedByMe;
    final updated = await ref
        .read(chatRepositoryProvider)
        .updateConversationState(conversationId, blocked: nextBlock);
    state = state.copyWith(conversation: updated);
    ref.read(blockedUsersProvider.notifier).load();
  }

  Future<void> report({
    String? messageId,
    required String reason,
    String? details,
  }) async {
    await ref.read(chatRepositoryProvider).reportConversation(
          conversationId: conversationId,
          messageId: messageId,
          reason: reason,
          details: details,
        );
  }

  List<ChatMessageModel> _loadPendingFromDisk() {
    final raw = ref.read(chatRepositoryProvider).getPendingQueue(conversationId);
    return raw.map((m) {
      final localPaths = (m['localAttachmentPaths'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [];
      return ChatMessageModel(
        id: m['id']?.toString() ?? '',
        conversationId: conversationId,
        senderId: m['senderId']?.toString() ?? '',
        messageType: m['messageType']?.toString() ?? 'text',
        messageText: m['messageText']?.toString() ?? '',
        replyToMessageId: m['replyToMessageId']?.toString(),
        clientMessageId: m['clientMessageId']?.toString(),
        deliveryStatus: 'failed',
        createdAt: DateTime.tryParse(m['createdAt']?.toString() ?? '') ??
            DateTime.now(),
        hasFailed: true,
        localAttachmentPaths: localPaths,
      );
    }).toList();
  }

  Future<void> _persistPendingMessage(ChatMessageModel msg) async {
    final repo = ref.read(chatRepositoryProvider);
    final current = List<Map<String, dynamic>>.from(
      repo.getPendingQueue(conversationId),
    );
    current.removeWhere((e) => e['clientMessageId'] == msg.clientMessageId);
    current.add({
      'id': msg.id,
      'senderId': msg.senderId,
      'messageType': msg.messageType,
      'messageText': msg.messageText,
      'replyToMessageId': msg.replyToMessageId,
      'clientMessageId': msg.clientMessageId,
      'createdAt': msg.createdAt.toIso8601String(),
      'localAttachmentPaths': msg.localAttachmentPaths,
    });
    await repo.savePendingQueue(conversationId, current);
  }

  Future<void> _removePendingMessage(String clientMessageId) async {
    final repo = ref.read(chatRepositoryProvider);
    final current = List<Map<String, dynamic>>.from(
      repo.getPendingQueue(conversationId),
    )..removeWhere((e) => e['clientMessageId'] == clientMessageId);
    await repo.savePendingQueue(conversationId, current);
  }

  List<ChatMessageModel> _mergeMessages(
    List<ChatMessageModel> a,
    List<ChatMessageModel> b,
  ) {
    final byKey = <String, ChatMessageModel>{};
    for (final m in [...a, ...b]) {
      final key = m.clientMessageId ?? m.id;
      final existing = byKey[key];
      if (existing == null || !m.isPending) {
        byKey[key] = m;
      }
    }
    final list = byKey.values.toList()
      ..sort((x, y) => x.createdAt.compareTo(y.createdAt));
    return list;
  }
}

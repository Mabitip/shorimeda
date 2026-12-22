import 'dart:async';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../core/network/api_exception.dart';
import '../models/chat_models.dart';
import '../repositories/chat_repository.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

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
    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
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
    _searchDebounce = Timer(const Duration(milliseconds: 300), loadConversations);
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
      rethrow;
    }
  }
}

class ChatThreadState {
  const ChatThreadState({
    this.conversation,
    this.messages = const [],
    this.otherTyping = false,
    this.isLoading = true,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.replyTo,
    this.error,
  });

  final ConversationModel? conversation;
  final List<ChatMessageModel> messages;
  final bool otherTyping;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final ChatMessageModel? replyTo;
  final String? error;

  ChatThreadState copyWith({
    ConversationModel? conversation,
    List<ChatMessageModel>? messages,
    bool? otherTyping,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    ChatMessageModel? replyTo,
    bool clearReplyTo = false,
    String? error,
    bool clearError = false,
  }) {
    return ChatThreadState(
      conversation: conversation ?? this.conversation,
      messages: messages ?? this.messages,
      otherTyping: otherTyping ?? this.otherTyping,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      replyTo: clearReplyTo ? null : (replyTo ?? this.replyTo),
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
  Timer? _pollTimer;
  Timer? _typingClearTimer;
  bool _isForeground = true;

  @override
  ChatThreadState build() {
    ref.onDispose(() {
      _pollTimer?.cancel();
      _typingClearTimer?.cancel();
    });
    Future.microtask(loadInitial);
    _schedulePolling();
    return const ChatThreadState();
  }

  void setAppLifecycleState(AppLifecycleState lifecycle) {
    final active = lifecycle == AppLifecycleState.resumed;
    if (active == _isForeground) return;
    _isForeground = active;
    if (active) {
      pollIncremental();
      _schedulePolling();
    } else {
      _pollTimer?.cancel();
    }
  }

  void _schedulePolling() {
    _pollTimer?.cancel();
    if (!_isForeground) return;
    // Adaptive 3-second active polling; pauses completely when app is backgrounded.
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      pollIncremental();
    });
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
        hasMore: page.hasMore,
        isLoading: false,
      );
      await markRead();
      await flushPendingQueue();
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    }
  }

  Future<void> pollIncremental() async {
    if (!ref.read(authProvider).isAuthenticated || state.isLoading) return;
    final repo = ref.read(chatRepositoryProvider);
    try {
      final confirmed = state.messages
          .where((m) => !m.isPending && !m.hasFailed)
          .toList();
      final after = confirmed.isNotEmpty
          ? confirmed.last.createdAt.subtract(const Duration(seconds: 2))
          : null;
      final page = await repo.fetchMessages(conversationId, after: after);
      if (page.items.isNotEmpty) {
        final merged = _mergeMessages(state.messages, page.items);
        state = state.copyWith(
          messages: merged,
          otherTyping: page.otherTyping,
        );
        await markRead();
      } else if (page.otherTyping != state.otherTyping) {
        state = state.copyWith(otherTyping: page.otherTyping);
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
      state = state.copyWith(replyTo: message);
    }
  }

  void notifyTyping() {
    ref
        .read(chatRepositoryProvider)
        .updateConversationState(conversationId, isTyping: true)
        .catchError((_) => state.conversation!);
    _typingClearTimer?.cancel();
    _typingClearTimer = Timer(const Duration(seconds: 4), () {
      ref
          .read(chatRepositoryProvider)
          .updateConversationState(conversationId, isTyping: false)
          .catchError((_) => state.conversation!);
    });
  }

  Future<void> sendTextOrImages({
    required String text,
    List<File> imageFiles = const [],
  }) async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null || userId.isEmpty) return;
    final cleanText = text.trim();
    if (cleanText.isEmpty && imageFiles.isEmpty) return;

    final clientId = _uuid.v4();
    final reply = state.replyTo;
    final msgType = imageFiles.length > 1
        ? 'multi_image'
        : (imageFiles.length == 1 ? 'image' : 'text');

    final optimistic = ChatMessageModel(
      id: 'local-$clientId',
      conversationId: conversationId,
      senderId: userId,
      messageType: msgType,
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
      localAttachmentPaths: imageFiles.map((f) => f.path).toList(),
    );

    state = state.copyWith(
      messages: [...state.messages, optimistic],
      clearReplyTo: true,
      clearError: true,
    );
    await _persistPendingMessage(optimistic);
    await _deliverPending(optimistic);
  }

  Future<void> retryFailedMessage(ChatMessageModel msg) async {
    final retrying = ChatMessageModel(
      id: msg.id,
      conversationId: msg.conversationId,
      senderId: msg.senderId,
      messageType: msg.messageType,
      messageText: msg.messageText,
      replyToMessageId: msg.replyToMessageId,
      replyTo: msg.replyTo,
      clientMessageId: msg.clientMessageId,
      deliveryStatus: 'sending',
      createdAt: msg.createdAt,
      isPending: true,
      hasFailed: false,
      localAttachmentPaths: msg.localAttachmentPaths,
    );
    state = state.copyWith(
      messages: state.messages
          .map((m) => m.clientMessageId == msg.clientMessageId ? retrying : m)
          .toList(),
    );
    await _deliverPending(retrying);
  }

  Future<void> _deliverPending(ChatMessageModel msg) async {
    final repo = ref.read(chatRepositoryProvider);
    try {
      var attachments = msg.attachments;
      if (msg.localAttachmentPaths.isNotEmpty && attachments.isEmpty) {
        final files = msg.localAttachmentPaths
            .map(File.new)
            .where((f) => f.existsSync())
            .toList();
        if (files.isNotEmpty) {
          attachments = await repo.uploadChatImages(files);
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

      state = state.copyWith(messages: updated);
      ref.read(inboxProvider.notifier).loadConversations();
    } on ApiException catch (e) {
      final failed = ChatMessageModel(
        id: msg.id,
        conversationId: msg.conversationId,
        senderId: msg.senderId,
        messageType: msg.messageType,
        messageText: msg.messageText,
        replyToMessageId: msg.replyToMessageId,
        replyTo: msg.replyTo,
        clientMessageId: msg.clientMessageId,
        deliveryStatus: 'failed',
        createdAt: msg.createdAt,
        isPending: false,
        hasFailed: true,
        localAttachmentPaths: msg.localAttachmentPaths,
      );
      state = state.copyWith(
        messages: state.messages
            .map((m) => m.clientMessageId == msg.clientMessageId ? failed : m)
            .toList(),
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

  Future<void> deleteMessage(String messageId) async {
    try {
      await ref.read(chatRepositoryProvider).deleteOwnMessage(
            conversationId: conversationId,
            messageId: messageId,
          );
      state = state.copyWith(
        messages: state.messages.map((m) {
          if (m.id != messageId) return m;
          return ChatMessageModel(
            id: m.id,
            conversationId: m.conversationId,
            senderId: m.senderId,
            messageType: m.messageType,
            messageText: 'This message was deleted',
            createdAt: m.createdAt,
            isDeleted: true,
          );
        }).toList(),
      );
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
      // Prefer server-confirmed record over local optimistic/failed placeholder.
      if (existing == null || !m.isPending) {
        byKey[key] = m;
      }
    }
    final list = byKey.values.toList()
      ..sort((x, y) => x.createdAt.compareTo(y.createdAt));
    return list;
  }
}

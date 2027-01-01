import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_exception.dart';
import '../core/services/push_notification_service.dart';
import '../models/notification_model.dart';
import '../repositories/notification_repository.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

class NotificationsState {
  const NotificationsState({
    this.items = const [],
    this.selectedTab = NotificationCategoryTab.all,
    this.searchQuery = '',
    this.totalUnreadCount,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.page = 1,
    this.error,
  });

  final List<NotificationItem> items;
  final NotificationCategoryTab selectedTab;
  final String searchQuery;
  final int? totalUnreadCount;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final int page;
  final String? error;

  int get unreadCount =>
      totalUnreadCount ?? items.where((n) => !n.isRead).length;

  NotificationsState copyWith({
    List<NotificationItem>? items,
    NotificationCategoryTab? selectedTab,
    String? searchQuery,
    int? totalUnreadCount,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? page,
    String? error,
    bool clearError = false,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      selectedTab: selectedTab ?? this.selectedTab,
      searchQuery: searchQuery ?? this.searchQuery,
      totalUnreadCount: totalUnreadCount ?? this.totalUnreadCount,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final notificationsProvider =
    NotifierProvider<NotificationsNotifier, NotificationsState>(
  NotificationsNotifier.new,
);

class NotificationsNotifier extends Notifier<NotificationsState> {
  Timer? _searchDebounce;
  Timer? _sseReconnectTimer;
  Timer? _fallbackSyncTimer;
  StreamSubscription<NotificationSseEvent>? _sseSub;
  CancelToken? _sseCancelToken;
  int _sseRetryAttempt = 0;

  @override
  NotificationsState build() {
    ref.onDispose(() {
      _searchDebounce?.cancel();
      _stopRealtimeSync();
    });
    final isAuth = ref.watch(authProvider.select((s) => s.isAuthenticated));
    if (isAuth) {
      Future.microtask(() async {
        await loadInitial();
        _startRealtimeSync();
      });
    } else {
      Future.microtask(_stopRealtimeSync);
    }
    return const NotificationsState();
  }

  void _stopRealtimeSync() {
    _sseReconnectTimer?.cancel();
    _sseReconnectTimer = null;
    _fallbackSyncTimer?.cancel();
    _fallbackSyncTimer = null;
    _sseSub?.cancel();
    _sseSub = null;
    _sseCancelToken?.cancel('disposed');
    _sseCancelToken = null;
  }

  void _startRealtimeSync() {
    if (!ref.read(authProvider).isAuthenticated) return;
    if (kIsWeb) {
      _fallbackSyncTimer?.cancel();
      _fallbackSyncTimer = Timer.periodic(
        const Duration(seconds: 15),
        (_) => syncIncremental(emitBanners: true),
      );
      return;
    }

    _sseReconnectTimer?.cancel();
    _sseSub?.cancel();
    _sseCancelToken?.cancel('restart');
    final cancelToken = CancelToken();
    _sseCancelToken = cancelToken;

    final after = state.items.isNotEmpty
        ? state.items
            .map((e) => e.createdAt)
            .whereType<DateTime>()
            .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a)
            ?.subtract(const Duration(seconds: 2))
        : null;

    final stream = ref.read(notificationRepositoryProvider).subscribeNotificationEvents(
          after: after,
          cancelToken: cancelToken,
        );

    _sseSub = stream.listen(
      (event) {
        _sseRetryAttempt = 0;
        if (event.event == 'notifications') {
          final rawItems = (event.data['items'] as List<dynamic>?) ?? const [];
          final incoming = rawItems
              .whereType<Map<String, dynamic>>()
              .map(NotificationItem.fromJson)
              .where((item) => item.id.isNotEmpty)
              .toList();
          final unreadCount = event.data['unreadCount'] as int?;
          if (incoming.isNotEmpty) {
            _mergeIncomingNotifications(incoming, unreadCount: unreadCount, emitBanners: true);
          } else if (unreadCount != null) {
            state = state.copyWith(totalUnreadCount: unreadCount);
          }
        } else if (event.event == 'unread_count') {
          final unreadCount = event.data['unreadCount'] as int?;
          if (unreadCount != null && unreadCount != state.totalUnreadCount) {
            state = state.copyWith(totalUnreadCount: unreadCount);
          }
        }
      },
      onError: (_) => _scheduleSseReconnect(),
      onDone: () => _scheduleSseReconnect(immediate: true),
      cancelOnError: true,
    );
  }

  void _scheduleSseReconnect({bool immediate = false}) {
    _sseReconnectTimer?.cancel();
    if (!ref.read(authProvider).isAuthenticated) return;
    final delaySec = immediate ? 1 : (1 << _sseRetryAttempt).clamp(2, 24);
    _sseRetryAttempt = (_sseRetryAttempt + 1).clamp(0, 4);
    _sseReconnectTimer = Timer(Duration(seconds: delaySec), _startRealtimeSync);
  }

  void _mergeIncomingNotifications(
    List<NotificationItem> incoming, {
    int? unreadCount,
    bool emitBanners = false,
  }) {
    final existingIds = state.items.map((e) => e.id).toSet();
    final genuinelyNew =
        incoming.where((item) => !existingIds.contains(item.id)).toList();

    bool matchesFilter(NotificationItem n) {
      if (state.selectedTab == NotificationCategoryTab.unread) return !n.isRead;
      if (state.selectedTab == NotificationCategoryTab.all) return true;
      return n.category == state.selectedTab.value;
    }

    final visibleNew = genuinelyNew.where(matchesFilter).toList();
    state = state.copyWith(
      items: [...visibleNew, ...state.items],
      totalUnreadCount: unreadCount ??
          (state.totalUnreadCount != null
              ? state.totalUnreadCount! + genuinelyNew.where((n) => !n.isRead).length
              : null),
    );

    if (emitBanners) {
      final pushService = ref.read(pushNotificationServiceProvider);
      for (final item in genuinelyNew.take(2)) {
        if (item.isRead) continue;
        pushService.emitForegroundBannerIfNew(
          ForegroundNotificationEvent(
            title: item.title,
            body: item.body,
            category: item.category,
            priority: item.priority,
            deepLink: item.deepLink ?? '/notifications',
            notificationId: item.id,
            imageUrl: item.imageUrl,
          ),
        );
      }
    }
  }

  Future<void> setTab(NotificationCategoryTab tab) async {
    if (state.selectedTab == tab) return;
    state = state.copyWith(selectedTab: tab, items: const [], page: 1);
    await loadInitial();
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), loadInitial);
  }

  Future<void> refreshUnreadCount() async {
    if (!ref.read(authProvider).isAuthenticated) return;
    try {
      final count =
          await ref.read(notificationRepositoryProvider).fetchUnreadCount();
      state = state.copyWith(totalUnreadCount: count);
    } catch (_) {}
  }

  Future<void> loadInitial() async {
    if (!ref.read(authProvider).isAuthenticated) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res =
          await ref.read(notificationRepositoryProvider).fetchNotifications(
                page: 1,
                category: state.selectedTab.value,
                search: state.searchQuery,
              );
      state = state.copyWith(
        items: res.page.items,
        totalUnreadCount: res.unreadCount ?? state.totalUnreadCount,
        page: 1,
        hasMore: res.page.hasMore,
        isLoading: false,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoading || state.isLoadingMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final nextPage = state.page + 1;
      final res =
          await ref.read(notificationRepositoryProvider).fetchNotifications(
                page: nextPage,
                category: state.selectedTab.value,
                search: state.searchQuery,
              );
      state = state.copyWith(
        items: [...state.items, ...res.page.items],
        totalUnreadCount: res.unreadCount ?? state.totalUnreadCount,
        page: nextPage,
        hasMore: res.page.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> markAsRead(String id) async {
    final target = state.items.where((n) => n.id == id).firstOrNull;
    final decrement = (target != null && !target.isRead) ? 1 : 0;
    state = state.copyWith(
      items: state.items
          .map((n) => n.id == id ? n.copyWith(isRead: true) : n)
          .toList(),
      totalUnreadCount: state.totalUnreadCount != null
          ? (state.totalUnreadCount! - decrement).clamp(0, 99999)
          : null,
    );
    try {
      await ref.read(notificationRepositoryProvider).markAsRead(id);
    } catch (_) {}
  }

  Future<void> markAllAsRead() async {
    state = state.copyWith(
      items: state.items.map((n) => n.copyWith(isRead: true)).toList(),
      totalUnreadCount: 0,
    );
    try {
      await ref.read(notificationRepositoryProvider).markAllAsRead();
    } catch (_) {}
  }

  /// Synchronizes newly arrived notifications after reconnect or resume
  /// without wiping current scroll state or flickering the list.
  Future<void> syncIncremental({bool emitBanners = false}) async {
    if (!ref.read(authProvider).isAuthenticated) return;
    final repo = ref.read(notificationRepositoryProvider);
    final latest = state.items.isNotEmpty
        ? state.items
            .map((e) => e.createdAt)
            .whereType<DateTime>()
            .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a)
        : null;

    if (latest == null) {
      await Future.wait([loadInitial(), refreshUnreadCount()]);
      return;
    }

    try {
      final delta = await repo.fetchNotifications(
        page: 1,
        category: state.selectedTab.value,
        search: state.searchQuery,
        since: latest,
      );
      if (delta.page.items.isEmpty) {
        if (delta.unreadCount != null) {
          state = state.copyWith(totalUnreadCount: delta.unreadCount);
        } else {
          await refreshUnreadCount();
        }
        return;
      }

      _mergeIncomingNotifications(
        delta.page.items,
        unreadCount: delta.unreadCount,
        emitBanners: emitBanners,
      );
    } catch (_) {}
  }

  Future<void> clearRead() async {
    state = state.copyWith(
      items: state.items.where((n) => !n.isRead).toList(),
    );
    try {
      await ref.read(notificationRepositoryProvider).clearReadNotifications();
    } catch (_) {}
  }

  Future<void> clearAllHistory() async {
    final prev = state.items;
    final prevUnread = state.totalUnreadCount;
    state = state.copyWith(items: const [], totalUnreadCount: 0);
    try {
      await ref.read(notificationRepositoryProvider).clearAllNotifications();
    } catch (_) {
      state = state.copyWith(items: prev, totalUnreadCount: prevUnread);
    }
  }

  Future<bool> deleteNotification(String id) async {
    final previous = state.items;
    final removed = previous.where((n) => n.id == id).firstOrNull;
    final dec = (removed != null && !removed.isRead) ? 1 : 0;
    state = state.copyWith(
      items: state.items.where((n) => n.id != id).toList(),
      totalUnreadCount: state.totalUnreadCount != null
          ? (state.totalUnreadCount! - dec).clamp(0, 99999)
          : null,
    );
    try {
      await ref.read(notificationRepositoryProvider).deleteNotification(id);
      return true;
    } catch (_) {
      state = state.copyWith(items: previous);
      return false;
    }
  }
}

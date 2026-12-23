import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_exception.dart';
import '../models/notification_model.dart';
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

  @override
  NotificationsState build() {
    ref.onDispose(() => _searchDebounce?.cancel());
    final auth = ref.watch(authProvider);
    if (auth.isAuthenticated) {
      Future.microtask(loadInitial);
    }
    return const NotificationsState();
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
  Future<void> syncIncremental() async {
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

      final existingIds = state.items.map((e) => e.id).toSet();
      final merged = [
        ...delta.page.items.where((item) => !existingIds.contains(item.id)),
        ...state.items,
      ];
      state = state.copyWith(
        items: merged,
        totalUnreadCount: delta.unreadCount ?? state.totalUnreadCount,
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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_exception.dart';
import '../models/order_model.dart';
import 'core_providers.dart';

class OrdersState {
  const OrdersState({
    this.items = const [],
    this.selectedStatus,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.page = 1,
    this.error,
  });

  final List<OrderModel> items;
  final OrderStatus? selectedStatus;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final int page;
  final String? error;

  OrdersState copyWith({
    List<OrderModel>? items,
    OrderStatus? selectedStatus,
    bool clearStatus = false,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? page,
    String? error,
    bool clearError = false,
  }) {
    return OrdersState(
      items: items ?? this.items,
      selectedStatus:
          clearStatus ? null : (selectedStatus ?? this.selectedStatus),
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final ordersProvider = NotifierProvider<OrdersNotifier, OrdersState>(
  OrdersNotifier.new,
);

class OrdersNotifier extends Notifier<OrdersState> {
  @override
  OrdersState build() => const OrdersState();

  Future<void> load({OrderStatus? status, bool clearStatus = false}) async {
    final targetStatus = clearStatus ? null : (status ?? state.selectedStatus);
    state = state.copyWith(
      isLoading: true,
      selectedStatus: targetStatus,
      clearStatus: clearStatus,
      clearError: true,
    );
    try {
      final res = await ref
          .read(orderRepositoryProvider)
          .fetchOrders(status: targetStatus, page: 1);
      state = state.copyWith(
        items: res.items,
        page: 1,
        hasMore: res.hasMore,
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
      final res = await ref
          .read(orderRepositoryProvider)
          .fetchOrders(status: state.selectedStatus, page: nextPage);
      state = state.copyWith(
        items: [...state.items, ...res.items],
        page: nextPage,
        hasMore: res.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }
}

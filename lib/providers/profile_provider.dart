import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../core/network/api_exception.dart';
import '../features/products/models/product_stats_model.dart';
import '../models/product_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

class MyProductsState {
  const MyProductsState({
    this.items = const [],
    this.stats,
    this.selectedStatus,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.page = 1,
    this.busyProductId,
    this.error,
    this.insufficientWalletForRepost = false,
  });

  final List<ProductModel> items;
  final ProductStatsModel? stats;
  final ProductStatus? selectedStatus;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final int page;
  final String? busyProductId;
  final String? error;
  final bool insufficientWalletForRepost;

  ProductStatsModel get effectiveStats =>
      stats ?? ProductStatsModel.fromProducts(items);

  MyProductsState copyWith({
    List<ProductModel>? items,
    ProductStatsModel? stats,
    ProductStatus? selectedStatus,
    bool clearStatus = false,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? page,
    String? busyProductId,
    bool clearBusyProductId = false,
    String? error,
    bool clearError = false,
    bool? insufficientWalletForRepost,
  }) {
    return MyProductsState(
      items: items ?? this.items,
      stats: stats ?? this.stats,
      selectedStatus:
          clearStatus ? null : (selectedStatus ?? this.selectedStatus),
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      page: page ?? this.page,
      busyProductId:
          clearBusyProductId ? null : (busyProductId ?? this.busyProductId),
      error: clearError ? null : (error ?? this.error),
      insufficientWalletForRepost: insufficientWalletForRepost ?? false,
    );
  }
}

final myProductsProvider =
    NotifierProvider<MyProductsNotifier, MyProductsState>(
  MyProductsNotifier.new,
);

class MyProductsNotifier extends Notifier<MyProductsState> {
  static const _uuid = Uuid();

  @override
  MyProductsState build() => const MyProductsState();

  Future<void> load({ProductStatus? status, bool clearStatus = false}) async {
    final targetStatus = clearStatus ? null : (status ?? state.selectedStatus);
    state = state.copyWith(
      isLoading: true,
      selectedStatus: targetStatus,
      clearStatus: clearStatus,
      clearError: true,
    );
    try {
      final repo = ref.read(productRepositoryProvider);
      final results = await Future.wait([
        repo.fetchMyProducts(status: targetStatus, page: 1),
        repo.fetchMyProductsStats(),
      ]);
      final res = results[0] as dynamic;
      final fetchedStats = results[1] as ProductStatsModel?;
      final items = List<ProductModel>.from(res.items as List);

      state = state.copyWith(
        items: items,
        stats: fetchedStats ??
            (targetStatus == null
                ? ProductStatsModel.fromProducts(items)
                : state.stats),
        page: 1,
        hasMore: res.hasMore as bool,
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
          .read(productRepositoryProvider)
          .fetchMyProducts(status: state.selectedStatus, page: nextPage);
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

  Future<ProductModel?> updateProduct({
    required String id,
    required Map<String, dynamic> updates,
    List<File> newImageFiles = const [],
    void Function(double progress)? onUploadProgress,
  }) async {
    if (state.busyProductId == id) return null;
    state = state.copyWith(busyProductId: id, clearError: true);
    try {
      final repo = ref.read(productRepositoryProvider);
      final mergedUpdates = Map<String, dynamic>.from(updates);

      if (newImageFiles.isNotEmpty) {
        final uploaded = await repo.uploadProductImages(
          newImageFiles,
          onProgress: onUploadProgress,
        );
        final existing = (mergedUpdates['images'] as List<String>?) ?? const [];
        final combined = [...existing, ...uploaded];
        mergedUpdates['images'] = combined;
        mergedUpdates['thumbnailUrl'] =
            combined.isNotEmpty ? combined.first : null;
      }

      final updated = await repo.updateProduct(id: id, updates: mergedUpdates);
      _replaceItem(updated);
      await _refreshStats();
      state = state.copyWith(clearBusyProductId: true);
      return updated;
    } on ApiException catch (e) {
      state = state.copyWith(clearBusyProductId: true, error: e.message);
      return null;
    }
  }

  Future<bool> deleteProduct(String id) async {
    if (state.busyProductId == id) return false;
    state = state.copyWith(busyProductId: id, clearError: true);
    try {
      await ref.read(productRepositoryProvider).deleteProduct(id);
      state = state.copyWith(
        items: state.items.where((p) => p.id != id).toList(),
        clearBusyProductId: true,
      );
      await _refreshStats();
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(clearBusyProductId: true, error: e.message);
      return false;
    }
  }

  Future<ProductModel?> markAsSoldOut(String id) async {
    if (state.busyProductId == id) return null;
    state = state.copyWith(busyProductId: id, clearError: true);
    final repo = ref.read(productRepositoryProvider);
    try {
      ProductModel updated;
      try {
        updated = await repo.markProductSold(id);
      } on ApiException catch (e) {
        if (e.kind == ApiErrorKind.notFound) {
          updated = await repo.updateProductStatus(
            id: id,
            status: ProductStatus.sold,
          );
        } else {
          rethrow;
        }
      }
      _replaceItem(updated);
      await _refreshStats();
      state = state.copyWith(clearBusyProductId: true);
      return updated;
    } on ApiException catch (e) {
      state = state.copyWith(clearBusyProductId: true, error: e.message);
      return null;
    }
  }

  Future<ProductModel?> markAsAvailable(String id) async {
    if (state.busyProductId == id) return null;
    state = state.copyWith(busyProductId: id, clearError: true);
    final repo = ref.read(productRepositoryProvider);
    try {
      ProductModel updated;
      try {
        updated = await repo.markProductAvailable(id);
      } on ApiException catch (e) {
        if (e.kind == ApiErrorKind.notFound) {
          updated = await repo.updateProductStatus(
            id: id,
            status: ProductStatus.active,
          );
        } else {
          rethrow;
        }
      }
      _replaceItem(updated);
      await _refreshStats();
      state = state.copyWith(clearBusyProductId: true);
      return updated;
    } on ApiException catch (e) {
      state = state.copyWith(clearBusyProductId: true, error: e.message);
      return null;
    }
  }

  Future<ProductModel?> updateQuantity(String id, int quantity) async {
    if (state.busyProductId == id) return null;
    state = state.copyWith(busyProductId: id, clearError: true);
    final repo = ref.read(productRepositoryProvider);
    try {
      ProductModel updated;
      try {
        updated = await repo.updateProductQuantity(id: id, quantity: quantity);
      } on ApiException catch (e) {
        if (e.kind == ApiErrorKind.notFound) {
          updated = await repo.updateProduct(
            id: id,
            updates: {'quantity': quantity, 'trackQuantity': true},
          );
        } else {
          rethrow;
        }
      }
      _replaceItem(updated);
      state = state.copyWith(clearBusyProductId: true);
      return updated;
    } on ApiException catch (e) {
      state = state.copyWith(clearBusyProductId: true, error: e.message);
      return null;
    }
  }

  Future<ProductModel?> repostProduct(
    String id, {
    required bool confirmWalletDeduction,
  }) async {
    if (state.busyProductId == id) return null;
    state = state.copyWith(
      busyProductId: id,
      clearError: true,
      insufficientWalletForRepost: false,
    );
    try {
      final reposted = await ref.read(productRepositoryProvider).repostProduct(
            id,
            confirmWalletDeduction: confirmWalletDeduction,
            idempotencyKey: _uuid.v4(),
          );
      _replaceItem(reposted);
      await _refreshStats();
      state = state.copyWith(clearBusyProductId: true);
      return reposted;
    } on ApiException catch (e) {
      state = state.copyWith(
        clearBusyProductId: true,
        error: e.message,
        insufficientWalletForRepost: e.kind == ApiErrorKind.insufficientFunds,
      );
      return null;
    }
  }

  void _replaceItem(ProductModel updated) {
    final targetStatus = state.selectedStatus;
    if (targetStatus != null && updated.status != targetStatus) {
      state = state.copyWith(
        items: state.items.where((p) => p.id != updated.id).toList(),
      );
    } else {
      state = state.copyWith(
        items: state.items
            .map((p) => p.id == updated.id ? updated : p)
            .toList(),
      );
    }
  }

  Future<void> _refreshStats() async {
    final fetched =
        await ref.read(productRepositoryProvider).fetchMyProductsStats();
    if (fetched != null) {
      state = state.copyWith(stats: fetched);
    }
  }
}

final recentlyViewedProvider = FutureProvider<List<ProductModel>>((ref) async {
  final isAuth = ref.watch(authProvider).isAuthenticated;
  return ref
      .read(productRepositoryProvider)
      .fetchRecentlyViewed(isAuthenticated: isAuth);
});

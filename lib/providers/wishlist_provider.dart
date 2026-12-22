import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_exception.dart';
import '../models/product_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';
import 'home_provider.dart';

class WishlistState {
  const WishlistState({
    this.items = const [],
    this.savedIds = const {},
    this.isLoading = false,
    this.error,
  });

  final List<ProductModel> items;
  final Set<String> savedIds;
  final bool isLoading;
  final String? error;

  WishlistState copyWith({
    List<ProductModel>? items,
    Set<String>? savedIds,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return WishlistState(
      items: items ?? this.items,
      savedIds: savedIds ?? this.savedIds,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final wishlistProvider = NotifierProvider<WishlistNotifier, WishlistState>(
  WishlistNotifier.new,
);

class WishlistNotifier extends Notifier<WishlistState> {
  @override
  WishlistState build() {
    final auth = ref.watch(authProvider);
    if (auth.isAuthenticated) {
      Future.microtask(loadWishlist);
    }
    return const WishlistState();
  }

  Future<void> loadWishlist() async {
    if (!ref.read(authProvider).isAuthenticated) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await ref.read(wishlistRepositoryProvider).fetchWishlist();
      state = state.copyWith(
        items: res.items,
        savedIds: res.items.map((e) => e.id).toSet(),
        isLoading: false,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    }
  }

  bool isSaved(String productId) => state.savedIds.contains(productId);

  Future<bool> toggle(ProductModel product) async {
    final currentlySaved = isSaved(product.id);
    final updatedIds = Set<String>.from(state.savedIds);
    final updatedItems = List<ProductModel>.from(state.items);

    if (currentlySaved) {
      updatedIds.remove(product.id);
      updatedItems.removeWhere((p) => p.id == product.id);
    } else {
      updatedIds.add(product.id);
      updatedItems.insert(0, product.copyWith(isWishlisted: true));
    }

    state = state.copyWith(items: updatedItems, savedIds: updatedIds);
    ref.read(homeProvider.notifier).syncWishlistFlag(product.id, !currentlySaved);

    try {
      final repo = ref.read(wishlistRepositoryProvider);
      if (currentlySaved) {
        await repo.removeFromWishlist(product.id);
      } else {
        await repo.addToWishlist(product.id);
      }
      return true;
    } catch (_) {
      // Revert optimistic state on failure
      final revertedIds = Set<String>.from(state.savedIds);
      if (currentlySaved) {
        revertedIds.add(product.id);
      } else {
        revertedIds.remove(product.id);
      }
      state = state.copyWith(savedIds: revertedIds);
      ref.read(homeProvider.notifier).syncWishlistFlag(product.id, currentlySaved);
      return false;
    }
  }
}

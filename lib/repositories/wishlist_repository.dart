import '../config/api_config.dart';
import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/paginated_response.dart';
import '../models/product_model.dart';

class WishlistRepository {
  WishlistRepository(this._api);

  final ApiClient _api;

  Future<PaginatedResponse<ProductModel>> fetchWishlist({int page = 1}) async {
    final res = await _api.get<dynamic>(
      ApiEndpoints.wishlist,
      queryParameters: {'page': page, 'limit': ApiConfig.defaultPageSize},
    );
    return PaginatedResponse<ProductModel>.fromJson(
      res.data,
      ProductModel.fromJson,
      requestedPage: page,
    );
  }

  Future<void> addToWishlist(String productId) async {
    await _api.post<void>(ApiEndpoints.wishlistItem(productId));
  }

  Future<void> removeFromWishlist(String productId) async {
    await _api.delete<void>(ApiEndpoints.wishlistItem(productId));
  }
}

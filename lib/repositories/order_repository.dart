import '../config/api_config.dart';
import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/utils/json_helpers.dart';
import '../models/order_model.dart';
import '../models/paginated_response.dart';

class OrderRepository {
  OrderRepository(this._api);

  final ApiClient _api;

  Future<PaginatedResponse<OrderModel>> fetchOrders({
    OrderStatus? status,
    int page = 1,
  }) async {
    final res = await _api.get<dynamic>(
      ApiEndpoints.orders,
      queryParameters: {
        'page': page,
        'limit': ApiConfig.defaultPageSize,
        if (status != null) 'status': status.value,
      },
    );
    return PaginatedResponse<OrderModel>.fromJson(
      res.data,
      OrderModel.fromJson,
      requestedPage: page,
    );
  }

  Future<OrderModel> fetchOrderDetail(String id) async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.orderDetail(id),
    );
    final data = JsonHelpers.unwrapData(res.data);
    final orderJson = data['order'] is Map<String, dynamic>
        ? data['order'] as Map<String, dynamic>
        : data;
    return OrderModel.fromJson(orderJson);
  }

  Future<OrderModel> createOrder({
    required String productId,
    required int quantity,
    required String shippingAddress,
    required String paymentMethod,
    String? note,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.orders,
      data: {
        'productId': productId,
        'quantity': quantity,
        'shippingAddress': shippingAddress.trim(),
        'paymentMethod': paymentMethod,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    final data = JsonHelpers.unwrapData(res.data);
    final orderJson = data['order'] is Map<String, dynamic>
        ? data['order'] as Map<String, dynamic>
        : data;
    return OrderModel.fromJson(orderJson);
  }

  Future<List<OrderTrackingStep>> fetchOrderTracking(String id) async {
    final res = await _api.get<dynamic>(ApiEndpoints.orderTracking(id));
    final raw = res.data;
    final list = raw is List
        ? raw
        : (JsonHelpers.unwrapData(raw)['steps'] ??
                JsonHelpers.unwrapData(raw)['trackingSteps'] ??
                JsonHelpers.unwrapData(raw)['timeline']) as List<dynamic>? ??
            const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(OrderTrackingStep.fromJson)
        .toList();
  }
}

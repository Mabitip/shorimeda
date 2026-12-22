import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';

enum OrderStatus {
  pending('pending', 'Pending'),
  confirmed('confirmed', 'Confirmed'),
  processing('processing', 'Processing'),
  shipped('shipped', 'Shipped'),
  delivered('delivered', 'Delivered'),
  cancelled('cancelled', 'Cancelled');

  const OrderStatus(this.value, this.label);
  final String value;
  final String label;

  static OrderStatus fromString(String? raw) {
    switch (raw?.toLowerCase()) {
      case 'confirmed':
        return OrderStatus.confirmed;
      case 'processing':
        return OrderStatus.processing;
      case 'shipped':
        return OrderStatus.shipped;
      case 'delivered':
        return OrderStatus.delivered;
      case 'cancelled':
      case 'canceled':
        return OrderStatus.cancelled;
      default:
        return OrderStatus.pending;
    }
  }
}

@immutable
class OrderTrackingStep {
  const OrderTrackingStep({
    required this.title,
    this.description,
    this.timestamp,
    this.isCompleted = false,
  });

  final String title;
  final String? description;
  final DateTime? timestamp;
  final bool isCompleted;

  factory OrderTrackingStep.fromJson(Map<String, dynamic> json) {
    return OrderTrackingStep(
      title: JsonHelpers.str(json, ['title', 'status', 'label']),
      description: JsonHelpers.strOrNull(json, ['description', 'note', 'location']),
      timestamp: JsonHelpers.dateTime(json, ['timestamp', 'date', 'createdAt']),
      isCompleted: JsonHelpers.boolean(json, ['isCompleted', 'completed', 'done']),
    );
  }
}

@immutable
class OrderModel {
  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.productTitle,
    required this.totalAmount,
    required this.status,
    this.productId,
    this.productImage,
    this.quantity = 1,
    this.sellerName,
    this.shippingAddress,
    this.paymentMethod,
    this.trackingNumber,
    this.estimatedDelivery,
    this.trackingSteps = const [],
    this.createdAt,
  });

  final String id;
  final String orderNumber;
  final String? productId;
  final String productTitle;
  final String? productImage;
  final int quantity;
  final double totalAmount;
  final OrderStatus status;
  final String? sellerName;
  final String? shippingAddress;
  final String? paymentMethod;
  final String? trackingNumber;
  final DateTime? estimatedDelivery;
  final List<OrderTrackingStep> trackingSteps;
  final DateTime? createdAt;

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final productRaw = json['product'];
    final productMap = productRaw is Map<String, dynamic> ? productRaw : null;
    final itemsRaw = json['items'];
    final firstItem = itemsRaw is List && itemsRaw.isNotEmpty && itemsRaw.first is Map<String, dynamic>
        ? itemsRaw.first as Map<String, dynamic>
        : null;

    final rawSteps = json['trackingSteps'] ?? json['timeline'] ?? json['events'];
    final steps = rawSteps is List
        ? rawSteps
            .whereType<Map<String, dynamic>>()
            .map(OrderTrackingStep.fromJson)
            .toList()
        : const <OrderTrackingStep>[];

    return OrderModel(
      id: JsonHelpers.str(json, ['id', '_id']),
      orderNumber: JsonHelpers.str(
        json,
        ['orderNumber', 'order_number', 'code'],
        JsonHelpers.str(json, ['id', '_id']),
      ),
      productId: JsonHelpers.strOrNull(json, ['productId', 'product_id']) ??
          (productMap != null ? JsonHelpers.strOrNull(productMap, ['id', '_id']) : null) ??
          (firstItem != null ? JsonHelpers.strOrNull(firstItem, ['productId', 'id']) : null),
      productTitle: JsonHelpers.str(
        json,
        ['productTitle', 'productName', 'title'],
        productMap != null
            ? JsonHelpers.str(productMap, ['title', 'name'], 'Shiromeda Order')
            : (firstItem != null
                ? JsonHelpers.str(firstItem, ['title', 'name'], 'Shiromeda Order')
                : 'Shiromeda Order'),
      ),
      productImage: JsonHelpers.strOrNull(json, ['productImage', 'imageUrl', 'thumbnail']) ??
          (productMap != null
              ? JsonHelpers.strOrNull(productMap, ['thumbnailUrl', 'image']) ??
                  JsonHelpers.stringList(productMap, ['images']).firstOrNull
              : null) ??
          (firstItem != null ? JsonHelpers.strOrNull(firstItem, ['image', 'imageUrl']) : null),
      quantity: JsonHelpers.integer(json, ['quantity', 'qty'], 1),
      totalAmount: JsonHelpers.dbl(json, ['totalAmount', 'total', 'amount']),
      status: OrderStatus.fromString(JsonHelpers.strOrNull(json, ['status'])),
      sellerName: JsonHelpers.strOrNull(json, ['sellerName', 'seller_name']),
      shippingAddress: JsonHelpers.strOrNull(json, ['shippingAddress', 'address', 'deliveryAddress']),
      paymentMethod: JsonHelpers.strOrNull(json, ['paymentMethod', 'payment_method']),
      trackingNumber: JsonHelpers.strOrNull(json, ['trackingNumber', 'tracking_number']),
      estimatedDelivery: JsonHelpers.dateTime(json, ['estimatedDelivery', 'estimated_delivery']),
      trackingSteps: steps,
      createdAt: JsonHelpers.dateTime(json, ['createdAt', 'created_at', 'orderDate']),
    );
  }
}

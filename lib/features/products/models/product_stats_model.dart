import 'package:flutter/foundation.dart';
import '../../../core/utils/json_helpers.dart';
import '../../../models/product_model.dart';

@immutable
class ProductStatsModel {
  const ProductStatsModel({
    this.totalProducts = 0,
    this.activeProducts = 0,
    this.pendingApproval = 0,
    this.soldOutProducts = 0,
    this.rejectedProducts = 0,
    this.expiredProducts = 0,
    this.draftProducts = 0,
    this.suspendedProducts = 0,
  });

  final int totalProducts;
  final int activeProducts;
  final int pendingApproval;
  final int soldOutProducts;
  final int rejectedProducts;
  final int expiredProducts;
  final int draftProducts;
  final int suspendedProducts;

  factory ProductStatsModel.fromJson(Map<String, dynamic> raw) {
    final json = JsonHelpers.unwrapData(raw);
    return ProductStatsModel(
      totalProducts: JsonHelpers.integer(json, ['totalProducts', 'total', 'all']),
      activeProducts: JsonHelpers.integer(json, ['activeProducts', 'active']),
      pendingApproval: JsonHelpers.integer(
        json,
        ['pendingApproval', 'pendingProducts', 'pending'],
      ),
      soldOutProducts: JsonHelpers.integer(
        json,
        ['soldOutProducts', 'soldProducts', 'sold'],
      ),
      rejectedProducts: JsonHelpers.integer(
        json,
        ['rejectedProducts', 'rejected'],
      ),
      expiredProducts: JsonHelpers.integer(json, ['expiredProducts', 'expired']),
      draftProducts: JsonHelpers.integer(json, ['draftProducts', 'draft']),
      suspendedProducts: JsonHelpers.integer(
        json,
        ['suspendedProducts', 'suspended'],
      ),
    );
  }

  factory ProductStatsModel.fromProducts(List<ProductModel> items) {
    var active = 0;
    var pending = 0;
    var sold = 0;
    var rejected = 0;
    var expired = 0;
    var draft = 0;
    var suspended = 0;

    for (final p in items) {
      switch (p.status) {
        case ProductStatus.active:
          active++;
        case ProductStatus.pending:
          pending++;
        case ProductStatus.sold:
          sold++;
        case ProductStatus.rejected:
          rejected++;
        case ProductStatus.expired:
          expired++;
        case ProductStatus.draft:
          draft++;
        case ProductStatus.suspended:
          suspended++;
      }
    }

    return ProductStatsModel(
      totalProducts: items.length,
      activeProducts: active,
      pendingApproval: pending,
      soldOutProducts: sold,
      rejectedProducts: rejected,
      expiredProducts: expired,
      draftProducts: draft,
      suspendedProducts: suspended,
    );
  }
}

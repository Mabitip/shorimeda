import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';

@immutable
class PaginatedResponse<T> {
  const PaginatedResponse({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
    required this.hasMore,
  });

  final List<T> items;
  final int page;
  final int limit;
  final int total;
  final bool hasMore;

  factory PaginatedResponse.fromJson(
    dynamic raw,
    T Function(Map<String, dynamic>) itemParser, {
    int requestedPage = 1,
    int requestedLimit = 14,
  }) {
    if (raw is List) {
      final parsed = raw
          .whereType<Map<String, dynamic>>()
          .map(itemParser)
          .toList();
      return PaginatedResponse<T>(
        items: parsed,
        page: requestedPage,
        limit: requestedLimit,
        total: parsed.length,
        hasMore: parsed.length >= requestedLimit,
      );
    }

    final map = JsonHelpers.unwrapData(raw);
    final rawList = (map['items'] ??
            map['products'] ??
            map['transactions'] ??
            map['notifications'] ??
            map['results'] ??
            map['data']) as List<dynamic>? ??
        const [];

    final parsed = rawList
        .whereType<Map<String, dynamic>>()
        .map(itemParser)
        .toList();

    final pagination = map['pagination'] is Map<String, dynamic>
        ? map['pagination'] as Map<String, dynamic>
        : map;

    final page = JsonHelpers.integer(pagination, ['page', 'currentPage'], requestedPage);
    final limit = JsonHelpers.integer(pagination, ['limit', 'pageSize'], requestedLimit);
    final total = JsonHelpers.integer(pagination, ['total', 'totalCount'], parsed.length);
    final hasMore = pagination.containsKey('hasMore') || pagination.containsKey('hasNext')
        ? JsonHelpers.boolean(pagination, ['hasMore', 'hasNext'])
        : (page * limit < total) || (parsed.length >= limit && total == 0);

    return PaginatedResponse<T>(
      items: parsed,
      page: page,
      limit: limit,
      total: total,
      hasMore: hasMore,
    );
  }
}

import 'dart:convert';
import 'package:dio/dio.dart';
import '../config/api_config.dart';
import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/utils/json_helpers.dart';
import '../models/notification_model.dart';
import '../models/paginated_response.dart';

class NotificationSseEvent {
  const NotificationSseEvent({required this.event, required this.data});

  final String event;
  final Map<String, dynamic> data;
}

class NotificationsPageResult {
  const NotificationsPageResult({
    required this.page,
    this.unreadCount,
  });

  final PaginatedResponse<NotificationItem> page;
  final int? unreadCount;
}

class NotificationRepository {
  NotificationRepository(this._api);

  final ApiClient _api;

  Future<NotificationsPageResult> fetchNotifications({
    int page = 1,
    String category = 'all',
    String search = '',
    DateTime? since,
  }) async {
    final res = await _api.get<dynamic>(
      ApiEndpoints.notifications,
      queryParameters: {
        'page': page,
        'limit': ApiConfig.defaultPageSize,
        if (category != 'all' && category != 'unread') 'category': category,
        if (category == 'unread') 'unreadOnly': true,
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (since != null) 'since': since.toUtc().toIso8601String(),
      },
    );
    final raw = res.data;
    final unread = raw is Map<String, dynamic> && raw.containsKey('unreadCount')
        ? JsonHelpers.integer(raw, ['unreadCount'])
        : null;
    return NotificationsPageResult(
      page: PaginatedResponse<NotificationItem>.fromJson(
        raw,
        NotificationItem.fromJson,
        requestedPage: page,
      ),
      unreadCount: unread,
    );
  }

  Future<int> fetchUnreadCount() async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.notificationsUnreadCount,
    );
    final data = JsonHelpers.unwrapData(res.data);
    return JsonHelpers.integer(data, ['unreadCount', 'count']);
  }

  Future<void> markAsRead(String id) async {
    await _api.patch<void>(ApiEndpoints.markNotificationRead(id));
  }

  Future<void> markAllAsRead() async {
    await _api.post<void>(ApiEndpoints.markAllNotificationsRead);
  }

  Future<void> deleteNotification(String id) async {
    await _api.delete<void>(ApiEndpoints.deleteNotification(id));
  }

  Future<void> clearReadNotifications() async {
    await _api.delete<void>(
      '${ApiEndpoints.notifications}?clearRead=true',
    );
  }

  Future<void> clearAllNotifications() async {
    await _api.delete<void>(
      '${ApiEndpoints.notifications}?clearAll=true',
    );
  }

  /// Opens a persistent Server-Sent Events (SSE) stream for live notifications
  /// and real-time unread counter synchronization.
  Stream<NotificationSseEvent> subscribeNotificationEvents({
    DateTime? after,
    CancelToken? cancelToken,
  }) async* {
    final response = await _api.dio.get<ResponseBody>(
      ApiEndpoints.notificationEvents,
      queryParameters: {
        if (after != null) 'after': after.toUtc().toIso8601String(),
      },
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        receiveTimeout: const Duration(seconds: 60),
        headers: const {'Accept': 'text/event-stream'},
      ),
    );

    final body = response.data;
    if (body == null) return;

    var currentEvent = 'message';
    final dataLines = <String>[];

    final lines = body.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in lines) {
      if (line.isEmpty) {
        if (dataLines.isNotEmpty) {
          final payloadStr = dataLines.join('\n');
          dataLines.clear();
          try {
            final decoded = jsonDecode(payloadStr);
            if (decoded is Map<String, dynamic>) {
              yield NotificationSseEvent(event: currentEvent, data: decoded);
            }
          } catch (_) {}
          currentEvent = 'message';
        }
        continue;
      }
      if (line.startsWith(':')) continue;
      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trim());
      }
    }
  }
}

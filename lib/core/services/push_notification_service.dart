import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Top-level background handler invoked when a data/background FCM message
/// arrives while the app is backgrounded or terminated on Android/iOS.
@pragma('vm:entry-point')
Future<void> shiromedaFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    // Data-only messages (without an OS `notification` payload) can be surfaced
    // explicitly via local notification channels so they appear in the tray.
    if (message.notification == null && message.data.isNotEmpty) {
      final title = message.data['title']?.toString().trim();
      final body = message.data['body']?.toString().trim();
      if (title != null && title.isNotEmpty && body != null && body.isNotEmpty) {
        await PushNotificationService.showChannelNotification(
          title: title,
          body: body,
          channelId:
              message.data['channelId']?.toString() ?? 'shiromeda_system',
          payload: PushNotificationService.extractDeepLink(message),
        );
      }
    }
  } catch (_) {}
}

@immutable
class ForegroundNotificationEvent {
  const ForegroundNotificationEvent({
    required this.title,
    required this.body,
    required this.category,
    required this.priority,
    required this.deepLink,
    this.notificationId,
    this.imageUrl,
  });

  final String title;
  final String body;
  final String category;
  final String priority;
  final String deepLink;
  final String? notificationId;
  final String? imageUrl;
}

/// Manages Firebase Cloud Messaging permissions, Android notification channels,
/// background/terminated launch intents, and non-duplicate foreground banners.
class PushNotificationService {
  static const List<AndroidNotificationChannel> androidChannels = [
    AndroidNotificationChannel(
      'shiromeda_messages',
      'Messages',
      description: 'Real-time buyer, renter, and vendor chat notifications',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    ),
    AndroidNotificationChannel(
      'shiromeda_wallet',
      'Wallet & Payments',
      description: 'Top-up verifications, wallet credits, and deductions',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    ),
    AndroidNotificationChannel(
      'shiromeda_orders',
      'Rentals & Orders',
      description: 'Rental inquiries, order status, and delivery updates',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    ),
    AndroidNotificationChannel(
      'shiromeda_products',
      'Marketplace & Products',
      description: 'Product approvals, moderation notices, and listing updates',
      importance: Importance.defaultImportance,
      playSound: true,
    ),
    AndroidNotificationChannel(
      'shiromeda_system',
      'Account & Security',
      description: 'Account sign-in, security alerts, and essential notices',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    ),
    AndroidNotificationChannel(
      'shiromeda_promotions',
      'Promotions & Campaigns',
      description: 'Seasonal cultural highlights and marketplace offers',
      importance: Importance.low,
      playSound: false,
    ),
  ];

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static bool _channelsReady = false;

  bool _initialized = false;
  String? _currentToken;
  final Set<String> _recentBannerIds = <String>{};
  final StreamController<ForegroundNotificationEvent> _bannerController =
      StreamController<ForegroundNotificationEvent>.broadcast();

  String? get currentToken => _currentToken;
  Stream<ForegroundNotificationEvent> get foregroundBannerStream =>
      _bannerController.stream;

  /// Emits a foreground banner once per notificationId across FCM + SSE channels.
  void emitForegroundBannerIfNew(ForegroundNotificationEvent event) {
    final id = event.notificationId?.trim();
    if (id != null && id.isNotEmpty) {
      if (_recentBannerIds.contains(id)) return;
      _recentBannerIds.add(id);
      if (_recentBannerIds.length > 80) {
        _recentBannerIds.remove(_recentBannerIds.first);
      }
    }
    _bannerController.add(event);
  }

  static String? extractDeepLink(RemoteMessage message) {
    final data = message.data;
    final rawDeep = data['deepLink']?.toString().trim();
    if (rawDeep != null &&
        rawDeep.startsWith('/') &&
        !rawDeep.startsWith('//')) {
      return rawDeep;
    }
    final targetType = data['targetType']?.toString().toLowerCase();
    final targetId = data['targetId']?.toString();
    if (targetType == 'conversation' &&
        targetId != null &&
        targetId.isNotEmpty) {
      return '/messages/$targetId';
    }
    if (targetType == 'order' && targetId != null && targetId.isNotEmpty) {
      return '/orders/$targetId';
    }
    if (targetType == 'product' && targetId != null && targetId.isNotEmpty) {
      return '/product/$targetId';
    }
    if (targetType == 'topup_request' || targetType == 'wallet') {
      return '/wallet';
    }
    return '/notifications';
  }

  static Future<void> ensureLocalChannelsInitialized({
    void Function(String deepLink)? onNotificationTap,
  }) async {
    if (_channelsReady || kIsWeb) return;
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (resp) {
        final link = resp.payload;
        if (link != null &&
            link.startsWith('/') &&
            !link.startsWith('//')) {
          onNotificationTap?.call(link);
        }
      },
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      for (final channel in androidChannels) {
        await androidPlugin.createNotificationChannel(channel);
      }
    }
    _channelsReady = true;
  }

  static Future<void> showChannelNotification({
    required String title,
    required String body,
    required String channelId,
    String? payload,
  }) async {
    if (kIsWeb) return;
    await ensureLocalChannelsInitialized();
    final channel = androidChannels.firstWhere(
      (c) => c.id == channelId,
      orElse: () => androidChannels.last,
    );
    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(1 << 30),
      title: title,
      body: body,
      payload: payload,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: channel.importance,
          priority: channel.importance == Importance.max ||
                  channel.importance == Importance.high
              ? Priority.high
              : Priority.defaultPriority,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  Future<void> initializeSafely({
    required Future<void> Function(String fcmToken) onTokenReady,
    required void Function(RemoteMessage message) onForegroundMessage,
    void Function(String deepLink)? onNotificationOpened,
    bool requestIfNotDetermined = false,
  }) async {
    if (_initialized) return;
    try {
      await ensureLocalChannelsInitialized(
        onNotificationTap: onNotificationOpened,
      );

      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(shiromedaFirebaseBackgroundHandler);

      final messaging = FirebaseMessaging.instance;
      await messaging.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: true,
        sound: true,
      );

      final settings = await messaging.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return;
      }

      if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        if (!requestIfNotDetermined) {
          return;
        }
        final asked = await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        if (asked.authorizationStatus == AuthorizationStatus.denied) {
          return;
        }
      }

      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        _currentToken = token;
        await onTokenReady(token);
      }
      // ignore: deprecated_member_use
      messaging.onTokenRefresh.listen((newToken) {
        _currentToken = newToken;
        onTokenReady(newToken);
      });

      FirebaseMessaging.onMessage.listen((msg) {
        onForegroundMessage(msg);
        final title =
            msg.notification?.title ?? msg.data['title']?.toString() ?? '';
        final body =
            msg.notification?.body ?? msg.data['body']?.toString() ?? '';
        if (title.isNotEmpty) {
          emitForegroundBannerIfNew(
            ForegroundNotificationEvent(
              title: title,
              body: body,
              category: msg.data['category']?.toString() ?? 'system',
              priority: msg.data['priority']?.toString() ?? 'normal',
              deepLink: extractDeepLink(msg) ?? '/notifications',
              notificationId: msg.data['notificationId']?.toString(),
              imageUrl: msg.notification?.android?.imageUrl ??
                  msg.data['imageUrl']?.toString(),
            ),
          );
        }
      });

      FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        final link = extractDeepLink(msg);
        if (link != null) {
          onNotificationOpened?.call(link);
        }
      });

      final initialMsg = await messaging.getInitialMessage();
      if (initialMsg != null) {
        final link = extractDeepLink(initialMsg);
        if (link != null) {
          onNotificationOpened?.call(link);
        }
      }

      _initialized = true;
    } catch (e) {
      debugPrint('[FCM] Skipped initialization: $e');
    }
  }
}

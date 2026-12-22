import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Gracefully initializes Firebase Cloud Messaging if native Firebase
/// configuration (google-services.json / GoogleService-Info.plist) is present.
class PushNotificationService {
  bool _initialized = false;
  String? _currentToken;

  String? get currentToken => _currentToken;

  static String? extractDeepLink(RemoteMessage message) {
    final data = message.data;
    final rawDeep = data['deepLink']?.toString().trim();
    if (rawDeep != null && rawDeep.startsWith('/') && !rawDeep.startsWith('//')) {
      return rawDeep;
    }
    final targetType = data['targetType']?.toString().toLowerCase();
    final targetId = data['targetId']?.toString();
    if (targetType == 'conversation' && targetId != null && targetId.isNotEmpty) {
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

  Future<void> initializeSafely({
    required Future<void> Function(String fcmToken) onTokenReady,
    required void Function(RemoteMessage message) onForegroundMessage,
    void Function(String deepLink)? onNotificationOpened,
  }) async {
    if (_initialized) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return;
      }

      // Standard FCM registration token compatible with Next.js backend.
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
      FirebaseMessaging.onMessage.listen(onForegroundMessage);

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
      // Expected if google-services.json is not configured yet in the build.
      debugPrint('[FCM] Skipped initialization: $e');
    }
  }
}

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiromeda/core/services/push_notification_service.dart';
import 'package:shiromeda/core/theme/shiromeda_theme.dart';
import 'package:shiromeda/core/utils/formatters.dart';
import 'package:shiromeda/features/notifications/notifications_screen.dart';
import 'package:shiromeda/models/notification_model.dart';
import 'package:shiromeda/models/user_model.dart';
import 'package:shiromeda/models/user_settings_model.dart';
import 'package:shiromeda/providers/auth_provider.dart';
import 'package:shiromeda/providers/core_providers.dart';
import 'package:shiromeda/providers/notifications_provider.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initial);
  final AuthState _initial;

  @override
  AuthState build() => _initial;
}

class _TestNotificationsNotifier extends NotificationsNotifier {
  _TestNotificationsNotifier(this._initial);
  final NotificationsState _initial;
  bool clearedAll = false;
  bool markedAll = false;

  @override
  NotificationsState build() => _initial;

  @override
  Future<void> markAllAsRead() async {
    markedAll = true;
    state = state.copyWith(
      items: state.items.map((n) => n.copyWith(isRead: true)).toList(),
      totalUnreadCount: 0,
    );
  }

  @override
  Future<void> clearAllHistory() async {
    clearedAll = true;
    state = state.copyWith(items: const [], totalUnreadCount: 0);
  }
}

void main() {
  test('PushNotificationService.extractDeepLink routes target types safely', () {
    expect(
      PushNotificationService.extractDeepLink(
        const RemoteMessage(
          data: {'targetType': 'conversation', 'targetId': 'conv-42'},
        ),
      ),
      '/messages/conv-42',
    );
    expect(
      PushNotificationService.extractDeepLink(
        const RemoteMessage(
          data: {'targetType': 'product', 'targetId': 'prod-99'},
        ),
      ),
      '/product/prod-99',
    );
    expect(
      PushNotificationService.extractDeepLink(
        const RemoteMessage(data: {'targetType': 'wallet'}),
      ),
      '/wallet',
    );
    expect(
      PushNotificationService.extractDeepLink(
        const RemoteMessage(data: {'deepLink': '//evil.com'}),
      ),
      '/notifications',
    );
  });

  test('UserSettingsModel parses & serializes sound, vibration, privacy & quiet hours',
      () {
    final model = UserSettingsModel.fromJson({
      'pushEnabled': true,
      'inAppEnabled': false,
      'emailEnabled': true,
      'soundEnabled': false,
      'vibrationEnabled': true,
      'hideMessagePreviews': true,
      'quietHoursEnabled': true,
      'quietHoursStart': '23:00',
      'quietHoursEnd': '06:30',
    });

    expect(model.inAppNotifications, isFalse);
    expect(model.emailNotifications, isTrue);
    expect(model.soundEnabled, isFalse);
    expect(model.vibrationEnabled, isTrue);
    expect(model.notificationPrivacy, isTrue);
    expect(model.quietHoursEnabled, isTrue);
    expect(model.quietHoursStart, '23:00');
    expect(model.quietHoursEnd, '06:30');

    final payload = model.toNotificationPrefsPayload();
    expect(payload['inAppEnabled'], isFalse);
    expect(payload['emailEnabled'], isTrue);
    expect(payload['soundEnabled'], isFalse);
    expect(payload['hideMessagePreviews'], isTrue);
    expect(payload['quietHoursEnabled'], isTrue);
  });

  test('PushNotificationService deduplicates foreground banners across SSE & FCM',
      () async {
    final service = PushNotificationService();
    final events = <ForegroundNotificationEvent>[];
    final sub = service.foregroundBannerStream.listen(events.add);

    const sample = ForegroundNotificationEvent(
      notificationId: 'notif-abc-123',
      title: 'Wallet Credited',
      body: '500 ETB added.',
      category: 'wallet',
      priority: 'high',
      deepLink: '/wallet',
    );

    service.emitForegroundBannerIfNew(sample);
    service.emitForegroundBannerIfNew(sample);
    await Future<void>.delayed(Duration.zero);

    expect(events.length, 1);
    await sub.cancel();
  });

  test('Formatters.relativeTime formats recent and older timestamps cleanly', () {
    expect(Formatters.relativeTime(DateTime.now()), 'Just now');
    expect(
      Formatters.relativeTime(
        DateTime.now().subtract(const Duration(minutes: 12)),
      ),
      '12m ago',
    );
    expect(
      Formatters.relativeTime(
        DateTime.now().subtract(const Duration(hours: 3)),
      ),
      '3h ago',
    );
    expect(
      Formatters.relativeTime(
        DateTime.now().subtract(const Duration(days: 1, hours: 2)),
      ),
      'Yesterday',
    );
  });

  testWidgets(
      'NotificationsScreen supports unread badges, mark-all-read & clear-all confirmation',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late _TestNotificationsNotifier notifNotifier;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authProvider.overrideWith(
            () => _TestAuthNotifier(
              const AuthState(
                status: AuthStatus.authenticated,
                user: UserModel(
                  id: 'u1',
                  fullName: 'Abebe Bikila',
                  email: 'abebe@shiromeda.et',
                  phone: '+251911223344',
                ),
              ),
            ),
          ),
          notificationsProvider.overrideWith(() {
            notifNotifier = _TestNotificationsNotifier(
              NotificationsState(
                totalUnreadCount: 1,
                items: [
                  NotificationItem(
                    id: 'n1',
                    type: NotificationType.newMessage,
                    category: 'messages',
                    title: 'New message from Abebe',
                    body: 'Interested in your Habesha Traditional Dress.',
                    isRead: false,
                    createdAt: DateTime.now(),
                  ),
                ],
              ),
            );
            return notifNotifier;
          }),
        ],
        child: MaterialApp(
          theme: ShiromedaTheme.light,
          home: const NotificationsScreen(),
        ),
      ),
    );

    expect(find.text('New message from Abebe'), findsOneWidget);
    expect(find.text('Unread (1)'), findsOneWidget);

    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(notifNotifier.markedAll, isTrue);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear all history'));
    await tester.pumpAndSettle();
    expect(find.text('Clear Notification History?'), findsOneWidget);
    await tester.tap(find.text('Clear All'));
    await tester.pumpAndSettle();
    expect(notifNotifier.clearedAll, isTrue);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiromeda/core/localization/app_localizations.dart';
import 'package:shiromeda/core/theme/shiromeda_theme.dart';
import 'package:shiromeda/features/settings/models/settings_models.dart';
import 'package:shiromeda/features/settings/screens/guest_settings_screen.dart';
import 'package:shiromeda/features/settings/screens/notification_settings_screen.dart';
import 'package:shiromeda/features/settings/screens/settings_router_screen.dart';
import 'package:shiromeda/features/settings/screens/user_settings_screen.dart';
import 'package:shiromeda/features/settings/widgets/guest_login_prompt.dart';
import 'package:shiromeda/models/user_model.dart';
import 'package:shiromeda/providers/auth_provider.dart';
import 'package:shiromeda/providers/core_providers.dart';
import 'package:shiromeda/providers/locale_provider.dart';
import 'package:shiromeda/repositories/settings_repository.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initial);
  final AuthState _initial;

  @override
  AuthState build() => _initial;

  void setAuth(AuthState next) => state = next;
}

class _FakeSettingsRepo implements SettingsRepository {
  UserSettingsModel _userSettings = const UserSettingsModel();
  GuestPreferencesModel _guestPrefs = const GuestPreferencesModel();

  @override
  UserSettingsModel getCachedSettings() => _userSettings;

  @override
  GuestPreferencesModel getGuestPreferences() => _guestPrefs;

  @override
  Future<void> saveGuestPreferences(GuestPreferencesModel prefs) async {
    _guestPrefs = prefs;
  }

  @override
  Future<UserSettingsModel> fetchSettings() async => _userSettings;

  @override
  Future<UserSettingsModel> updateSettings(UserSettingsModel settings) async {
    _userSettings = settings;
    return settings;
  }

  @override
  Future<List<ActiveSessionModel>> fetchActiveSessions() async => const [];

  @override
  Future<void> revokeSession(String sessionId) async {}
}

void main() {
  testWidgets('SettingsRouterScreen switches between Guest and Registered settings',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late _TestAuthNotifier authNotifier;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          settingsRepositoryProvider.overrideWithValue(_FakeSettingsRepo()),
          authProvider.overrideWith(() {
            authNotifier = _TestAuthNotifier(
              const AuthState(status: AuthStatus.unauthenticated),
            );
            return authNotifier;
          }),
        ],
        child: MaterialApp(
          theme: ShiromedaTheme.light,
          home: const SettingsRouterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Guest sees GuestSettingsScreen and NO private account management options
    expect(find.byType(GuestSettingsScreen), findsOneWidget);
    expect(find.text('Welcome to Shiromeda'), findsOneWidget);
    expect(find.text('Change Password'), findsNothing);
    expect(find.text('My Wallet'), findsNothing);

    // 2. Guest changes language and theme locally; preferences persist
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsRouterScreen)),
    );
    await container.read(localeProvider.notifier).setLanguage(AppLanguage.amharic);
    await container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);
    expect(container.read(localeProvider), AppLanguage.amharic);
    expect(container.read(themeModeProvider), ThemeMode.dark);

    // 3. User logs in -> switches automatically to UserSettingsScreen while preserving language & theme
    authNotifier.setAuth(
      const AuthState(
        status: AuthStatus.authenticated,
        user: UserModel(
          id: 'u1',
          fullName: 'Hanna Tadesse',
          email: 'hanna@shiromeda.et',
          phone: '+251911234567',
          walletBalance: 1250,
          isVerified: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(UserSettingsScreen), findsOneWidget);
    expect(find.text('Hanna Tadesse'), findsOneWidget);
    expect(find.text('Account Management'), findsOneWidget);
    expect(container.read(localeProvider), AppLanguage.amharic);
    expect(container.read(themeModeProvider), ThemeMode.dark);

    // 4. Session expires -> reverts to GuestSettingsScreen and preserves guest language & theme
    authNotifier.setAuth(
      const AuthState(status: AuthStatus.sessionExpired),
    );
    await tester.pumpAndSettle();

    expect(find.byType(GuestSettingsScreen), findsOneWidget);
    expect(container.read(localeProvider), AppLanguage.amharic);
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets('NotificationSettingsScreen separates guest vs registered controls',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late _TestAuthNotifier authNotifier;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          settingsRepositoryProvider.overrideWithValue(_FakeSettingsRepo()),
          authProvider.overrideWith(() {
            authNotifier = _TestAuthNotifier(
              const AuthState(status: AuthStatus.unauthenticated),
            );
            return authNotifier;
          }),
        ],
        child: MaterialApp(
          theme: ShiromedaTheme.light,
          home: const NotificationSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Promotional Notifications'), findsOneWidget);
    expect(find.text('General Announcements'), findsOneWidget);
    expect(find.text('Order Notifications'), findsNothing);
    expect(find.text('Wallet Notifications'), findsNothing);

    authNotifier.setAuth(
      const AuthState(
        status: AuthStatus.authenticated,
        user: UserModel(
          id: 'u1',
          fullName: 'Hanna Tadesse',
          email: 'hanna@shiromeda.et',
          phone: '+251911234567',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Order Notifications'), findsOneWidget);
    expect(find.text('Wallet Notifications'), findsOneWidget);
    expect(find.text('Product Approval Notifications'), findsOneWidget);
  });

  testWidgets('GuestLoginPrompt displays login, register, and cancel actions',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ShiromedaTheme.light,
        home: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () =>
                GuestLoginPrompt.show(ctx, featureName: 'My Wallet'),
            child: const Text('Trigger'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger'));
    await tester.pumpAndSettle();

    expect(find.text('Sign in for My Wallet'), findsOneWidget);
    expect(
      find.text('Create your Shiromeda account to unlock this feature.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(ElevatedButton, 'Log In'), findsOneWidget);
    expect(
      find.widgetWithText(OutlinedButton, 'Create Account'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
  });

  test('GuestPreferencesModel serializes and copies cleanly', () {
    const prefs = GuestPreferencesModel(
      promotionalNotifications: true,
      generalAnnouncements: false,
    );
    final roundTrip = GuestPreferencesModel.fromJson(prefs.toJson());
    expect(roundTrip.promotionalNotifications, isTrue);
    expect(roundTrip.generalAnnouncements, isFalse);
  });
}

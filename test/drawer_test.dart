import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiromeda/core/theme/shiromeda_theme.dart';
import 'package:shiromeda/models/posting_allowance_model.dart';
import 'package:shiromeda/models/user_model.dart';
import 'package:shiromeda/models/wallet_model.dart';
import 'package:shiromeda/providers/auth_provider.dart';
import 'package:shiromeda/providers/chat_provider.dart';
import 'package:shiromeda/providers/core_providers.dart';
import 'package:shiromeda/providers/home_provider.dart';
import 'package:shiromeda/providers/locale_provider.dart';
import 'package:shiromeda/providers/notifications_provider.dart';
import 'package:shiromeda/providers/posting_provider.dart';
import 'package:shiromeda/providers/wallet_provider.dart';
import 'package:shiromeda/widgets/shiromeda_drawer.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initial);
  final AuthState _initial;

  @override
  AuthState build() => _initial;

  void setAuth(AuthState next) => state = next;
}

class _TestHomeNotifier extends HomeNotifier {
  @override
  HomeState build() => const HomeState(isLoading: false);
}

class _TestWalletNotifier extends WalletNotifier {
  _TestWalletNotifier(this._initial);
  final WalletState _initial;

  @override
  WalletState build() => _initial;
}

class _TestPostingNotifier extends PostingNotifier {
  _TestPostingNotifier(this._initial);
  final PostingState _initial;

  @override
  PostingState build() => _initial;
}

class _TestInboxNotifier extends InboxNotifier {
  _TestInboxNotifier(this._initial);
  final InboxState _initial;

  @override
  InboxState build() => _initial;
}

class _TestNotificationsNotifier extends NotificationsNotifier {
  _TestNotificationsNotifier(this._initial);
  final NotificationsState _initial;

  @override
  NotificationsState build() => _initial;
}

void main() {
  testWidgets(
      'ShiromedaDrawer switches cleanly between Guest and Registered modes',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    late _TestAuthNotifier authNotifier;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authProvider.overrideWith(() {
            authNotifier = _TestAuthNotifier(
              const AuthState(status: AuthStatus.unauthenticated),
            );
            return authNotifier;
          }),
          homeProvider.overrideWith(_TestHomeNotifier.new),
          walletProvider.overrideWith(
            () => _TestWalletNotifier(
              const WalletState(
                summary: WalletSummary(
                  balance: 2450,
                  totalTopUps: 3000,
                  totalPostingDeductions: 550,
                ),
              ),
            ),
          ),
          postingProvider.overrideWith(
            () => _TestPostingNotifier(
              const PostingState(
                allowance: PostingAllowance(
                  dailyFreeLimit: 2,
                  usedFreeToday: 1,
                  remainingFreeToday: 1,
                  paidPostFeeEtb: 25,
                  walletBalanceEtb: 2450,
                ),
              ),
            ),
          ),
          inboxProvider.overrideWith(
            () => _TestInboxNotifier(const InboxState(unreadTotal: 3)),
          ),
          notificationsProvider.overrideWith(
            () => _TestNotificationsNotifier(
              const NotificationsState(totalUnreadCount: 5),
            ),
          ),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            final mode = ref.watch(themeModeProvider);
            return MaterialApp(
              theme: ShiromedaTheme.light,
              darkTheme: ShiromedaTheme.dark,
              themeMode: mode,
              home: Scaffold(
                drawer: const ShiromedaDrawer(),
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () => Scaffold.of(ctx).openDrawer(),
                      child: const Text('Open Drawer'),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );

    // Open Drawer as Guest
    await tester.tap(find.text('Open Drawer'));
    await tester.pumpAndSettle();

    // Guest Drawer assertions
    expect(find.text('Welcome to Shiromeda'), findsOneWidget);
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Logout'), findsNothing);
    expect(find.text('2,450 ETB'), findsNothing);
    expect(find.text('My Public Storefront'), findsNothing);

    // Tapping a restricted feature as guest closes drawer & prompts login
    final drawerScrollable = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('My Products'),
      180,
      scrollable: drawerScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Products'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Create your Shiromeda account'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Switch to Authenticated User and reopen drawer
    authNotifier.setAuth(
      const AuthState(
        status: AuthStatus.authenticated,
        user: UserModel(
          id: 'user-1',
          fullName: 'Selamawit Bekele',
          email: 'selam@shiromeda.com',
          phone: '+251911223344',
          isVerified: true,
          walletBalance: 2450,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Open Drawer'));
    await tester.pumpAndSettle();

    // Registered Drawer assertions
    expect(find.text('Selamawit Bekele'), findsOneWidget);
    expect(find.text('Member'), findsOneWidget);
    expect(find.text('2,450 ETB'), findsWidgets);
    expect(find.text('1/2 today'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('My Public Storefront'),
      180,
      scrollable: drawerScrollable,
    );
    expect(find.text('My Public Storefront'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Account Security'),
      180,
      scrollable: drawerScrollable,
    );
    expect(find.text('Account Security'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Logout'),
      180,
      scrollable: drawerScrollable,
    );
    expect(find.text('Logout'), findsOneWidget);

    // Scroll back up to quick appearance switcher and switch to Dark theme
    await tester.scrollUntilVisible(
      find.text('Dark'),
      -220,
      scrollable: drawerScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final drawer = tester.widget<Drawer>(find.byType(Drawer));
    expect(drawer.backgroundColor, const Color(0xFF101713));
    expect(drawer.backgroundColor, isNot(Colors.white));
  });
}

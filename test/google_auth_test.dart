import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiromeda/core/network/api_client.dart';
import 'package:shiromeda/core/network/api_endpoints.dart';
import 'package:shiromeda/core/network/api_exception.dart';
import 'package:shiromeda/core/services/google_auth_service.dart';
import 'package:shiromeda/core/services/image_compression_service.dart';
import 'package:shiromeda/core/services/push_notification_service.dart';
import 'package:shiromeda/core/storage/local_cache_service.dart';
import 'package:shiromeda/core/storage/secure_token_storage.dart';
import 'package:shiromeda/core/theme/shiromeda_theme.dart';
import 'package:shiromeda/features/auth/login_screen.dart';
import 'package:shiromeda/features/auth/register_screen.dart';
import 'package:shiromeda/providers/auth_provider.dart';
import 'package:shiromeda/providers/core_providers.dart';
import 'package:shiromeda/repositories/auth_repository.dart';
import 'package:shiromeda/widgets/google_sign_in_button.dart';

class _MockApiClient extends Mock implements ApiClient {}

class _MockTokenStorage extends Mock implements SecureTokenStorage {}

class _FakeGoogleAuthService extends GoogleAuthService {
  GoogleIdTokenResult Function()? onAuthenticate;
  int signOutCalls = 0;

  @override
  Future<GoogleIdTokenResult> authenticateForIdToken() async {
    return onAuthenticate?.call() ?? const GoogleIdTokenResult.cancelled();
  }

  @override
  Future<void> signOut() async {
    signOutCalls += 1;
  }
}

class _NoopPushService extends PushNotificationService {
  @override
  Future<void> initializeSafely({
    required Future<void> Function(String token) onTokenReady,
    required void Function(RemoteMessage message) onForegroundMessage,
    void Function(String deepLink)? onNotificationOpened,
    bool requestIfNotDetermined = false,
  }) async {}
}

void main() {
  setUpAll(() {
    registerFallbackValue(Options());
  });

  group('Google Sign-In Integration', () {
    late _MockApiClient api;
    late _MockTokenStorage tokenStorage;
    late _FakeGoogleAuthService googleService;
    late LocalCacheService cache;

    Future<ProviderContainer> createContainer() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      cache = LocalCacheService(prefs);
      api = _MockApiClient();
      tokenStorage = _MockTokenStorage();
      googleService = _FakeGoogleAuthService();

      when(
        () => tokenStorage.saveTokens(
          accessToken: any(named: 'accessToken'),
          refreshToken: any(named: 'refreshToken'),
        ),
      ).thenAnswer((_) async {});
      when(() => tokenStorage.clearTokens()).thenAnswer((_) async {});

      final authRepo = AuthRepository(
        apiClient: api,
        tokenStorage: tokenStorage,
        imageService: ImageCompressionService(),
        cache: cache,
      );

      return ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          localCacheServiceProvider.overrideWithValue(cache),
          secureTokenStorageProvider.overrideWithValue(tokenStorage),
          apiClientProvider.overrideWithValue(api),
          authRepositoryProvider.overrideWithValue(authRepo),
          googleAuthServiceProvider.overrideWithValue(googleService),
          pushNotificationServiceProvider.overrideWithValue(_NoopPushService()),
        ],
      );
    }

    test('Canceling Google Sign-In leaves error null and user unauthenticated',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      googleService.onAuthenticate = () => const GoogleIdTokenResult.cancelled();

      final outcome =
          await container.read(authProvider.notifier).signInWithGoogle();
      final state = container.read(authProvider);

      expect(outcome.cancelled, isTrue);
      expect(outcome.authenticated, isFalse);
      expect(state.error, isNull);
      expect(state.isAuthenticated, isFalse);
      verifyNever(() => api.post<Map<String, dynamic>>(ApiEndpoints.googleLogin));
    });

    test('Verifies Google ID token on backend and supports logout switching',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      googleService.onAuthenticate =
          () => const GoogleIdTokenResult(idToken: 'header.payload.sig');

      when(
        () => api.post<Map<String, dynamic>>(
          ApiEndpoints.googleLogin,
          skipAuth: true,
          data: {'idToken': 'header.payload.sig'},
        ),
      ).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: ApiEndpoints.googleLogin),
          statusCode: 200,
          data: {
            'data': {
              'accessToken': 'shiromeda_access_jwt',
              'refreshToken': 'shiromeda_refresh_jwt',
              'isNewUser': true,
              'user': {
                'id': 'usr-google-1',
                'fullName': 'Mebrat Eliyas',
                'email': 'mebrateliyas@gmail.com',
                'phone': '',
                'isVerified': true,
                'emailVerified': true,
                'walletBalance': 0,
              },
            },
          },
        ),
      );
      when(() => api.post<void>(ApiEndpoints.logout)).thenAnswer(
        (_) async => Response<void>(
          requestOptions: RequestOptions(path: ApiEndpoints.logout),
          statusCode: 200,
        ),
      );

      final outcome =
          await container.read(authProvider.notifier).signInWithGoogle();
      final authed = container.read(authProvider);

      expect(outcome.authenticated, isTrue);
      expect(authed.isAuthenticated, isTrue);
      expect(authed.user?.email, 'mebrateliyas@gmail.com');
      verify(
        () => tokenStorage.saveTokens(
          accessToken: 'shiromeda_access_jwt',
          refreshToken: 'shiromeda_refresh_jwt',
        ),
      ).called(1);

      await container.read(authProvider.notifier).logout();
      expect(container.read(authProvider).isAuthenticated, isFalse);
      expect(googleService.signOutCalls, 1);
      verify(() => tokenStorage.clearTokens()).called(1);
    });

    test('Guides user cleanly when existing email account requires linking',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      googleService.onAuthenticate =
          () => const GoogleIdTokenResult(idToken: 'header.payload.sig2');

      when(
        () => api.post<Map<String, dynamic>>(
          ApiEndpoints.googleLogin,
          skipAuth: true,
          data: {'idToken': 'header.payload.sig2'},
        ),
      ).thenThrow(
        const ApiException(
          message: 'Account exists. Confirm linking.',
          kind: ApiErrorKind.conflict,
          statusCode: 409,
          code: 'ACCOUNT_LINK_REQUIRED',
          details: {'email': 'hanna@shiromeda.et'},
        ),
      );

      when(
        () => api.post<Map<String, dynamic>>(
          ApiEndpoints.googleLogin,
          skipAuth: true,
          data: {
            'idToken': 'header.payload.sig2',
            'confirmLink': true,
          },
        ),
      ).thenAnswer(
        (_) async => Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: ApiEndpoints.googleLogin),
          statusCode: 200,
          data: {
            'data': {
              'accessToken': 'linked_access',
              'refreshToken': 'linked_refresh',
              'linkedExistingAccount': true,
              'user': {
                'id': 'usr-existing-1',
                'fullName': 'Hanna Tadesse',
                'email': 'hanna@shiromeda.et',
                'phone': '+251911223344',
                'isVerified': true,
                'walletBalance': 4200,
              },
            },
          },
        ),
      );

      final firstOutcome =
          await container.read(authProvider.notifier).signInWithGoogle();
      expect(firstOutcome.requiresLinkConfirmation, isTrue);
      expect(firstOutcome.linkEmail, 'hanna@shiromeda.et');
      expect(firstOutcome.pendingIdToken, 'header.payload.sig2');

      final secondOutcome = await container
          .read(authProvider.notifier)
          .confirmGoogleAccountLink(idToken: firstOutcome.pendingIdToken!);
      expect(secondOutcome.authenticated, isTrue);
      expect(container.read(authProvider).user?.walletBalance, 4200);
    });

    test('Maps network failure cleanly with retryable flag', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      googleService.onAuthenticate = () => throw const GoogleAuthClientException(
            'Please check your internet connection and try again.',
            isNetworkError: true,
          );

      final outcome =
          await container.read(authProvider.notifier).signInWithGoogle();
      final state = container.read(authProvider);

      expect(outcome.authenticated, isFalse);
      expect(outcome.isRetryableServerOrNetworkError, isTrue);
      expect(
        state.error,
        'Please check your internet connection and try again.',
      );
      expect(state.isRetryableError, isTrue);
    });

    testWidgets(
        'LoginScreen and RegisterScreen render Continue with Google and OR divider',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: ShiromedaTheme.light,
            home: const LoginScreen(),
          ),
        ),
      );
      expect(find.text('OR'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: ShiromedaTheme.dark,
            home: const RegisterScreen(),
          ),
        ),
      );
      expect(find.text('OR'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.byType(GoogleLogoMark), findsOneWidget);
    });
  });
}

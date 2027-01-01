import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_router.dart';
import '../core/network/api_exception.dart';
import '../core/services/google_auth_service.dart';
import '../models/auth_response.dart';
import '../models/user_model.dart';
import 'core_providers.dart';
import 'notifications_provider.dart';

enum AuthStatus { unknown, unauthenticated, sessionExpired, authenticated }

class GoogleAuthOutcome {
  const GoogleAuthOutcome({
    this.authenticated = false,
    this.cancelled = false,
    this.requiresLinkConfirmation = false,
    this.linkEmail,
    this.pendingIdToken,
    this.isRetryableServerOrNetworkError = false,
  });

  final bool authenticated;
  final bool cancelled;
  final bool requiresLinkConfirmation;
  final String? linkEmail;
  final String? pendingIdToken;
  final bool isRetryableServerOrNetworkError;
}

class AuthState {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isBusy = false,
    this.isGoogleBusy = false,
    this.uploadProgress = 0,
    this.error,
    this.errorCode,
    this.isRetryableError = false,
    this.requiresVerification = false,
    this.isAccountDisabled = false,
    this.isOfflineProfile = false,
    this.profileLastUpdated,
    this.onboardingSeen = false,
    this.rememberMe = true,
  });

  final AuthStatus status;
  final UserModel? user;
  final bool isBusy;
  final bool isGoogleBusy;
  final double uploadProgress;
  final String? error;
  final String? errorCode;
  final bool isRetryableError;
  final bool requiresVerification;
  final bool isAccountDisabled;
  final bool isOfflineProfile;
  final DateTime? profileLastUpdated;
  final bool onboardingSeen;
  final bool rememberMe;

  bool get isAuthenticated => status == AuthStatus.authenticated && user != null;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    bool clearUser = false,
    bool? isBusy,
    bool? isGoogleBusy,
    double? uploadProgress,
    String? error,
    bool clearError = false,
    String? errorCode,
    bool? isRetryableError,
    bool? requiresVerification,
    bool? isAccountDisabled,
    bool? isOfflineProfile,
    DateTime? profileLastUpdated,
    bool? onboardingSeen,
    bool? rememberMe,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isBusy: isBusy ?? this.isBusy,
      isGoogleBusy: isGoogleBusy ?? this.isGoogleBusy,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      error: clearError ? null : (error ?? this.error),
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      isRetryableError:
          clearError ? false : (isRetryableError ?? this.isRetryableError),
      requiresVerification:
          clearError ? false : (requiresVerification ?? this.requiresVerification),
      isAccountDisabled:
          clearError ? false : (isAccountDisabled ?? this.isAccountDisabled),
      isOfflineProfile: isOfflineProfile ?? this.isOfflineProfile,
      profileLastUpdated: profileLastUpdated ?? this.profileLastUpdated,
      onboardingSeen: onboardingSeen ?? this.onboardingSeen,
      rememberMe: rememberMe ?? this.rememberMe,
    );
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    final cache = ref.read(localCacheServiceProvider);

    ref.listen<int>(sessionExpiredTickProvider, (prev, next) {
      if (prev != null && next > prev) {
        ref.read(authRepositoryProvider).clearLocalSession();
        state = state.copyWith(
          status: AuthStatus.sessionExpired,
          clearUser: true,
          error: 'Your session expired. Please sign in again.',
        );
      }
    });

    return AuthState(
      onboardingSeen: cache.getOnboardingSeen(),
      rememberMe: cache.getRememberMe(),
    );
  }

  Future<void> bootstrapSession() async {
    final repo = ref.read(authRepositoryProvider);
    final cache = ref.read(localCacheServiceProvider);
    final hasToken = await repo.hasStoredSession();

    if (!hasToken) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
      );
      return;
    }

    // If user unchecked "Remember me", do not persist session across restarts.
    if (!cache.getRememberMe()) {
      await repo.clearLocalSession();
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
      );
      return;
    }

    // Fast cold-start path: restore cached user profile immediately (<10ms)
    // so the user lands on Home right away, then revalidate silently in background.
    final cachedUser = repo.getCachedUser();
    if (cachedUser != null) {
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: cachedUser,
        isOfflineProfile: false,
        profileLastUpdated: repo.getCachedUserUpdatedAt(),
        clearError: true,
      );
      _initPushNotifications();
      unawaited(_revalidateSessionInBackground());
      return;
    }

    await _revalidateSessionBlocking();
  }

  Future<void> _revalidateSessionInBackground() async {
    final repo = ref.read(authRepositoryProvider);
    try {
      final user = await repo.fetchCurrentUser();
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        isOfflineProfile: false,
        profileLastUpdated: DateTime.now(),
        clearError: true,
      );
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.unauthorized) {
        await repo.clearLocalSession();
        state = state.copyWith(
          status: AuthStatus.sessionExpired,
          clearUser: true,
          error: 'Your session expired. Please sign in again.',
        );
      } else if (e.isNetworkIssue) {
        state = state.copyWith(isOfflineProfile: true);
      }
    } catch (_) {}
  }

  Future<void> _revalidateSessionBlocking() async {
    final repo = ref.read(authRepositoryProvider);
    try {
      final user = await repo.fetchCurrentUser();
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        isOfflineProfile: false,
        profileLastUpdated: DateTime.now(),
        clearError: true,
      );
      _initPushNotifications();
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.unauthorized) {
        await repo.clearLocalSession();
        state = state.copyWith(
          status: AuthStatus.sessionExpired,
          clearUser: true,
          error: 'Your session expired. Please sign in again.',
        );
      } else if (e.isNetworkIssue) {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          error: e.message,
        );
      } else {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          error: e.message,
        );
      }
    } catch (_) {
      state = state.copyWith(status: AuthStatus.unauthenticated);
    }
  }

  Future<void> completeOnboarding() async {
    await ref.read(localCacheServiceProvider).setOnboardingSeen(true);
    state = state.copyWith(onboardingSeen: true);
  }

  Future<void> setRememberMe(bool value) async {
    await ref.read(localCacheServiceProvider).setRememberMe(value);
    state = state.copyWith(rememberMe: value);
  }

  void clearError() {
    if (state.error != null) {
      state = state.copyWith(clearError: true);
    }
  }

  void setError(String message) {
    state = state.copyWith(isBusy: false, isGoogleBusy: false, error: message);
  }

  Future<AuthResponse?> login({
    required String identifier,
    required String password,
    bool rememberMe = true,
  }) async {
    if (state.isBusy || state.isGoogleBusy) return null;
    state = state.copyWith(isBusy: true, clearError: true);

    final cache = ref.read(localCacheServiceProvider);
    await cache.setRememberMe(rememberMe);
    await cache.setRememberedIdentifier(rememberMe ? identifier : null);

    try {
      final repo = ref.read(authRepositoryProvider);
      final res = await repo.login(identifier: identifier, password: password);
      if (res.requiresOtp) {
        state = state.copyWith(isBusy: false, rememberMe: rememberMe);
        return res;
      }
      final user = res.user ?? await repo.fetchCurrentUser();
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        isOfflineProfile: false,
        profileLastUpdated: DateTime.now(),
        isBusy: false,
        rememberMe: rememberMe,
      );
      _initPushNotifications();
      return res;
    } on ApiException catch (e) {
      state = state.copyWith(
        isBusy: false,
        error: _friendlyAuthError(e),
        errorCode: e.code,
        requiresVerification: e.isUnverifiedAccount,
        isAccountDisabled: e.isAccountDisabled,
      );
      return null;
    }
  }

  String _friendlyAuthError(ApiException e) {
    final code = e.code?.toUpperCase() ?? '';
    if (e.isAccountDisabled) {
      return 'Your account has been disabled. Please contact Shiromeda Support.';
    }
    if (e.isUnverifiedAccount) {
      return 'Your account is not verified yet. Please verify with your OTP code.';
    }
    if (code == 'INVALID_CREDENTIALS' || e.kind == ApiErrorKind.unauthorized) {
      return e.message.isNotEmpty
          ? e.message
          : 'Incorrect email/phone or password.';
    }
    if (code == 'USER_NOT_FOUND' || e.kind == ApiErrorKind.notFound) {
      return 'No Shiromeda account found with those details.';
    }
    return e.message;
  }

  /// Completes authentication from an already-issued Google ID token (used by
  /// Web GIS `authenticationEvents` after the user clicks the official button).
  Future<GoogleAuthOutcome> signInWithVerifiedGoogleIdToken(
    String idToken, {
    bool rememberMe = true,
  }) async {
    if (state.isBusy || state.isGoogleBusy) {
      return const GoogleAuthOutcome(cancelled: true);
    }
    state = state.copyWith(isGoogleBusy: true, clearError: true);
    return _exchangeGoogleIdToken(
      idToken,
      confirmLink: false,
      rememberMe: rememberMe,
    );
  }

  /// Launches Google Sign-In, obtains a short-lived ID token, and sends it to
  /// `POST /api/auth/google` for server-side verification & account setup.
  Future<GoogleAuthOutcome> signInWithGoogle({
    bool rememberMe = true,
  }) async {
    if (state.isBusy || state.isGoogleBusy) {
      return const GoogleAuthOutcome(cancelled: true);
    }
    state = state.copyWith(isGoogleBusy: true, clearError: true);

    try {
      final googleService = ref.read(googleAuthServiceProvider);
      final tokenResult = await googleService.authenticateForIdToken();
      if (tokenResult.cancelled || !tokenResult.hasToken) {
        state = state.copyWith(isGoogleBusy: false, clearError: true);
        return const GoogleAuthOutcome(cancelled: true);
      }

      return await _exchangeGoogleIdToken(
        tokenResult.idToken!,
        confirmLink: false,
        rememberMe: rememberMe,
      );
    } on GoogleAuthClientException catch (e) {
      state = state.copyWith(
        isGoogleBusy: false,
        error: e.message,
        isRetryableError: e.isNetworkError,
      );
      return GoogleAuthOutcome(
        isRetryableServerOrNetworkError: e.isNetworkError,
      );
    } catch (_) {
      state = state.copyWith(
        isGoogleBusy: false,
        error: 'Unable to sign in with Google. Please try again.',
      );
      return const GoogleAuthOutcome();
    }
  }

  /// Completes Google sign-in after the user explicitly confirms linking an
  /// existing password-protected Shiromeda account with the same verified email.
  Future<GoogleAuthOutcome> confirmGoogleAccountLink({
    required String idToken,
    bool rememberMe = true,
  }) async {
    if (state.isBusy || state.isGoogleBusy) {
      return const GoogleAuthOutcome(cancelled: true);
    }
    state = state.copyWith(isGoogleBusy: true, clearError: true);
    return _exchangeGoogleIdToken(
      idToken,
      confirmLink: true,
      rememberMe: rememberMe,
    );
  }

  Future<GoogleAuthOutcome> _exchangeGoogleIdToken(
    String idToken, {
    required bool confirmLink,
    required bool rememberMe,
  }) async {
    try {
      final cache = ref.read(localCacheServiceProvider);
      await cache.setRememberMe(rememberMe);

      final repo = ref.read(authRepositoryProvider);
      final res = await repo.signInWithGoogle(
        idToken: idToken,
        confirmLink: confirmLink,
      );
      final user = res.user ?? await repo.fetchCurrentUser();
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        isOfflineProfile: false,
        profileLastUpdated: DateTime.now(),
        isGoogleBusy: false,
        rememberMe: rememberMe,
        clearError: true,
      );
      _initPushNotifications();
      return const GoogleAuthOutcome(authenticated: true);
    } on ApiException catch (e) {
      final code = e.code?.toUpperCase() ?? '';
      if (code == 'ACCOUNT_LINK_REQUIRED') {
        final email = e.details?['email']?.toString() ?? 'your existing account';
        state = state.copyWith(isGoogleBusy: false, clearError: true);
        return GoogleAuthOutcome(
          requiresLinkConfirmation: true,
          linkEmail: email,
          pendingIdToken: idToken,
        );
      }

      final isMissingEndpoint =
          e.statusCode == 404 || e.kind == ApiErrorKind.notFound;
      final isConfigError = code == 'GOOGLE_AUTH_NOT_CONFIGURED';
      final retryable = !isConfigError &&
          (e.isNetworkIssue || e.kind == ApiErrorKind.server || (e.statusCode ?? 0) >= 500);
      final friendly = isMissingEndpoint
          ? 'Google Sign-In API is not deployed on the connected backend yet (404).'
          : isConfigError
              ? (e.message.isNotEmpty
                  ? e.message
                  : 'Google Sign-In is not configured on the server yet.')
              : e.isNetworkIssue
                  ? 'Please check your internet connection and try again.'
                  : e.isAccountDisabled
                      ? 'Your account has been disabled. Please contact Shiromeda Support.'
                      : retryable
                          ? 'Shiromeda servers are temporarily unavailable. Please try again.'
                          : (e.message.isNotEmpty
                              ? e.message
                              : 'Unable to sign in with Google. Please try again.');

      state = state.copyWith(
        isGoogleBusy: false,
        error: friendly,
        errorCode: e.code,
        isRetryableError: retryable,
        isAccountDisabled: e.isAccountDisabled,
      );
      return GoogleAuthOutcome(isRetryableServerOrNetworkError: retryable);
    } catch (_) {
      state = state.copyWith(
        isGoogleBusy: false,
        error: 'Unable to sign in with Google. Please try again.',
      );
      return const GoogleAuthOutcome();
    }
  }

  Future<AuthResponse?> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
    File? profileImage,
  }) async {
    if (state.isBusy || state.isGoogleBusy) return null;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final repo = ref.read(authRepositoryProvider);
      final res = await repo.register(
        fullName: fullName,
        phone: phone,
        email: email,
        password: password,
        profileImage: profileImage,
      );
      if (res.requiresOtp) {
        state = state.copyWith(isBusy: false);
        return res;
      }
      final user = res.user ?? await repo.fetchCurrentUser();
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        isOfflineProfile: false,
        profileLastUpdated: DateTime.now(),
        isBusy: false,
      );
      _initPushNotifications();
      return res;
    } on ApiException catch (e) {
      final message = e.kind == ApiErrorKind.conflict
          ? 'An account with this email or phone number already exists.'
          : e.message;
      state = state.copyWith(isBusy: false, error: message, errorCode: e.code);
      return null;
    }
  }

  Future<bool> verifyOtp({
    required String code,
    String? identifier,
    String? otpReference,
    String? purpose,
  }) async {
    if (state.isBusy) return false;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final repo = ref.read(authRepositoryProvider);
      final res = await repo.verifyOtp(
        code: code,
        identifier: identifier,
        otpReference: otpReference,
        purpose: purpose,
      );
      final user = res.user ?? await repo.fetchCurrentUser();
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: user,
        isOfflineProfile: false,
        profileLastUpdated: DateTime.now(),
        isBusy: false,
      );
      _initPushNotifications();
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isBusy: false, error: e.message, errorCode: e.code);
      return false;
    }
  }

  Future<ProfileUpdateResult?> updateProfile({
    required String fullName,
    required String phone,
    required String location,
    String? email,
    String? username,
    String? bio,
    File? profileImage,
  }) async {
    if (state.isBusy) return null;
    state = state.copyWith(isBusy: true, uploadProgress: 0, clearError: true);
    try {
      final result = await ref.read(authRepositoryProvider).updateProfile(
            fullName: fullName,
            phone: phone,
            location: location,
            email: email,
            username: username,
            bio: bio,
            profileImage: profileImage,
            onUploadProgress: (p) => state = state.copyWith(uploadProgress: p),
          );
      state = state.copyWith(
        user: result.user,
        isBusy: false,
        uploadProgress: 1.0,
        isOfflineProfile: false,
        profileLastUpdated: DateTime.now(),
      );
      return result;
    } on ApiException catch (e) {
      state = state.copyWith(isBusy: false, uploadProgress: 0, error: e.message);
      return null;
    }
  }

  Future<bool> verifyContactChange({
    required String code,
    String? identifier,
    String? otpReference,
  }) async {
    if (state.isBusy) return false;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final user = await ref.read(authRepositoryProvider).verifyContactChange(
            code: code,
            identifier: identifier,
            otpReference: otpReference,
          );
      state = state.copyWith(
        user: user,
        isBusy: false,
        isOfflineProfile: false,
        profileLastUpdated: DateTime.now(),
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isBusy: false, error: e.message);
      return false;
    }
  }

  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (state.isBusy) return null;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final message = await ref.read(authRepositoryProvider).changePassword(
            currentPassword: currentPassword,
            newPassword: newPassword,
          );
      state = state.copyWith(isBusy: false);
      return message ?? 'Password updated successfully.';
    } on ApiException catch (e) {
      state = state.copyWith(isBusy: false, error: e.message);
      return null;
    }
  }

  Future<String?> deleteAccount({
    String? password,
    String? reason,
    String? otpCode,
  }) async {
    if (state.isBusy) return null;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final message = await ref.read(authRepositoryProvider).deleteAccount(
            password: password,
            reason: reason,
            otpCode: otpCode,
          );
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
        isBusy: false,
        clearError: true,
      );
      return message ?? 'Your account has been permanently deleted.';
    } on ApiException catch (e) {
      state = state.copyWith(isBusy: false, error: e.message, errorCode: e.code);
      return null;
    }
  }

  Future<void> refreshUser() async {
    if (!state.isAuthenticated) return;
    try {
      final user = await ref.read(authRepositoryProvider).fetchCurrentUser();
      state = state.copyWith(
        user: user,
        isOfflineProfile: false,
        profileLastUpdated: DateTime.now(),
      );
    } catch (_) {}
  }

  void updateLocalWalletBalance(double newBalance) {
    final current = state.user;
    if (current != null) {
      state = state.copyWith(
        user: current.copyWith(walletBalance: newBalance),
      );
    }
  }

  Future<void> logout() async {
    state = state.copyWith(isBusy: true);
    final pushToken = ref.read(pushNotificationServiceProvider).currentToken;
    await ref.read(authRepositoryProvider).logout(fcmToken: pushToken);
    await ref.read(googleAuthServiceProvider).signOut();
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUser: true,
      isBusy: false,
      isGoogleBusy: false,
      clearError: true,
    );
  }

  void _initPushNotifications() {
    final pushService = ref.read(pushNotificationServiceProvider);
    final authRepo = ref.read(authRepositoryProvider);
    pushService.initializeSafely(
      onTokenReady: (token) async {
        try {
          await authRepo.registerDeviceToken(token);
        } catch (_) {}
      },
      onForegroundMessage: (_) {
        ref.read(notificationsProvider.notifier).refreshUnreadCount();
        ref.read(notificationsProvider.notifier).loadInitial();
      },
      onNotificationOpened: (deepLink) {
        if (!state.isAuthenticated) return;
        ref.read(appRouterProvider).push(deepLink);
      },
    );
  }
}

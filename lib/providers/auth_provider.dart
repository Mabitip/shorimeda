import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_router.dart';
import '../core/network/api_exception.dart';
import '../models/auth_response.dart';
import '../models/user_model.dart';
import 'core_providers.dart';
import 'notifications_provider.dart';

enum AuthStatus { unknown, unauthenticated, sessionExpired, authenticated }

class AuthState {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isBusy = false,
    this.uploadProgress = 0,
    this.error,
    this.errorCode,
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
  final double uploadProgress;
  final String? error;
  final String? errorCode;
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
    double? uploadProgress,
    String? error,
    bool clearError = false,
    String? errorCode,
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
      uploadProgress: uploadProgress ?? this.uploadProgress,
      error: clearError ? null : (error ?? this.error),
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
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
        // Offline resilience: show non-sensitive cached profile if available.
        final cachedUser = repo.getCachedUser();
        if (cachedUser != null) {
          state = state.copyWith(
            status: AuthStatus.authenticated,
            user: cachedUser,
            isOfflineProfile: true,
            profileLastUpdated: repo.getCachedUserUpdatedAt(),
            clearError: true,
          );
        } else {
          state = state.copyWith(
            status: AuthStatus.unauthenticated,
            error: e.message,
          );
        }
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

  Future<AuthResponse?> login({
    required String identifier,
    required String password,
    bool rememberMe = true,
  }) async {
    if (state.isBusy) return null;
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

  Future<AuthResponse?> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
    File? profileImage,
  }) async {
    if (state.isBusy) return null;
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
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUser: true,
      isBusy: false,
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

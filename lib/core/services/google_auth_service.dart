import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../config/oauth_config.dart';

/// Result returned from [GoogleAuthService.authenticateForIdToken].
class GoogleIdTokenResult {
  const GoogleIdTokenResult({
    this.idToken,
    this.cancelled = false,
  });

  const GoogleIdTokenResult.cancelled()
      : idToken = null,
        cancelled = true;

  final String? idToken;
  final bool cancelled;

  bool get hasToken => !cancelled && idToken != null && idToken!.isNotEmpty;
}

class GoogleAuthClientException implements Exception {
  const GoogleAuthClientException(
    this.message, {
    this.isNetworkError = false,
    this.isConfigurationError = false,
  });

  final String message;
  final bool isNetworkError;
  final bool isConfigurationError;

  @override
  String toString() => message;
}

/// Thin wrapper around Google's official `google_sign_in` SDK (`GoogleSignIn.instance`).
/// Handles one-time initialization, Web GIS stream authentication events,
/// Android/iOS native interactive authentication, account switching on logout,
/// and friendly error mapping.
class GoogleAuthService {
  GoogleSignIn get _sdk => GoogleSignIn.instance;
  Future<void>? _initFuture;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _eventSub;
  final StreamController<String> _webIdTokenController =
      StreamController<String>.broadcast();
  final StreamController<String> _webErrorController =
      StreamController<String>.broadcast();

  bool get supportsDirectAuthenticate => !kIsWeb && _sdk.supportsAuthenticate();
  Stream<String> get webIdTokenEvents => _webIdTokenController.stream;
  Stream<String> get webErrorEvents => _webErrorController.stream;

  Future<void> ensureInitialized() {
    _initFuture ??= _initializeInternal();
    return _initFuture!;
  }

  Future<void> _initializeInternal() async {
    final webId = OAuthConfig.webClientId;
    final iosId = OAuthConfig.iosClientId;
    await _sdk.initialize(
      clientId: kIsWeb
          ? (webId.isNotEmpty ? webId : null)
          : (defaultTargetPlatform == TargetPlatform.iOS && iosId.isNotEmpty
              ? iosId
              : null),
      serverClientId: !kIsWeb && webId.isNotEmpty ? webId : null,
    );

    _eventSub ??= _sdk.authenticationEvents.listen(
      (event) {
        if (event is GoogleSignInAuthenticationEventSignIn) {
          final idToken = event.user.authentication.idToken;
          if (idToken != null && idToken.isNotEmpty) {
            _webIdTokenController.add(idToken);
          }
        }
      },
      onError: (Object err) {
        debugPrint('[GoogleAuth] stream event error: $err');
        if (err is GoogleSignInException) {
          if (err.code == GoogleSignInExceptionCode.canceled ||
              err.code == GoogleSignInExceptionCode.interrupted) {
            return;
          }
          if (err.code == GoogleSignInExceptionCode.clientConfigurationError ||
              err.code == GoogleSignInExceptionCode.providerConfigurationError) {
            _webErrorController.add(
              'Google Sign-In client configuration mismatch. Check authorized origins.',
            );
            return;
          }
        }
        _webErrorController.add(
          'Unable to sign in with Google. Please try again.',
        );
      },
    );
  }

  /// Launches interactive Google authentication on Android/iOS and returns an
  /// ID token for backend verification.
  Future<GoogleIdTokenResult> authenticateForIdToken() async {
    try {
      if (!OAuthConfig.isConfigured) {
        throw const GoogleAuthClientException(
          'Google Sign-In is not configured yet for this app build.',
          isConfigurationError: true,
        );
      }

      await ensureInitialized();

      if (!_sdk.supportsAuthenticate()) {
        final attempt = _sdk.attemptLightweightAuthentication(
          reportAllExceptions: true,
        );
        final account = attempt != null ? await attempt : null;
        if (account == null) {
          return const GoogleIdTokenResult.cancelled();
        }
        final idToken = account.authentication.idToken;
        if (idToken == null || idToken.isEmpty) {
          throw const GoogleAuthClientException(
            'Unable to sign in with Google. Please try again.',
          );
        }
        return GoogleIdTokenResult(idToken: idToken);
      }

      final account = await _sdk.authenticate(
        scopeHint: const ['email', 'profile', 'openid'],
      );
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const GoogleAuthClientException(
          'Unable to verify your Google account token. Please try again.',
        );
      }
      return GoogleIdTokenResult(idToken: idToken);
    } on GoogleAuthClientException {
      rethrow;
    } on GoogleSignInException catch (e) {
      debugPrint('[GoogleAuth] GoogleSignInException(${e.code}): ${e.description}');
      switch (e.code) {
        case GoogleSignInExceptionCode.canceled:
        case GoogleSignInExceptionCode.interrupted:
          return const GoogleIdTokenResult.cancelled();
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          throw const GoogleAuthClientException(
            'Google Sign-In configuration is incomplete. Check SHA-1 or Client ID.',
            isConfigurationError: true,
          );
        case GoogleSignInExceptionCode.uiUnavailable:
          throw const GoogleAuthClientException(
            'Google Play Services is currently unavailable on this device.',
          );
        default:
          final desc = (e.description ?? '').toLowerCase();
          if (desc.contains('network') ||
              desc.contains('internet') ||
              desc.contains('timeout') ||
              desc.contains('connection')) {
            throw const GoogleAuthClientException(
              'Please check your internet connection and try again.',
              isNetworkError: true,
            );
          }
          throw const GoogleAuthClientException(
            'Unable to sign in with Google. Please try again.',
          );
      }
    } on PlatformException catch (e) {
      debugPrint('[GoogleAuth] PlatformException(${e.code}): ${e.message}');
      final msg = '${e.code} ${e.message ?? ''}'.toLowerCase();
      if (msg.contains('cancel')) {
        return const GoogleIdTokenResult.cancelled();
      }
      if (msg.contains('network') || msg.contains('7:')) {
        throw const GoogleAuthClientException(
          'Please check your internet connection and try again.',
          isNetworkError: true,
        );
      }
      throw const GoogleAuthClientException(
        'Unable to sign in with Google. Please try again.',
      );
    } catch (e) {
      debugPrint('[GoogleAuth] unexpected error: $e');
      throw const GoogleAuthClientException(
        'Unable to sign in with Google. Please try again.',
      );
    }
  }

  Future<void> signOut() async {
    try {
      await ensureInitialized();
      await _sdk.signOut();
    } catch (_) {}
  }

  Future<void> disconnect() async {
    try {
      await ensureInitialized();
      await _sdk.disconnect();
    } catch (_) {}
  }

  void dispose() {
    _eventSub?.cancel();
    _webIdTokenController.close();
    _webErrorController.close();
  }
}

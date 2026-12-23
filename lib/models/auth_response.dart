import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';
import 'user_model.dart';

@immutable
class AuthResponse {
  const AuthResponse({
    required this.accessToken,
    this.refreshToken,
    this.user,
    this.requiresOtp = false,
    this.otpReference,
    this.resetToken,
    this.message,
    this.isNewUser = false,
    this.linkedExistingAccount = false,
  });

  final String accessToken;
  final String? refreshToken;
  final UserModel? user;
  final bool requiresOtp;
  final String? otpReference;
  final String? resetToken;
  final String? message;
  final bool isNewUser;
  final bool linkedExistingAccount;

  factory AuthResponse.fromJson(Map<String, dynamic> raw) {
    final json = JsonHelpers.unwrapData(raw);
    final userJson = json['user'];
    return AuthResponse(
      accessToken: JsonHelpers.str(json, ['accessToken', 'access_token', 'token']),
      refreshToken: JsonHelpers.strOrNull(json, ['refreshToken', 'refresh_token']),
      user: userJson is Map<String, dynamic> ? UserModel.fromJson(userJson) : null,
      requiresOtp: JsonHelpers.boolean(json, ['requiresOtp', 'requires_otp']),
      otpReference: JsonHelpers.strOrNull(json, ['otpReference', 'otp_reference']),
      resetToken: JsonHelpers.strOrNull(json, ['resetToken', 'reset_token']),
      message: JsonHelpers.strOrNull(json, ['message']),
      isNewUser: JsonHelpers.boolean(json, ['isNewUser', 'is_new_user']),
      linkedExistingAccount: JsonHelpers.boolean(
        json,
        ['linkedExistingAccount', 'linked_existing_account'],
      ),
    );
  }
}

@immutable
class ProfileUpdateResult {
  const ProfileUpdateResult({
    required this.user,
    this.requiresVerification = false,
    this.otpReference,
    this.pendingIdentifier,
    this.message,
  });

  final UserModel user;
  final bool requiresVerification;
  final String? otpReference;
  final String? pendingIdentifier;
  final String? message;
}

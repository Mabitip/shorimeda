import 'dart:io';
import 'package:dio/dio.dart';
import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/services/image_compression_service.dart';
import '../core/storage/local_cache_service.dart';
import '../core/storage/secure_token_storage.dart';
import '../core/utils/json_helpers.dart';
import '../core/utils/local_media_helper.dart';
import '../models/auth_response.dart';
import '../models/user_model.dart';

class AuthRepository {
  AuthRepository({
    required ApiClient apiClient,
    required this._tokenStorage,
    required this._imageService,
    required this._cache,
  }) : _api = apiClient;

  final ApiClient _api;
  final SecureTokenStorage _tokenStorage;
  final ImageCompressionService _imageService;
  final LocalCacheService _cache;

  Future<bool> hasStoredSession() async {
    final token = await _tokenStorage.getAccessToken();
    return token != null && token.isNotEmpty;
  }

  Future<void> clearLocalSession() async {
    await _tokenStorage.clearTokens();
    await _cache.clearSessionCaches();
  }

  UserModel? getCachedUser() {
    final json = _cache.getCachedUser();
    if (json == null) return null;
    return UserModel.fromJson(json);
  }

  DateTime? getCachedUserUpdatedAt() => _cache.getCachedUserUpdatedAt();

  Future<AuthResponse> login({
    required String identifier,
    required String password,
  }) async {
    final trimmed = identifier.trim();
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.login,
      skipAuth: true,
      data: {
        'identifier': trimmed,
        if (trimmed.contains('@')) 'email': trimmed else 'phone': trimmed,
        'password': password,
      },
    );
    final auth = AuthResponse.fromJson(res.data ?? const {});
    if (!auth.requiresOtp && auth.accessToken.isNotEmpty) {
      await _tokenStorage.saveTokens(
        accessToken: auth.accessToken,
        refreshToken: auth.refreshToken,
      );
      if (auth.user != null) {
        await _cache.cacheUser(auth.user!.toJson());
      }
    }
    return auth;
  }

  Future<AuthResponse> signInWithGoogle({
    required String idToken,
    bool confirmLink = false,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.googleLogin,
      skipAuth: true,
      data: {
        'idToken': idToken,
        if (confirmLink) 'confirmLink': true,
      },
    );
    final auth = AuthResponse.fromJson(res.data ?? const {});
    if (auth.accessToken.isNotEmpty) {
      await _tokenStorage.saveTokens(
        accessToken: auth.accessToken,
        refreshToken: auth.refreshToken,
      );
      if (auth.user != null) {
        await _cache.cacheUser(auth.user!.toJson());
      }
    }
    return auth;
  }

  Future<AuthResponse> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
    File? profileImage,
  }) async {
    dynamic payload;
    Options? options;

    if (profileImage != null) {
      payload = FormData.fromMap({
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'password': password,
        'profileImage': await LocalMediaHelper.toMultipartFile(
          profileImage,
          imageService: _imageService,
          maxDimension: 900,
          quality: 80,
          fallbackName: 'avatar.jpg',
        ),
      });
      options = Options(contentType: 'multipart/form-data');
    } else {
      payload = {
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'password': password,
      };
    }

    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.register,
      skipAuth: true,
      data: payload,
      options: options,
    );
    final auth = AuthResponse.fromJson(res.data ?? const {});
    if (!auth.requiresOtp && auth.accessToken.isNotEmpty) {
      await _tokenStorage.saveTokens(
        accessToken: auth.accessToken,
        refreshToken: auth.refreshToken,
      );
      if (auth.user != null) {
        await _cache.cacheUser(auth.user!.toJson());
      }
    }
    return auth;
  }

  Future<AuthResponse> verifyOtp({
    required String code,
    String? identifier,
    String? otpReference,
    String? purpose,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.verifyOtp,
      skipAuth: true,
      data: {
        'code': code.trim(),
        'identifier': ?identifier?.trim(),
        'otpReference': ?otpReference,
        'purpose': ?purpose,
      },
    );
    final auth = AuthResponse.fromJson(res.data ?? const {});
    if (purpose != 'password_reset' && auth.accessToken.isNotEmpty) {
      await _tokenStorage.saveTokens(
        accessToken: auth.accessToken,
        refreshToken: auth.refreshToken,
      );
      if (auth.user != null) {
        await _cache.cacheUser(auth.user!.toJson());
      }
    }
    return auth;
  }

  Future<void> resendOtp({
    String? identifier,
    String? otpReference,
    String? purpose,
  }) async {
    await _api.post<void>(
      ApiEndpoints.resendOtp,
      skipAuth: true,
      data: {
        'identifier': ?identifier?.trim(),
        'otpReference': ?otpReference,
        'purpose': ?purpose,
      },
    );
  }

  Future<AuthResponse> forgotPassword({required String identifier}) async {
    final trimmed = identifier.trim();
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.forgotPassword,
      skipAuth: true,
      data: {
        'identifier': trimmed,
        if (trimmed.contains('@')) 'email': trimmed else 'phone': trimmed,
      },
    );
    return AuthResponse.fromJson(res.data ?? const {});
  }

  Future<String?> resetPassword({
    required String newPassword,
    String? identifier,
    String? otpReference,
    String? code,
    String? resetToken,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.resetPassword,
      skipAuth: true,
      data: {
        'newPassword': newPassword,
        'password': newPassword,
        if (identifier != null && identifier.trim().isNotEmpty)
          'identifier': identifier.trim(),
        'otpReference': ?otpReference,
        'code': ?code?.trim(),
        'resetToken': ?resetToken,
      },
    );
    final data = JsonHelpers.unwrapData(res.data);
    return data['message']?.toString();
  }

  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.changePassword,
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
    final data = JsonHelpers.unwrapData(res.data);
    final newAccess = JsonHelpers.strOrNull(data, ['accessToken', 'token']);
    final newRefresh = JsonHelpers.strOrNull(data, ['refreshToken']);
    if (newAccess != null && newAccess.isNotEmpty) {
      await _tokenStorage.saveTokens(
        accessToken: newAccess,
        refreshToken: newRefresh,
      );
    }
    return data['message']?.toString();
  }

  Future<UserModel> fetchCurrentUser() async {
    final res = await _api.get<Map<String, dynamic>>(ApiEndpoints.me);
    final data = JsonHelpers.unwrapData(res.data);
    final userJson = data['user'] is Map<String, dynamic>
        ? data['user'] as Map<String, dynamic>
        : data;
    final user = UserModel.fromJson(userJson);
    await _cache.cacheUser(user.toJson());
    return user;
  }

  Future<ProfileUpdateResult> updateProfile({
    required String fullName,
    required String phone,
    required String location,
    String? email,
    String? username,
    String? bio,
    File? profileImage,
    void Function(double progress)? onUploadProgress,
  }) async {
    Response<Map<String, dynamic>> res;
    if (profileImage != null) {
      final formData = FormData.fromMap({
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        'location': location.trim(),
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (username != null && username.isNotEmpty) 'username': username.trim(),
        if (bio != null) 'bio': bio.trim(),
        'profileImage': await LocalMediaHelper.toMultipartFile(
          profileImage,
          imageService: _imageService,
          maxDimension: 900,
          quality: 80,
          fallbackName: 'avatar.jpg',
        ),
      });
      res = await _api.post<Map<String, dynamic>>(
        ApiEndpoints.updateProfile,
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
        onSendProgress: (sent, total) {
          if (total > 0 && onUploadProgress != null) {
            onUploadProgress((sent / total).clamp(0.0, 1.0));
          }
        },
      );
    } else {
      res = await _api.patch<Map<String, dynamic>>(
        ApiEndpoints.updateProfile,
        data: {
          'fullName': fullName.trim(),
          'phone': phone.trim(),
          'location': location.trim(),
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
          if (username != null && username.isNotEmpty) 'username': username.trim(),
          if (bio != null) 'bio': bio.trim(),
        },
      );
    }

    final data = JsonHelpers.unwrapData(res.data);
    final userJson = data['user'] is Map<String, dynamic>
        ? data['user'] as Map<String, dynamic>
        : data;
    final user = UserModel.fromJson(userJson);
    await _cache.cacheUser(user.toJson());

    return ProfileUpdateResult(
      user: user,
      requiresVerification: JsonHelpers.boolean(
        data,
        ['requiresVerification', 'requiresOtp', 'requires_otp'],
      ),
      otpReference: JsonHelpers.strOrNull(data, ['otpReference', 'otp_reference']),
      pendingIdentifier: JsonHelpers.strOrNull(
        data,
        ['pendingIdentifier', 'pendingEmail', 'pendingPhone'],
      ),
      message: JsonHelpers.strOrNull(data, ['message']),
    );
  }

  Future<UserModel> verifyContactChange({
    required String code,
    String? identifier,
    String? otpReference,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.verifyContact,
      data: {
        'code': code.trim(),
        'identifier': ?identifier?.trim(),
        'otpReference': ?otpReference,
      },
    );
    final data = JsonHelpers.unwrapData(res.data);
    final userJson = data['user'] is Map<String, dynamic>
        ? data['user'] as Map<String, dynamic>
        : data;
    final user = UserModel.fromJson(userJson);
    await _cache.cacheUser(user.toJson());
    return user;
  }

  Future<String?> deleteAccount({
    String? password,
    String? reason,
    String? otpCode,
  }) async {
    final res = await _api.delete<Map<String, dynamic>>(
      ApiEndpoints.deleteAccount,
      data: {
        if (password != null && password.isNotEmpty) 'password': password,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        if (otpCode != null && otpCode.trim().isNotEmpty)
          'otpCode': otpCode.trim(),
      },
    );
    await clearLocalSession();
    final data = JsonHelpers.unwrapData(res.data);
    return data['message']?.toString();
  }

  Future<void> registerDeviceToken(String fcmToken) async {
    await _api.post<void>(
      ApiEndpoints.registerDevice,
      data: {
        'fcmToken': fcmToken,
        'token': fcmToken,
        'platform': 'android',
      },
    );
  }

  Future<void> unregisterDeviceToken(String? fcmToken) async {
    if (fcmToken == null || fcmToken.isEmpty) return;
    try {
      await _api.delete<void>(
        ApiEndpoints.unregisterDevice(Uri.encodeComponent(fcmToken)),
      );
    } catch (_) {}
  }

  Future<void> logout({String? fcmToken}) async {
    try {
      await unregisterDeviceToken(fcmToken);
      await _api.post<void>(ApiEndpoints.logout);
    } catch (_) {
      // Always clear local tokens even if server logout request fails offline.
    } finally {
      await clearLocalSession();
    }
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/device/device_identity.dart';
import '../../../core/flavor_config.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import '../../../data/models/api_response.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AuthRepository(apiClient);
});

class AuthSessionResult {
  final String accessToken;
  final String refreshToken;
  final SessionUserModel user;
  final TenantContextModel tenant;
  final bool isInitialPassword;

  /// The server asks for a personal password before the app is used (still on the academy's initial password).
  final bool mustChangePassword;

  AuthSessionResult({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
    required this.tenant,
    this.isInitialPassword = false,
    this.mustChangePassword = false,
  });

  factory AuthSessionResult.fromJson(Map<String, dynamic> json) {
    return AuthSessionResult(
      accessToken: json['accessToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      user: SessionUserModel.fromJson(
          json['user'] as Map<String, dynamic>? ?? {}),
      tenant: TenantContextModel.fromJson(
          json['tenant'] as Map<String, dynamic>? ?? {}),
      isInitialPassword: json['isInitialPassword'] as bool? ?? false,
      mustChangePassword: json['mustChangePassword'] as bool? ?? false,
    );
  }
}

class KioskQrModel {
  final String qrContent;
  final int secondsRemaining;
  final DateTime expiresAtUtc;

  KioskQrModel({
    required this.qrContent,
    required this.secondsRemaining,
    required this.expiresAtUtc,
  });

  factory KioskQrModel.fromJson(Map<String, dynamic> json) {
    return KioskQrModel(
      qrContent: json['qrContent'] as String? ?? '',
      secondsRemaining: json['secondsRemaining'] as int? ?? 0,
      expiresAtUtc: DateTime.tryParse(json['expiresAtUtc'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class AuthRepository {
  final ApiClient _apiClient;

  /// Phase 6: the second positional argument is accepted only for source compatibility with existing
  /// callers/tests and is ignored — authentication never reads or writes the local database.
  AuthRepository(this._apiClient, [Object? legacyLocalDatabase]);

  Future<Result<AuthSessionResult>> loginWithPassword(
      String username, String password) async {
    final cleanUsername =
        JalaliUtils.toEnglishDigits(username.trim().toLowerCase());
    final cleanPassword = JalaliUtils.toEnglishDigits(password.trim());

    // 1. Try backend API first (clear old session tokens/tenant first to prevent cross-tenant header pollution)
    _apiClient.clearSession();
    final deviceId = await DeviceIdentity.instance.getOrCreateDeviceId();
    final result = await _apiClient.post<AuthSessionResult>(
      ApiEndpoints.loginWithPassword,
      data: {
        'username': cleanUsername,
        'password': cleanPassword,
        'deviceId': deviceId,
        // Each academy has its own app: the account is looked up in this academy only.
        'tenantSlug': FlavorConfig.current.tenantSlug,
      },
      fromJson: (json) =>
          AuthSessionResult.fromJson(json as Map<String, dynamic>),
    );

    if (result.isSuccess) {
      _apiClient.setAuthToken(result.value.accessToken);
      _apiClient.setTenantId(result.value.tenant.tenantId);
      if (result.value.refreshToken.isNotEmpty) {
        await SecureTokenStorage.saveRefreshToken(result.value.refreshToken);
      }
      return result;
    }

    // Phase 6 (security): the offline/local-Drift login fallback was removed. It accepted seeded
    // credentials (admin/admin, Admin@123456, 123456), minted fake 'local-jwt-token-*' tokens and a
    // hardcoded tenant id. Authentication is server-only: a network failure is returned as-is.
    return result;
  }

  Future<Result<bool>> changePassword({
    required String userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    final cleanOld = oldPassword.trim();
    final cleanNew = newPassword.trim();

    // Try online API
    final result = await _apiClient.post<bool>(
      ApiEndpoints.changePassword,
      data: {
        'userId': userId,
        'oldPassword': cleanOld,
        'newPassword': cleanNew,
      },
      fromJson: (json) => true,
    );

    // Phase 6: the server is the only authority for passwords; nothing is stored locally.
    return result;
  }

  Future<Result<KioskQrModel>> getMyKioskQr() async {
    return _apiClient.get<KioskQrModel>(
      ApiEndpoints.myKioskQr,
      fromJson: (json) => KioskQrModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<Result<bool>> sendOtp(String phoneNumber) async {
    return _apiClient.post<bool>(
      ApiEndpoints.sendOtp,
      data: {'phoneNumber': phoneNumber},
      fromJson: (json) => true,
    );
  }

  Future<Result<AuthSessionResult>> verifyOtp(
      String phoneNumber, String otpCode) async {
    final deviceId = await DeviceIdentity.instance.getOrCreateDeviceId();
    final result = await _apiClient.post<AuthSessionResult>(
      ApiEndpoints.verifyOtp,
      data: {'phoneNumber': phoneNumber, 'code': otpCode, 'deviceId': deviceId},
      fromJson: (json) =>
          AuthSessionResult.fromJson(json as Map<String, dynamic>),
    );

    if (result.isSuccess) {
      _apiClient.setAuthToken(result.value.accessToken);
      _apiClient.setTenantId(result.value.tenant.tenantId);
      if (result.value.refreshToken.isNotEmpty) {
        await SecureTokenStorage.saveRefreshToken(result.value.refreshToken);
      }
      return result;
    }

    // Phase 6 (security): the offline OTP fallback (comparing the OTP to a locally stored password and
    // minting a fake local token/tenant) was removed. OTP verification is server-only.
    return result;
  }

  Future<Result<AuthSessionResult>> register({
    required String phoneNumber,
    required String password,
    required String confirmPassword,
    String? fullName,
  }) async {
    final cleanPhone = JalaliUtils.toEnglishDigits(phoneNumber.trim());
    final cleanPassword = JalaliUtils.toEnglishDigits(password.trim());
    final cleanConfirmPassword =
        JalaliUtils.toEnglishDigits(confirmPassword.trim());

    if (cleanPassword.length < 6) {
      return Result.failure(const AppError(
        code: 'auth.password_too_short',
        message: 'رمز عبور باید حداقل ۶ کاراکتر باشد',
      ));
    }

    if (cleanPassword != cleanConfirmPassword) {
      return Result.failure(const AppError(
        code: 'auth.password_mismatch',
        message: 'رمز عبور و تکرار آن مطابقت ندارند',
      ));
    }

    final deviceId = await DeviceIdentity.instance.getOrCreateDeviceId();
    final result = await _apiClient.post<AuthSessionResult>(
      ApiEndpoints.register,
      data: {
        'phoneNumber': cleanPhone,
        'password': cleanPassword,
        'confirmPassword': cleanConfirmPassword,
        if (fullName != null) 'fullName': fullName.trim(),
        'deviceId': deviceId,
      },
      fromJson: (json) =>
          AuthSessionResult.fromJson(json as Map<String, dynamic>),
    );

    if (result.isSuccess) {
      _apiClient.setAuthToken(result.value.accessToken);
      _apiClient.setTenantId(result.value.tenant.tenantId);
      if (result.value.refreshToken.isNotEmpty) {
        await SecureTokenStorage.saveRefreshToken(result.value.refreshToken);
      }
      return result;
    }

    return result;
  }

  Future<void> logout() async {
    _apiClient.clearSession();
    await SecureTokenStorage.clear();
  }
}

import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/local_database.dart';
import '../../../core/device/device_identity.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import '../../../data/models/api_response.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final database = ref.watch(localDatabaseProvider);
  return AuthRepository(apiClient, database);
});

class AuthSessionResult {
  final String accessToken;
  final String refreshToken;
  final SessionUserModel user;
  final TenantContextModel tenant;
  final bool isInitialPassword;

  AuthSessionResult({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
    required this.tenant,
    this.isInitialPassword = false,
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
  final LocalAppDatabase _database;

  AuthRepository(this._apiClient, this._database);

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

    // اصلاح امنیتی: فقط در صورت قطعی واقعی شبکه به دیتابیس محلی offline سوییچ کن.
    // در صورت قطعی شبکه، هر کاربری که در دیتابیس محلی موجود باشد می‌تواند
    // با رمز ذخیره‌شده (رمز اولیه یا رمز تغییر داده‌شده) وارد شود.
    if (!result.error.isConnectivityFailure) {
      return result;
    }

    // 2. Offline / Local fallback with Drift Database
    await _database.seedInitialUsersIfNeeded();
    final localUser = await _database.getUserByUsername(cleanUsername);

    if (localUser != null) {
      final isInitialAdmin =
          localUser.username == 'admin' && localUser.isInitialPassword;
      // تطابق رمز عبور: رمز ذخیره‌شده مستقیم، یا رمز اولیه admin، یا رمز اولیه پیش‌فرض ۱۲۳۴۵۶ برای کاربران جدید
      final isPasswordMatch = localUser.password == cleanPassword ||
          (isInitialAdmin &&
              (cleanPassword == 'admin' || cleanPassword == 'Admin@123456')) ||
          (localUser.isInitialPassword && cleanPassword == '123456');
      if (isPasswordMatch) {
        final caps = (jsonDecode(localUser.capabilitiesJson) as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [];

        final session = AuthSessionResult(
          accessToken: 'local-jwt-token-${localUser.userId}',
          refreshToken: 'local-refresh-token-${localUser.userId}',
          user: SessionUserModel(
            userId: localUser.userId,
            personId: localUser
                .userId, // In offline mode, userId and personId are the same
            fullName: localUser.fullName,
            phoneNumber: localUser.phoneNumber,
            role: localUser.role,
            capabilities: caps,
            isInitialPassword: localUser.isInitialPassword,
          ),
          tenant: TenantContextModel(
            tenantId: 'tenant-academy-01',
            brandName: '',
          ),
          isInitialPassword: localUser.isInitialPassword,
        );

        _apiClient.setAuthToken(session.accessToken);
        _apiClient.setTenantId(session.tenant.tenantId);

        return Result.success(session);
      } else {
        return Result.failure(const AppError(
          code: 'auth.invalid_credentials',
          message: 'نام کاربری یا رمز عبور اشتباه است',
        ));
      }
    }

    return Result.failure(const AppError(
      code: 'auth.user_not_found',
      message: 'کاربری با این مشخصات یافت نشد',
    ));
  }

  Future<Result<bool>> changePassword({
    required String userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    final cleanOld = oldPassword.trim();
    final cleanNew = newPassword.trim();

    // Check local database
    final localUser = await _database.getUserById(userId);
    if (localUser != null && localUser.password != cleanOld) {
      return Result.failure(const AppError(
        code: 'auth.invalid_old_password',
        message: 'رمز عبور فعلی نادرست است',
      ));
    }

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

    if (result.isSuccess) {
      // Update local database only on successful API call
      if (localUser != null) {
        await _database.updateUserPassword(userId, cleanNew, isInitial: false);
      }
      return Result.success(true);
    }

    // Return the API error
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

    // اصلاح امنیتی بحرانی: کد ثابت جهانی (12345/1234) حذف شد — این یک کلید ورود
    // برای هر شماره تلفنی بود که در دیتابیس محلی seed شده باشد، حتی وقتی بک‌اند آنلاین
    // بود و کد را رد می‌کرد. Fallback فقط برای قطعی واقعی شبکه مجاز است.
    if (!result.error.isConnectivityFailure) {
      return result;
    }

    await _database.seedInitialUsersIfNeeded();
    final localUser = await _database.getUserByUsername(phoneNumber);
    if (localUser != null && localUser.password == otpCode) {
      final caps = (jsonDecode(localUser.capabilitiesJson) as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [];

      final session = AuthSessionResult(
        accessToken: 'local-jwt-otp-${localUser.userId}',
        refreshToken: 'local-refresh-otp-${localUser.userId}',
        user: SessionUserModel(
          userId: localUser.userId,
          fullName: localUser.fullName,
          phoneNumber: localUser.phoneNumber,
          role: localUser.role,
          capabilities: caps,
          isInitialPassword: localUser.isInitialPassword,
        ),
        tenant: TenantContextModel(
          tenantId: 'tenant-academy-01',
          brandName: '',
        ),
        isInitialPassword: localUser.isInitialPassword,
      );

      _apiClient.setAuthToken(session.accessToken);
      _apiClient.setTenantId(session.tenant.tenantId);
      return Result.success(session);
    }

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

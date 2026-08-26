import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  AuthSessionResult({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
    required this.tenant,
  });

  factory AuthSessionResult.fromJson(Map<String, dynamic> json) {
    return AuthSessionResult(
      accessToken: json['accessToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      user: SessionUserModel.fromJson(json['user'] as Map<String, dynamic>? ?? {}),
      tenant: TenantContextModel.fromJson(json['tenant'] as Map<String, dynamic>? ?? {}),
    );
  }
}

class AuthRepository {
  final ApiClient _apiClient;

  AuthRepository(this._apiClient);

  Future<Result<bool>> sendOtp(String phoneNumber) async {
    return _apiClient.post<bool>(
      ApiEndpoints.sendOtp,
      data: {'phoneNumber': phoneNumber},
      fromJson: (json) => true,
    );
  }

  Future<Result<AuthSessionResult>> verifyOtp(String phoneNumber, String otpCode) async {
    final result = await _apiClient.post<AuthSessionResult>(
      ApiEndpoints.verifyOtp,
      data: {'phoneNumber': phoneNumber, 'code': otpCode},
      fromJson: (json) => AuthSessionResult.fromJson(json as Map<String, dynamic>),
    );

    if (result.isSuccess) {
      _apiClient.setAuthToken(result.value.accessToken);
      _apiClient.setTenantId(result.value.tenant.tenantId);
    }

    return result;
  }
}

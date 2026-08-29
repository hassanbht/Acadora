import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/result.dart';

final pushTokenRepositoryProvider = Provider<PushTokenRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return PushTokenRepository(apiClient);
});

class PushTokenRepository {
  final ApiClient _apiClient;

  PushTokenRepository(this._apiClient);

  /// Registers or updates the FCM Push token on the backend API.
  Future<Result<bool>> registerDeviceToken({
    required String fcmToken,
    String? deviceType,
    String? deviceId,
  }) async {
    final effectiveDeviceType = deviceType ??
        (kIsWeb
            ? 'web'
            : Platform.isAndroid
                ? 'android'
                : Platform.isIOS
                    ? 'ios'
                    : 'desktop');

    final payload = {
      'fcmToken': fcmToken,
      'deviceType': effectiveDeviceType,
      if (deviceId != null) 'deviceId': deviceId,
    };

    final response = await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.registerDeviceToken,
      data: payload,
      fromJson: (json) => json is Map<String, dynamic> ? json : {},
    );

    if (response.isSuccess) {
      return Result.success(true);
    } else {
      return Result.failure(response.error);
    }
  }
}

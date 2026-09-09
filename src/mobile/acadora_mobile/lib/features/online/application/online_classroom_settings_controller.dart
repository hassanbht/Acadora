import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/online_classroom_config.dart';
import '../../../core/network/api_client.dart';

const String _storageKeyOnlineSettings = 'acadora_online_classroom_config';

class OnlineClassroomSettingsNotifier
    extends StateNotifier<OnlineClassroomConfig> {
  final ApiClient? _apiClient;
  final FlutterSecureStorage _storage;

  OnlineClassroomSettingsNotifier([
    this._apiClient,
    FlutterSecureStorage? storage,
  ])  : _storage = storage ?? const FlutterSecureStorage(),
        super(const OnlineClassroomConfig()) {
    loadSettings();
  }

  /// بارگذاری تنظیمات ذخیره‌شده از حافظه امن یا سرور
  Future<void> loadSettings() async {
    try {
      final savedJson = await _storage.read(key: _storageKeyOnlineSettings);
      if (savedJson != null && savedJson.isNotEmpty) {
        final decoded = jsonDecode(savedJson) as Map<String, dynamic>;
        state = OnlineClassroomConfig.fromJson(decoded);
        return;
      }
    } catch (_) {}

    // اگر تنظیمات محلی نبود، تلاش برای واکشی از سرور (در صورت وجود اندپوینت)
    if (_apiClient != null) {
      try {
        final res = await _apiClient.get<OnlineClassroomConfig>(
          '/api/v1/tenant/settings/online-classroom',
          fromJson: (json) =>
              OnlineClassroomConfig.fromJson(json as Map<String, dynamic>),
        );
        if (res.isSuccess) {
          state = res.value;
          await _persistLocally(res.value);
        }
      } catch (_) {}
    }
  }

  /// ذخیره و به‌روزرسانی تنظیمات جدید
  Future<void> updateSettings(OnlineClassroomConfig newConfig) async {
    state = newConfig;
    await _persistLocally(newConfig);

    if (_apiClient != null) {
      try {
        await _apiClient.put<Map<String, dynamic>>(
          '/api/v1/tenant/settings/online-classroom',
          data: newConfig.toJson(),
          fromJson: (json) => json is Map<String, dynamic> ? json : {},
        );
      } catch (_) {}
    }
  }

  /// اعمال پریست سرور عمومی رایگان Jitsi Meet
  Future<void> applyPublicJitsiPreset() async {
    final updated = state.copyWith(
      serverUrl: 'https://meet.jit.si',
      jwtToken: '',
      appId: '',
      roomPrefix: 'acadora_',
    );
    await updateSettings(updated);
  }

  /// اعمال پریست سرور اختصاصی آکادمی
  Future<void> applyPrivateServerPreset({
    required String serverUrl,
    String? jwtToken,
  }) async {
    final updated = state.copyWith(
      serverUrl: serverUrl.trim(),
      jwtToken: jwtToken?.trim() ?? '',
      appId: '',
      roomPrefix: 'acadora_room_',
    );
    await updateSettings(updated);
  }

  /// اعمال پریست سرویس ابری 8x8 JaaS
  Future<void> apply8x8JaaSPreset({
    required String appId,
    required String jwtToken,
  }) async {
    final updated = state.copyWith(
      serverUrl: 'https://8x8.vc',
      appId: appId.trim(),
      jwtToken: jwtToken.trim(),
      roomPrefix: 'class_',
    );
    await updateSettings(updated);
  }

  /// بازگردانی به تنظیمات پیش‌فرض کارخانه
  Future<void> resetToDefaults() async {
    const defaultConfig = OnlineClassroomConfig();
    state = defaultConfig;
    await _persistLocally(defaultConfig);
  }

  Future<void> _persistLocally(OnlineClassroomConfig config) async {
    try {
      final jsonStr = jsonEncode(config.toJson());
      await _storage.write(key: _storageKeyOnlineSettings, value: jsonStr);
    } catch (_) {}
  }
}

final onlineClassroomSettingsProvider = StateNotifierProvider<
    OnlineClassroomSettingsNotifier, OnlineClassroomConfig>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return OnlineClassroomSettingsNotifier(apiClient);
});

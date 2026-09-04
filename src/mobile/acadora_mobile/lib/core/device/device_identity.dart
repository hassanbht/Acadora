import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// شناسه پایدار و یکتای هر نصب اپ.
///
/// یک‌بار تولید و در secure storage نگه داشته می‌شود (نه هر بار اجرا از نو) —
/// برای device binding واقعی لازم است: لاگین/OTP، Refresh Token، و ثبت
/// Push Token همگی باید یک شناسه ثابت بفرستند، نه یک عدد تصادفی جدید هر بار.
class DeviceIdentity {
  DeviceIdentity._();
  static final DeviceIdentity instance = DeviceIdentity._();

  static const _storageKey = 'acadora_device_id';
  static const _storage = FlutterSecureStorage();

  String? _cachedDeviceId;

  Future<String> getOrCreateDeviceId() async {
    if (_cachedDeviceId != null) return _cachedDeviceId!;

    // secure storage can fail (no platform channel in unit tests, keystore not
    // ready yet on first boot, etc.) — fall back to a session-only id rather
    // than crashing the caller; it just won't survive an app restart.
    try {
      final existing = await _storage.read(key: _storageKey);
      if (existing != null && existing.isNotEmpty) {
        _cachedDeviceId = existing;
        return existing;
      }

      final generated = _generateDeviceId();
      await _storage.write(key: _storageKey, value: generated);
      _cachedDeviceId = generated;
      return generated;
    } catch (_) {
      final fallback = _generateDeviceId();
      _cachedDeviceId = fallback;
      return fallback;
    }
  }

  String _generateDeviceId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'device-flutter-$hex';
  }
}

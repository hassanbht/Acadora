import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../error_mapper.dart';
import '../result.dart';
import '../logging/app_logger.dart';
import 'api_endpoints.dart';
import '../flavor_config.dart';

// ─── Secure Token Storage ─────────────────────────────────────────────────────
// اصلاح M3: توکن در flutter_secure_storage ذخیره می‌شود (نه in-memory)
// با restart اپ توکن پاک نمی‌شود.
const _kTokenKey = 'acadora_auth_token';
const _kRefreshTokenKey = 'acadora_refresh_token';
const _kTenantKey = 'acadora_tenant_id';

class SecureTokenStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static Future<String?> getToken() async {
    try {
      return await _storage.read(key: _kTokenKey);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getRefreshToken() async {
    try {
      return await _storage.read(key: _kRefreshTokenKey);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getTenantId() async {
    try {
      return await _storage.read(key: _kTenantKey);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveToken(String token) async {
    try {
      await _storage.write(key: _kTokenKey, value: token);
    } catch (_) {}
  }

  static Future<void> saveRefreshToken(String refreshToken) async {
    try {
      await _storage.write(key: _kRefreshTokenKey, value: refreshToken);
    } catch (_) {}
  }

  static Future<void> saveTenantId(String tenantId) async {
    try {
      await _storage.write(key: _kTenantKey, value: tenantId);
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      await _storage.delete(key: _kTokenKey);
      await _storage.delete(key: _kRefreshTokenKey);
      await _storage.delete(key: _kTenantKey);
    } catch (_) {}
  }
}

// ─── Provider ────────────────────────────────────────────────────────────────
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

// ─── API Client ──────────────────────────────────────────────────────────────
class ApiClient {
  late final Dio _dio;

  String? _cachedToken;
  String? _cachedTenantId;
  Completer<bool>? _refreshCompleter;

  bool get isAuthenticated =>
      _cachedToken != null &&
      _cachedToken!.isNotEmpty &&
      _looksLikeJwt(_cachedToken!);

  /// Phase 1 (§52 تعویض کاربر): چند نمونه ApiClient در اپ وجود دارد (Provider اصلی و نمونه‌های مستقل برخی
  /// Repositoryها). با هر ورود/خروج شماره نشست افزایش می‌یابد و هر نمونه‌ای که توکن نشست قبلی را cache کرده،
  /// پیش از درخواست بعدی آن را دور می‌ریزد — توکن/آموزشگاه کاربر قبلی هرگز برای کاربر بعدی ارسال نمی‌شود.
  static int _sessionEpoch = 0;
  int _epoch = 0;

  /// وقتی نشست منقضی شد و Refresh هم ناموفق بود (مثلاً حساب غیرفعال شد) صدا زده می‌شود تا UI از حالت
  /// «واردشده» خارج شود. توسط AuthController تنظیم می‌شود.
  static void Function()? onSessionExpired;

  static bool _looksLikeJwt(String token) {
    if (token.startsWith('local-')) return false;
    final parts = token.split('.');
    return parts.length == 3;
  }

  ApiClient({String? baseUrl}) {
    final effectiveBaseUrl = baseUrl ?? FlavorConfig.current.baseUrl;
    _dio = Dio(
      BaseOptions(
        baseUrl: effectiveBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Normalize duplicate slashes in path (e.g. //classes -> /classes)
          options.path = options.path.replaceAll(RegExp(r'(?<!:)/{2,}'), '/');

          final isAuthEndpoint = options.path.contains('/auth/login') ||
              options.path.contains('/auth/send-otp') ||
              options.path.contains('/auth/verify-otp') ||
              options.path.contains('/auth/refresh');

          if (!isAuthEndpoint) {
            if (_epoch != _sessionEpoch) {
              _cachedToken = null;
              _cachedTenantId = null;
              _epoch = _sessionEpoch;
            }
            _cachedToken ??= await SecureTokenStorage.getToken();
            _cachedTenantId ??= await SecureTokenStorage.getTenantId();

            if (_cachedToken != null &&
                _cachedToken!.isNotEmpty &&
                _looksLikeJwt(_cachedToken!)) {
              options.headers['Authorization'] = 'Bearer $_cachedToken';
            } else {
              options.headers.remove('Authorization');
            }

            if (_cachedTenantId != null && _cachedTenantId!.isNotEmpty) {
              options.headers['X-Tenant-ID'] = _cachedTenantId;
            }
          } else {
            options.headers.remove('Authorization');
            options.headers.remove('X-Tenant-ID');
            options.headers.remove('X-Tenant-Id');
          }

          AppLogger.debug('HTTP', '--> ${options.method} ${options.uri}');
          return handler.next(options);
        },
        onResponse: (response, handler) {
          AppLogger.debug('HTTP',
              '<-- ${response.statusCode} ${response.requestOptions.method} ${response.requestOptions.uri}');
          return handler.next(response);
        },
        onError: (DioException error, handler) async {
          final statusCode = error.response?.statusCode;
          final uri = error.requestOptions.uri;
          final method = error.requestOptions.method;
          final payloadStr = _formatPayloadForLog(error.requestOptions.data);
          AppLogger.error(
              'HTTP',
              '<-- ERROR $statusCode $method $uri\n   ↳ Sent Payload: $payloadStr\n   ↳ Error: ${error.message}',
              error);

          final authHeader =
              error.requestOptions.headers['Authorization'] as String?;
          final hadAuthHeader = authHeader != null &&
              authHeader.isNotEmpty &&
              authHeader.startsWith('Bearer ');

          // خودکارسازی بازیابی نشست کاربری (401 Refresh Token Recovery)
          // فقط در صورتی که درخواست با توکن ارسال شده بوده، 401 به منزله انقضای نشست است
          if (statusCode == 401 &&
              hadAuthHeader &&
              !error.requestOptions.path.contains('/auth/')) {
            final refreshToken = await SecureTokenStorage.getRefreshToken();
            if (refreshToken != null &&
                refreshToken.isNotEmpty &&
                refreshToken.contains('.')) {
              final refreshed = await _tryRefreshToken(refreshToken);
              if (refreshed) {
                final options = error.requestOptions;
                if (_cachedToken != null && _looksLikeJwt(_cachedToken!)) {
                  options.headers['Authorization'] = 'Bearer $_cachedToken';
                }
                try {
                  final response = await _dio.fetch(options);
                  return handler.resolve(response);
                } on DioException catch (e) {
                  return handler.next(e);
                }
              }
            }

            // در صورت عدم موفقیت رفرش یا نبود رفرش‌توکن، توکن منقضی شده را پاکسازی کن
            clearSession();
            onSessionExpired?.call();
          }

          if (_shouldRetry(error)) {
            final retryCount =
                error.requestOptions.extra['retryCount'] as int? ?? 0;
            if (retryCount < 3) {
              final delayMs = 300 *
                  (1 << retryCount); // 300ms, 600ms, 1200ms exponential backoff
              AppLogger.warning('HTTP',
                  'Retrying request ($retryCount/3) in ${delayMs}ms: $uri');
              await Future.delayed(Duration(milliseconds: delayMs));

              final options = error.requestOptions;
              options.extra['retryCount'] = retryCount + 1;

              try {
                final response = await _dio.fetch(options);
                return handler.resolve(response);
              } on DioException catch (e) {
                return handler.next(e);
              }
            }
          }
          return handler.next(error);
        },
      ),
    );
  }

  Future<bool> _tryRefreshToken(String refreshToken) async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }
    final completer = Completer<bool>();
    _refreshCompleter = completer;
    try {
      AppLogger.info('HTTP',
          'Token expired (401). Attempting automatic refresh with server...');
      final refreshDio = Dio(BaseOptions(
        baseUrl: _dio.options.baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ));
      final res = await refreshDio.post(
        ApiEndpoints.refreshToken,
        data: {'refreshToken': refreshToken},
      );
      if (res.statusCode == 200 && res.data is Map<String, dynamic>) {
        final newAccessToken = res.data['accessToken'] as String?;
        final newRefreshToken = res.data['refreshToken'] as String?;
        if (newAccessToken != null && newAccessToken.isNotEmpty) {
          AppLogger.info('HTTP', 'Token refreshed successfully!');
          setAuthToken(newAccessToken);
          if (newRefreshToken != null && newRefreshToken.isNotEmpty) {
            await SecureTokenStorage.saveRefreshToken(newRefreshToken);
          }
          completer.complete(true);
          return true;
        }
      }
    } catch (e) {
      AppLogger.warning('HTTP', 'Token refresh failed: $e');
    } finally {
      if (!completer.isCompleted) completer.complete(false);
      _refreshCompleter = null;
    }
    return false;
  }

  bool _shouldRetry(DioException error) {
    return error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        (error.response?.statusCode != null &&
            error.response!.statusCode! >= 500 &&
            error.response!.statusCode! != 501);
  }

  void setAuthToken(String token) {
    _sessionEpoch++;
    _epoch = _sessionEpoch;
    _cachedToken = token;
    _dio.options.headers['Authorization'] = 'Bearer $token';
    SecureTokenStorage.saveToken(token);
  }

  void setTenantId(String tenantId) {
    _cachedTenantId = tenantId;
    _dio.options.headers['X-Tenant-ID'] = tenantId;
    SecureTokenStorage.saveTenantId(tenantId);
  }

  void clearSession() {
    _sessionEpoch++;
    _epoch = _sessionEpoch;
    _cachedToken = null;
    _cachedTenantId = null;
    _dio.options.headers.remove('Authorization');
    _dio.options.headers.remove('X-Tenant-ID');
    SecureTokenStorage.clear();
  }

  Future<bool> hasStoredSession() async {
    final token = await SecureTokenStorage.getToken();
    return token != null && token.isNotEmpty;
  }

  bool get _isTesting {
    if (!kIsWeb) {
      try {
        return Platform.environment.containsKey('FLUTTER_TEST');
      } catch (_) {}
    }
    return false;
  }

  Dio get dio => _dio;

  Future<Result<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    required T Function(dynamic json) fromJson,
  }) async {
    if (_isTesting) {
      return Result.failure(const AppError(
          code: 'test_offline', message: 'Test offline environment'));
    }
    try {
      final response = await _dio.get(path, queryParameters: queryParameters);
      return Result.success(fromJson(response.data));
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return Result.failure(
          AppError(code: 'unknown_error', message: e.toString()));
    }
  }

  Future<Result<T>> post<T>(
    String path, {
    dynamic data,
    required T Function(dynamic json) fromJson,
  }) async {
    if (_isTesting) {
      return Result.failure(const AppError(
          code: 'test_offline', message: 'Test offline environment'));
    }
    try {
      final response = await _dio.post(path, data: data);
      return Result.success(fromJson(response.data));
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return Result.failure(
          AppError(code: 'unknown_error', message: e.toString()));
    }
  }

  /// Phase 3: POST with extra request headers (e.g. `Idempotency-Key` for the registration command). A separate method
  /// so existing [post] overrides in tests stay source-compatible.
  Future<Result<T>> postWithHeaders<T>(
    String path, {
    dynamic data,
    required Map<String, String> headers,
    required T Function(dynamic json) fromJson,
  }) async {
    if (_isTesting) {
      return Result.failure(const AppError(
          code: 'test_offline', message: 'Test offline environment'));
    }
    try {
      final response = await _dio.post(path, data: data, options: Options(headers: headers));
      return Result.success(fromJson(response.data));
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return Result.failure(
          AppError(code: 'unknown_error', message: e.toString()));
    }
  }

  Future<Result<T>> put<T>(
    String path, {
    dynamic data,
    required T Function(dynamic json) fromJson,
  }) async {
    if (_isTesting) {
      return Result.failure(const AppError(
          code: 'test_offline', message: 'Test offline environment'));
    }
    try {
      final response = await _dio.put(path, data: data);
      return Result.success(fromJson(response.data));
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return Result.failure(
          AppError(code: 'unknown_error', message: e.toString()));
    }
  }

  Future<Result<T>> delete<T>(
    String path, {
    required T Function(dynamic json) fromJson,
  }) async {
    if (_isTesting) {
      return Result.failure(const AppError(
          code: 'test_offline', message: 'Test offline environment'));
    }
    try {
      final response = await _dio.delete(path);
      return Result.success(fromJson(response.data));
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return Result.failure(
          AppError(code: 'unknown_error', message: e.toString()));
    }
  }

  static dynamic _sanitizeValue(dynamic value, [String? keyName]) {
    final lowerKey = keyName?.toLowerCase() ?? '';
    const sensitiveKeys = {
      'password',
      'initialpassword',
      'newpassword',
      'currentpassword',
      'token',
      'accesstoken',
      'refreshtoken',
      'otp',
      'code',
      'nationalcode',
      'national_code',
      'cardnumber',
      'card_number',
      'cvv',
      'cvv2',
      'pin',
      'secret',
    };

    if (sensitiveKeys.contains(lowerKey)) {
      return '••••••';
    }

    if (value is Map) {
      return value.map(
          (k, v) => MapEntry(k.toString(), _sanitizeValue(v, k.toString())));
    }
    if (value is List) {
      return value.map((item) => _sanitizeValue(item, keyName)).toList();
    }
    if (value is FormData) {
      final map = <String, dynamic>{};
      for (final field in value.fields) {
        map[field.key] = _sanitizeValue(field.value, field.key);
      }
      for (final file in value.files) {
        map[file.key] =
            '[File: ${file.value.filename} (${file.value.length} bytes)]';
      }
      return map;
    }
    return value;
  }

  static String _formatPayloadForLog(dynamic data) {
    if (data == null) return 'null';
    try {
      final sanitized = _sanitizeValue(data);
      if (sanitized is String) return sanitized;
      return jsonEncode(sanitized);
    } catch (_) {
      return data.toString();
    }
  }

  Result<T> _handleDioError<T>(DioException error) {
    final method = error.requestOptions.method;
    final uri = error.requestOptions.uri;
    final payloadStr = _formatPayloadForLog(error.requestOptions.data);

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError) {
      final appErr = AppError(
        code: 'network.timeout',
        message: ErrorMapper.mapToMessage('network.timeout'),
      );
      AppLogger.error(
          'API_CLIENT',
          'Network timeout: $method $uri\n   ↳ Sent Payload: $payloadStr',
          appErr.message);
      return Result.failure(appErr);
    }

    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      // 1. Standard custom error format: {"error": "code"} or {"code": "...", "message": "..."}
      if (data.containsKey('error')) {
        final errorCode = data['error'].toString();
        final customMsg = data['message']?.toString();
        final appErr = AppError(
          code: errorCode,
          message: ErrorMapper.mapToMessage(errorCode, customMsg),
          details: data['details'], // Phase 3: e.g. eligibility issues / capacity of a registration error
        );
        AppLogger.error(
            'API_CLIENT',
            'API Error response [$errorCode]: ${appErr.message}\n   ↳ Request: $method $uri\n   ↳ Sent Payload: $payloadStr',
            data);
        return Result.failure(appErr);
      }

      // 2. ASP.NET RFC7807 ProblemDetails: {"title": "...", "detail": "...", "status": 500, "error": "..."}
      if (data.containsKey('detail') || data.containsKey('title')) {
        final detail = data['detail']?.toString() ??
            data['title']?.toString() ??
            'خطای سمت سرور';
        final status = data['status']?.toString() ??
            '${error.response?.statusCode ?? 500}';
        final errorCode = data['error']?.toString() ?? 'server.problem_details';
        final appErr = AppError(
          code: errorCode,
          message: detail,
        );
        AppLogger.error(
            'API_CLIENT',
            'ProblemDetails from server: ${appErr.message}\n   ↳ Request: $method $uri\n   ↳ Sent Payload: $payloadStr',
            data);
        return Result.failure(appErr);
      }

      // 3. Validation errors map (FluentValidation: {"field": ["msg1", "msg2"]} or {"errors": {"field": [...]}})
      if (data.containsKey('errors') && data['errors'] is Map) {
        final errorsMap = data['errors'] as Map;
        final errorMessages = <String>[];
        errorsMap.forEach((_, val) {
          if (val is List) {
            errorMessages.addAll(val.map((e) => e.toString()));
          } else if (val != null) {
            errorMessages.add(val.toString());
          }
        });
        if (errorMessages.isNotEmpty) {
          final msg = errorMessages.join(' | ');
          final appErr = AppError(code: 'validation.error', message: msg);
          AppLogger.error(
              'API_CLIENT',
              'Validation error from server: $msg\n   ↳ Request: $method $uri\n   ↳ Sent Payload: $payloadStr',
              data);
          return Result.failure(appErr);
        }
      }

      // 4. Raw dictionary of validation errors: {"field": ["msg1", "msg2"]}
      final validationMsgs = <String>[];
      data.forEach((key, val) {
        if (val is List && val.isNotEmpty) {
          validationMsgs.addAll(val.map((e) => e.toString()));
        }
      });
      if (validationMsgs.isNotEmpty) {
        final msg = validationMsgs.join(' | ');
        final appErr = AppError(code: 'validation.error', message: msg);
        AppLogger.error(
            'API_CLIENT',
            'Validation error from server: $msg\n   ↳ Request: $method $uri\n   ↳ Sent Payload: $payloadStr',
            data);
        return Result.failure(appErr);
      }
    }

    final statusCode = error.response?.statusCode;
    if (statusCode == 401) {
      final authErr = const AppError(
        code: 'auth.unauthorized',
        message:
            'نشست کاربری شما منقضی شده است. لطفاً مجدداً وارد حساب کاربری خود شوید.',
      );
      AppLogger.error(
          'API_CLIENT',
          'Unauthorized (401): $method $uri\n   ↳ Sent Payload: $payloadStr',
          authErr.message);
      return Result.failure(authErr);
    }
    if (statusCode == 403) {
      final forbidErr = const AppError(
        code: 'auth.forbidden',
        message: 'شما اجازه دسترسی به این اطلاعات یا انجام این عملیات را ندارید.',
      );
      AppLogger.error(
          'API_CLIENT',
          'Forbidden (403): $method $uri\n   ↳ Sent Payload: $payloadStr',
          forbidErr.message);
      return Result.failure(forbidErr);
    }
    if (statusCode == 400) {
      final badRequestErr = AppError(
        code: 'client_error',
        message: 'درخواست نامعتبر است. لطفاً اطلاعات وارد شده را بررسی کنید.',
      );
      AppLogger.error(
          'API_CLIENT',
          'Bad Request (400): $method $uri\n   ↳ Sent Payload: $payloadStr',
          badRequestErr.message);
      return Result.failure(badRequestErr);
    }

    if (statusCode == 404) {
      // Phase 1: سرور برای منبع خارج از دامنه (فرزند/فاکتور/کلاس دیگران) ۴۰۴ برمی‌گرداند. قبلاً ۴۰۴ به
      // server_error می‌رسید که «قطعی شبکه» حساب می‌شد و fallback محلی/آفلاین را فعال می‌کرد.
      const notFoundErr = AppError(
        code: 'http.not_found',
        message: 'اطلاعات مورد نظر یافت نشد یا به آن دسترسی ندارید.',
      );
      AppLogger.error(
          'API_CLIENT',
          'Not Found (404): $method $uri',
          notFoundErr.message);
      return Result.failure(notFoundErr);
    }

    // Phase 3: business rejections without a structured body are NOT connectivity failures (no offline fallback).
    if (statusCode == 409 || statusCode == 410 || statusCode == 422) {
      final businessErr = AppError(
        code: statusCode == 409 ? 'http.conflict' : statusCode == 410 ? 'http.gone' : 'http.unprocessable',
        message: ErrorMapper.mapToMessage(statusCode == 409 ? 'http.conflict' : statusCode == 410 ? 'http.gone' : 'http.unprocessable'),
      );
      AppLogger.error('API_CLIENT', 'Business rejection ($statusCode): $method $uri', businessErr.message);
      return Result.failure(businessErr);
    }

    final fallbackErr = AppError(
      code: 'server_error',
      message: 'خطا در ارتباط با سرور (${statusCode ?? 500})',
    );
    AppLogger.error(
        'API_CLIENT',
        'Unhandled API server error: ${error.message}\n   ↳ Request: $method $uri\n   ↳ Sent Payload: $payloadStr',
        fallbackErr.message);
    return Result.failure(fallbackErr);
  }
}

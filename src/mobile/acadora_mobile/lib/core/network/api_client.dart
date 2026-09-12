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

  static Future<void> saveTenantId(String tenantId) async {
    try {
      await _storage.write(key: _kTenantKey, value: tenantId);
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      await _storage.delete(key: _kTokenKey);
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
          final isAuthEndpoint = options.path.contains('/auth/login') ||
              options.path.contains('/auth/send-otp') ||
              options.path.contains('/auth/verify-otp');

          if (!isAuthEndpoint) {
            _cachedToken ??= await SecureTokenStorage.getToken();
            _cachedTenantId ??= await SecureTokenStorage.getTenantId();

            if (_cachedToken != null && _cachedToken!.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $_cachedToken';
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
          AppLogger.debug('HTTP', '<-- ${response.statusCode} ${response.requestOptions.method} ${response.requestOptions.uri}');
          return handler.next(response);
        },
        onError: (DioException error, handler) async {
          final statusCode = error.response?.statusCode;
          final uri = error.requestOptions.uri;
          final method = error.requestOptions.method;
          AppLogger.error('HTTP', '<-- ERROR $statusCode $method $uri: ${error.message}', error);

          if (_shouldRetry(error)) {
            final retryCount = error.requestOptions.extra['retryCount'] as int? ?? 0;
            if (retryCount < 3) {
              final delayMs = 300 * (1 << retryCount); // 300ms, 600ms, 1200ms exponential backoff
              AppLogger.warning('HTTP', 'Retrying request ($retryCount/3) in ${delayMs}ms: $uri');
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

  bool _shouldRetry(DioException error) {
    return error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        (error.response?.statusCode != null &&
            error.response!.statusCode! >= 500 &&
            error.response!.statusCode! != 501);
  }

  void setAuthToken(String token) {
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
      return Result.failure(const AppError(code: 'test_offline', message: 'Test offline environment'));
    }
    try {
      final response = await _dio.get(path, queryParameters: queryParameters);
      return Result.success(fromJson(response.data));
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return Result.failure(AppError(code: 'unknown_error', message: e.toString()));
    }
  }

  Future<Result<T>> post<T>(
    String path, {
    dynamic data,
    required T Function(dynamic json) fromJson,
  }) async {
    if (_isTesting) {
      return Result.failure(const AppError(code: 'test_offline', message: 'Test offline environment'));
    }
    try {
      final response = await _dio.post(path, data: data);
      return Result.success(fromJson(response.data));
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return Result.failure(AppError(code: 'unknown_error', message: e.toString()));
    }
  }

  Future<Result<T>> put<T>(
    String path, {
    dynamic data,
    required T Function(dynamic json) fromJson,
  }) async {
    if (_isTesting) {
      return Result.failure(const AppError(code: 'test_offline', message: 'Test offline environment'));
    }
    try {
      final response = await _dio.put(path, data: data);
      return Result.success(fromJson(response.data));
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return Result.failure(AppError(code: 'unknown_error', message: e.toString()));
    }
  }

  Future<Result<T>> delete<T>(
    String path, {
    required T Function(dynamic json) fromJson,
  }) async {
    if (_isTesting) {
      return Result.failure(const AppError(code: 'test_offline', message: 'Test offline environment'));
    }
    try {
      final response = await _dio.delete(path);
      return Result.success(fromJson(response.data));
    } on DioException catch (e) {
      return _handleDioError<T>(e);
    } catch (e) {
      return Result.failure(AppError(code: 'unknown_error', message: e.toString()));
    }
  }

  Result<T> _handleDioError<T>(DioException error) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError) {
      final appErr = AppError(
        code: 'network.timeout',
        message: ErrorMapper.mapToMessage('network.timeout'),
      );
      AppLogger.error('API_CLIENT', 'Network timeout: ${error.requestOptions.uri}', appErr.message);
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
        );
        AppLogger.error('API_CLIENT', 'API Error response [$errorCode]: ${appErr.message}', data);
        return Result.failure(appErr);
      }

      // 2. ASP.NET RFC7807 ProblemDetails: {"title": "...", "detail": "...", "status": 500}
      if (data.containsKey('detail') || data.containsKey('title')) {
        final detail = data['detail']?.toString() ?? data['title']?.toString() ?? 'خطای سمت سرور';
        final status = data['status']?.toString() ?? '${error.response?.statusCode ?? 500}';
        final appErr = AppError(
          code: 'server.problem_details',
          message: '$detail ($status)',
        );
        AppLogger.error('API_CLIENT', 'ProblemDetails from server: ${appErr.message}', data);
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
          AppLogger.error('API_CLIENT', 'Validation error from server: $msg', data);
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
        AppLogger.error('API_CLIENT', 'Validation error from server: $msg', data);
        return Result.failure(appErr);
      }
    }

    final fallbackErr = AppError(
      code: 'server_error',
      message: 'خطا در ارتباط با سرور (${error.response?.statusCode ?? 500})',
    );
    AppLogger.error('API_CLIENT', 'Unhandled API server error: ${error.message}', fallbackErr.message);
    return Result.failure(fallbackErr);
  }
}

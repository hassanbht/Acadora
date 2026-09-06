import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../error_mapper.dart';
import '../result.dart';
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
          _cachedToken ??= await SecureTokenStorage.getToken();
          _cachedTenantId ??= await SecureTokenStorage.getTenantId();

          if (_cachedToken != null) {
            options.headers['Authorization'] = 'Bearer $_cachedToken';
          }
          if (_cachedTenantId != null) {
            options.headers['X-Tenant-ID'] = _cachedTenantId;
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          if (_shouldRetry(error)) {
            final retryCount = error.requestOptions.extra['retryCount'] as int? ?? 0;
            if (retryCount < 3) {
              final delayMs = 300 * (1 << retryCount); // 300ms, 600ms, 1200ms exponential backoff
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
      return Result.failure(
        AppError(
          code: 'network.timeout',
          message: ErrorMapper.mapToMessage('network.timeout'),
        ),
      );
    }

    final data = error.response?.data;
    if (data is Map<String, dynamic> && data.containsKey('error')) {
      final errorCode = data['error'].toString();
      return Result.failure(
        AppError(
          code: errorCode,
          message: ErrorMapper.mapToMessage(errorCode),
        ),
      );
    }

    return Result.failure(
      AppError(
        code: 'server_error',
        message: 'خطا در ارتباط با سرور (${error.response?.statusCode ?? 500})',
      ),
    );
  }
}

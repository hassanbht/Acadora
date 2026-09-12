import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../error_mapper.dart';
import '../result.dart';
import 'api_client.dart';
import 'api_endpoints.dart';

/// مدل متادیتای فایل ذخیره‌شده
class StoredFileModel {
  final String fileId;
  final String category;
  final String storageKey;
  final String fileName;
  final String contentType;
  final int sizeBytes;
  final String sha256Hash;
  final String downloadUrl;
  final DateTime createdAtUtc;

  StoredFileModel({
    required this.fileId,
    required this.category,
    required this.storageKey,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
    required this.sha256Hash,
    required this.downloadUrl,
    required this.createdAtUtc,
  });

  factory StoredFileModel.fromJson(Map<String, dynamic> json) {
    return StoredFileModel(
      fileId: json['fileId'] as String? ?? '',
      category: json['category'] as String? ?? 'general',
      storageKey: json['storageKey'] as String? ?? '',
      fileName: json['fileName'] as String? ?? '',
      contentType: json['contentType'] as String? ?? 'application/octet-stream',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      sha256Hash: json['sha256Hash'] as String? ?? '',
      downloadUrl: json['downloadUrl'] as String? ?? '',
      createdAtUtc: json['createdAtUtc'] != null
          ? DateTime.tryParse(json['createdAtUtc'] as String) ??
              DateTime.now().toUtc()
          : DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'fileId': fileId,
        'category': category,
        'storageKey': storageKey,
        'fileName': fileName,
        'contentType': contentType,
        'sizeBytes': sizeBytes,
        'sha256Hash': sha256Hash,
        'downloadUrl': downloadUrl,
        'createdAtUtc': createdAtUtc.toIso8601String(),
      };
}

/// ریپازیتوری مدیریت آپلود و دانلود فایل‌ها از طریق سرور
class FileStorageRepository {
  final ApiClient _apiClient;

  FileStorageRepository(this._apiClient);

  /// آپلود بایت‌های فایل به سرور همراه با گزارش پیشرفت
  Future<Result<StoredFileModel>> uploadBytes({
    required List<int> bytes,
    required String fileName,
    String category = 'general',
    void Function(int sent, int total)? onProgress,
  }) async {
    try {
      final multipartFile = MultipartFile.fromBytes(
        bytes,
        filename: fileName,
      );

      final formData = FormData.fromMap({
        'file': multipartFile,
        'category': category,
      });

      final response = await _apiClient.dio.post(
        ApiEndpoints.storageUpload,
        data: formData,
        onSendProgress: onProgress,
        options: Options(
          headers: {
            'Content-Type': 'multipart/form-data',
          },
        ),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return Result.success(
            StoredFileModel.fromJson(response.data as Map<String, dynamic>));
      }

      return Result.failure(AppError(
        code: 'upload_failed',
        message: 'خطا در آپلود فایل: کد وضعیت ${response.statusCode}',
      ));
    } on DioException catch (e) {
      return Result.failure(_mapDioError(e));
    } catch (e) {
      return Result.failure(
          AppError(code: 'unknown_upload_error', message: e.toString()));
    }
  }

  /// دانلود بایت‌های فایل بر اساس شناسه یکتا
  Future<Result<List<int>>> downloadFileBytes({
    required String fileId,
    void Function(int received, int total)? onProgress,
  }) async {
    try {
      final response = await _apiClient.dio.get<List<int>>(
        ApiEndpoints.storageDownload(fileId),
        onReceiveProgress: onProgress,
        options: Options(responseType: ResponseType.bytes),
      );

      if (response.data != null) {
        return Result.success(response.data!);
      }

      return Result.failure(AppError(
        code: 'empty_file',
        message: 'فایل دریافتی فاقد محتوا می‌باشد',
      ));
    } on DioException catch (e) {
      return Result.failure(_mapDioError(e));
    } catch (e) {
      return Result.failure(
          AppError(code: 'download_error', message: e.toString()));
    }
  }

  /// دریافت متادیتای فایل
  Future<Result<StoredFileModel>> getFileMetadata(String fileId) async {
    return _apiClient.get(
      ApiEndpoints.storageMetadata(fileId),
      fromJson: (json) =>
          StoredFileModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// حذف فایل از حافظه ابری
  Future<Result<void>> deleteFile(String fileId) async {
    try {
      final response =
          await _apiClient.dio.delete('/api/v1/storage/files/$fileId');
      if (response.statusCode == 200 || response.statusCode == 204) {
        return Result.success(null);
      }
      return Result.failure(
          AppError(code: 'delete_failed', message: 'خطا در حذف فایل'));
    } on DioException catch (e) {
      return Result.failure(_mapDioError(e));
    } catch (e) {
      return Result.failure(
          AppError(code: 'delete_error', message: e.toString()));
    }
  }

  static AppError _mapDioError(DioException error) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError) {
      return AppError(
        code: 'network.timeout',
        message: ErrorMapper.mapToMessage('network.timeout'),
      );
    }

    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      final errorCode = data['error']?.toString() ?? 'server_error';
      final message =
          data['message']?.toString() ?? ErrorMapper.mapToMessage(errorCode);
      return AppError(code: errorCode, message: message);
    }

    return AppError(
      code: 'server_error',
      message: 'خطا در ارتباط با سرور (${error.response?.statusCode ?? 500})',
    );
  }
}

/// Provider سراسری برای تزریق ریپازیتوری ذخیره‌سازی فایل
final fileStorageRepositoryProvider = Provider<FileStorageRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return FileStorageRepository(apiClient);
});

import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/core/network/file_storage_repository.dart';
import 'package:acadora_mobile/core/network/api_endpoints.dart';

void main() {
  group('FileStorageRepository & Model Tests', () {
    test('StoredFileModel parses from valid API json and converts to json', () {
      final json = {
        'fileId': 'a1b2c3d4-e5f6-7890-abcd-ef1234567890',
        'category': 'artworks',
        'storageKey': 'artworks/sample_drawing.png',
        'fileName': 'sample_drawing.png',
        'contentType': 'image/png',
        'sizeBytes': 1048576,
        'sha256Hash': 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
        'downloadUrl': '/api/v1/storage/download/a1b2c3d4-e5f6-7890-abcd-ef1234567890',
        'createdAtUtc': '2026-09-05T20:00:00.000Z',
      };

      final model = StoredFileModel.fromJson(json);

      expect(model.fileId, 'a1b2c3d4-e5f6-7890-abcd-ef1234567890');
      expect(model.category, 'artworks');
      expect(model.fileName, 'sample_drawing.png');
      expect(model.contentType, 'image/png');
      expect(model.sizeBytes, 1048576);
      expect(model.sha256Hash, 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
      expect(model.downloadUrl, '/api/v1/storage/download/a1b2c3d4-e5f6-7890-abcd-ef1234567890');

      final serialized = model.toJson();
      expect(serialized['fileId'], model.fileId);
      expect(serialized['sizeBytes'], 1048576);
    });

    test('ApiEndpoints includes all storage URLs', () {
      expect(ApiEndpoints.storageUpload, '/api/v1/storage/upload');
      expect(ApiEndpoints.storageDownload('file-123'), '/api/v1/storage/download/file-123');
      expect(ApiEndpoints.storageMetadata('file-123'), '/api/v1/storage/files/file-123/metadata');
      expect(ApiEndpoints.storagePresignedUrl, '/api/v1/storage/presigned-url');
    });
  });
}

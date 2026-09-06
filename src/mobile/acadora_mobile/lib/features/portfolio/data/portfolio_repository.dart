import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final portfolioRepositoryProvider = Provider<PortfolioRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return PortfolioRepository(apiClient);
});

class ArtPieceModel {
  final String artId;
  final String title;
  final String medium; // دیجیتال پینتینگ، آبرنگ، طراحی کاراکتر
  final String? imageUrl;
  final String createdAtJalali;
  final int likesCount;
  final bool isPublic;

  ArtPieceModel({
    required this.artId,
    required this.title,
    required this.medium,
    this.imageUrl,
    required this.createdAtJalali,
    this.likesCount = 0,
    this.isPublic = true,
  });
}

class BilingualCertificateModel {
  final String certificateId;
  final String certificateNumber;
  final String titleFa;
  final String titleEn;
  final String studentNameFa;
  final String studentNameEn;
  final String courseFa;
  final String courseEn;
  final String gradeFa;
  final String gradeEn;
  final String issueDateJalali;
  final String issueDateGregorian;
  final String qrValidationUrl;

  BilingualCertificateModel({
    required this.certificateId,
    required this.certificateNumber,
    required this.titleFa,
    required this.titleEn,
    required this.studentNameFa,
    required this.studentNameEn,
    required this.courseFa,
    required this.courseEn,
    required this.gradeFa,
    required this.gradeEn,
    required this.issueDateJalali,
    required this.issueDateGregorian,
    required this.qrValidationUrl,
  });
}

class PortfolioRepository {
  final ApiClient _apiClient;
  final List<ArtPieceModel> _artworks = [];
  final List<BilingualCertificateModel> _certificates = [];

  PortfolioRepository(
    this._apiClient, [
    List<ArtPieceModel>? initialArtworks,
    List<BilingualCertificateModel>? initialCertificates,
  ]) {
    if (initialArtworks != null) _artworks.addAll(initialArtworks);
    if (initialCertificates != null) _certificates.addAll(initialCertificates);
  }

  Future<Result<List<ArtPieceModel>>> getStudentArtworks(String studentId) async {
    try {
      final res = await _apiClient.get<List<ArtPieceModel>>(
        ApiEndpoints.studentArtworks(studentId),
        fromJson: (json) {
          if (json is List) {
            return json.map((e) {
              final map = e as Map<String, dynamic>;
              return ArtPieceModel(
                artId: map['artId']?.toString() ?? map['id']?.toString() ?? '',
                title: map['title']?.toString() ?? '',
                medium: map['medium']?.toString() ?? 'تصویرسازی و نقاشی',
                imageUrl: map['imageUrl']?.toString(),
                createdAtJalali: map['createdAtJalali']?.toString() ?? '',
                likesCount: (map['likesCount'] is num) ? (map['likesCount'] as num).toInt() : 0,
                isPublic: map['isPublic'] == null ? true : map['isPublic'] == true,
              );
            }).toList();
          }
          return [];
        },
      );
      if (res.isSuccess) {
        return res;
      }
    } catch (_) {}

    return Result.success(List.unmodifiable(_artworks));
  }

  Future<Result<List<BilingualCertificateModel>>> getCertificates(String studentId) async {
    try {
      final res = await _apiClient.get<List<BilingualCertificateModel>>(
        ApiEndpoints.certificates,
        queryParameters: {'studentId': studentId},
        fromJson: (json) {
          if (json is List) {
            return json.map((e) {
              final map = e as Map<String, dynamic>;
              return BilingualCertificateModel(
                certificateId: map['certificateId']?.toString() ?? map['id']?.toString() ?? '',
                certificateNumber: map['certificateNumber']?.toString() ?? '',
                titleFa: map['titleFa']?.toString() ?? 'گواهی‌نامه پایان دوره',
                titleEn: map['titleEn']?.toString() ?? 'Certificate of Completion',
                studentNameFa: map['studentNameFa']?.toString() ?? map['studentName']?.toString() ?? '',
                studentNameEn: map['studentNameEn']?.toString() ?? '',
                courseFa: map['courseFa']?.toString() ?? map['courseTitle']?.toString() ?? '',
                courseEn: map['courseEn']?.toString() ?? '',
                gradeFa: map['gradeFa']?.toString() ?? map['grade']?.toString() ?? '',
                gradeEn: map['gradeEn']?.toString() ?? '',
                issueDateJalali: map['issueDateJalali']?.toString() ?? '',
                issueDateGregorian: map['issueDateGregorian']?.toString() ?? '',
                qrValidationUrl: map['qrValidationUrl']?.toString() ?? '',
              );
            }).toList();
          }
          return [];
        },
      );
      if (res.isSuccess) {
        return res;
      }
    } catch (_) {}

    return Result.success(List.unmodifiable(_certificates));
  }
}


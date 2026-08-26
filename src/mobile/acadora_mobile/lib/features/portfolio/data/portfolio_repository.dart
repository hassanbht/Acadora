import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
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

  PortfolioRepository(this._apiClient);

  Future<Result<List<ArtPieceModel>>> getStudentArtworks(String studentId) async {
    return Result.success([
      ArtPieceModel(
        artId: 'art-1',
        title: 'نگهبان جنگل جادویی',
        medium: 'نقاشی دیجیتال و تصویرسازی فتوشاپ',
        createdAtJalali: '۱۴۰۵/۰۵/۱۰',
        likesCount: 28,
        isPublic: true,
      ),
      ArtPieceModel(
        artId: 'art-2',
        title: 'طراحی پرتره فانتزی کاراکتر گربه',
        medium: 'اسکچینگ دیجیتال و سایه‌زنی برداری',
        createdAtJalali: '۱۴۰۵/۰۴/۱۸',
        likesCount: 35,
        isPublic: true,
      ),
    ]);
  }

  Future<Result<List<BilingualCertificateModel>>> getCertificates(String studentId) async {
    return Result.success([
      BilingualCertificateModel(
        certificateId: 'cert-101',
        certificateNumber: 'ACD-2026-9812',
        titleFa: 'گواهی‌نامه رسمی پایان دوره آموزشی',
        titleEn: 'Official Certificate of Course Completion',
        studentNameFa: 'آوا کاظمی',
        studentNameEn: 'Ava Kazemi',
        courseFa: 'طراحی کاراکتر و تصویرسازی دیجیتال پیشرفته',
        courseEn: 'Advanced Digital Character Design & Illustration',
        gradeFa: 'عالی (نمره: ۹۶ از ۱۰۰)',
        gradeEn: 'Excellence (Score: 96/100)',
        issueDateJalali: '۱۴۰۵/۰۵/۲۵',
        issueDateGregorian: 'August 16, 2026',
        qrValidationUrl: 'https://verify.acadora.ir/cert/ACD-2026-9812',
      ),
    ]);
  }
}

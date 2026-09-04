import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/result.dart';

final certificatesRepositoryProvider = Provider<CertificatesRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return CertificatesRepository(apiClient);
});

class CourseCertificateModel {
  final String certificateId;
  final String certificateNumber;
  final String studentId;
  final String studentName;
  final String courseId;
  final String courseTitle;
  final int courseHours;
  final String instructorName;
  final String grade; // 'ممتاز (A+)', 'عالی (A)', 'خیلی خوب (B)'
  final double scorePercent;
  final String issueDateJalali;
  final DateTime issueDate;
  final String descriptionEn;
  final String verificationUrl;
  final String digitalSeal;
  final bool isPublished;
  final DateTime createdAt;
  final DateTime updatedAt;

  CourseCertificateModel({
    required this.certificateId,
    required this.certificateNumber,
    required this.studentId,
    required this.studentName,
    required this.courseId,
    required this.courseTitle,
    this.courseHours = 36,
    required this.instructorName,
    this.grade = 'ممتاز (A+)',
    this.scorePercent = 98.0,
    required this.issueDateJalali,
    DateTime? issueDate,
    this.descriptionEn =
        'Has successfully completed the accredited professional curriculum in Digital Art & Creative Media.',
    String? verificationUrl,
    this.digitalSeal = 'SEAL-ACADORA-OFFICIAL-VERIFIED',
    this.isPublished = true,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : issueDate = issueDate ?? DateTime.now(),
        verificationUrl = verificationUrl ?? 'https://acadora.ir/verify/$certificateNumber',
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  CourseCertificateModel copyWith({
    String? certificateNumber,
    String? studentId,
    String? studentName,
    String? courseId,
    String? courseTitle,
    int? courseHours,
    String? instructorName,
    String? grade,
    double? scorePercent,
    String? issueDateJalali,
    DateTime? issueDate,
    String? descriptionEn,
    String? verificationUrl,
    String? digitalSeal,
    bool? isPublished,
    DateTime? updatedAt,
  }) {
    return CourseCertificateModel(
      certificateId: certificateId,
      certificateNumber: certificateNumber ?? this.certificateNumber,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      courseId: courseId ?? this.courseId,
      courseTitle: courseTitle ?? this.courseTitle,
      courseHours: courseHours ?? this.courseHours,
      instructorName: instructorName ?? this.instructorName,
      grade: grade ?? this.grade,
      scorePercent: scorePercent ?? this.scorePercent,
      issueDateJalali: issueDateJalali ?? this.issueDateJalali,
      issueDate: issueDate ?? this.issueDate,
      descriptionEn: descriptionEn ?? this.descriptionEn,
      verificationUrl: verificationUrl ?? this.verificationUrl,
      digitalSeal: digitalSeal ?? this.digitalSeal,
      isPublished: isPublished ?? this.isPublished,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}

class CertificatesRepository extends ChangeNotifier {
  final ApiClient _apiClient;
  final List<CourseCertificateModel> _certificates = [];

  CertificatesRepository(this._apiClient) {
    _initSampleCertificates();
  }

  void _initSampleCertificates() {
    _certificates.addAll([
      CourseCertificateModel(
        certificateId: 'cert-101',
        certificateNumber: 'ACD-1405-9812',
        studentId: 'child-1',
        studentName: 'آوا کاظمی',
        courseId: 'crs-101',
        courseTitle: 'دوره جامع تصویرسازی دیجیتال و طراحی کاراکتر',
        courseHours: 48,
        instructorName: 'استاد علیرضا کاظمی',
        grade: 'ممتاز (A+)',
        scorePercent: 98.5,
        issueDateJalali: '۱۴۰۵/۰۶/۱۵',
        descriptionEn: 'Official Certificate of Course Completion in Digital Illustration & Character Art',
        isPublished: true,
      ),
      CourseCertificateModel(
        certificateId: 'cert-102',
        certificateNumber: 'ACD-1405-9813',
        studentId: 'std-102',
        studentName: 'پرهام رضایی',
        courseId: 'crs-101',
        courseTitle: 'دوره جامع تصویرسازی دیجیتال و طراحی کاراکتر',
        courseHours: 48,
        instructorName: 'استاد علیرضا کاظمی',
        grade: 'خیلی خوب (A)',
        scorePercent: 92.0,
        issueDateJalali: '۱۴۰۵/۰۶/۱۶',
        descriptionEn: 'Official Certificate of Course Completion in Digital Illustration & Character Art',
        isPublished: true,
      ),
      CourseCertificateModel(
        certificateId: 'cert-103',
        certificateNumber: 'ACD-1405-9814',
        studentId: 'child-2',
        studentName: 'امیرعلی کاظمی',
        courseId: 'crs-102',
        courseTitle: 'کارگاه ساخت انیمیشن دوبعدی کودکان',
        courseHours: 36,
        instructorName: 'استاد سحر علیزاده',
        grade: 'ممتاز (A+)',
        scorePercent: 96.0,
        issueDateJalali: '۱۴۰۵/۰۶/۱۸',
        descriptionEn: 'Official Certificate of Course Completion in 2D Animation Production',
        isPublished: true,
      ),
    ]);
  }

  List<CourseCertificateModel> getCertificates({
    String? courseId,
    String? studentId,
    String? teacherName,
  }) {
    return _certificates.where((c) {
      if (courseId != null && c.courseId != courseId) return false;
      if (studentId != null && c.studentId != studentId) return false;
      if (teacherName != null && !c.instructorName.contains(teacherName)) return false;
      return true;
    }).toList();
  }

  Future<Result<CourseCertificateModel>> createCertificate({
    required String studentId,
    required String studentName,
    required String courseId,
    required String courseTitle,
    required int courseHours,
    required String instructorName,
    required String grade,
    required double scorePercent,
    required String issueDateJalali,
    String? customCertNumber,
    String? descriptionEn,
    bool isPublished = true,
  }) async {
    final certNumber = customCertNumber?.trim().isNotEmpty == true
        ? customCertNumber!.trim()
        : 'ACD-1405-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

    final newCert = CourseCertificateModel(
      certificateId: 'cert-${DateTime.now().millisecondsSinceEpoch}',
      certificateNumber: certNumber,
      studentId: studentId,
      studentName: studentName,
      courseId: courseId,
      courseTitle: courseTitle,
      courseHours: courseHours,
      instructorName: instructorName,
      grade: grade,
      scorePercent: scorePercent,
      issueDateJalali: issueDateJalali,
      descriptionEn: descriptionEn ?? 'Official Certificate of Course Completion in $courseTitle',
      isPublished: isPublished,
    );

    try {
      _apiClient.post<dynamic>(
        '/api/v1/certificates',
        data: {
          'studentPersonId': studentId,
          'courseId': courseId,
          'grade': grade,
          'scorePercent': scorePercent,
        },
        fromJson: (json) => json,
      ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'network', message: 'offline')));
    } catch (_) {
      // offline fallback
    }

    _certificates.insert(0, newCert);
    notifyListeners();
    return Result.success(newCert);
  }

  /// دریافت مدارک صادرشده از سرور
  Future<void> syncFromApi() async {
    try {
      final res = await _apiClient.get<List<dynamic>>(
        '/api/v1/certificates',
        fromJson: (json) => json is List ? json : [],
      );
      if (res.isSuccess && res.value.isNotEmpty) {
        for (final item in res.value) {
          if (item is Map<String, dynamic>) {
            final id = item['id']?.toString() ?? '';
            final certNumber = item['certificateNumber'] as String? ?? 'ACD-1405';
            if (id.isNotEmpty && !_certificates.any((c) => c.certificateId == id)) {
              _certificates.add(CourseCertificateModel(
                certificateId: id,
                certificateNumber: certNumber,
                studentId: item['studentPersonId']?.toString() ?? '',
                studentName: item['studentName'] as String? ?? 'هنرجو',
                courseId: item['courseId']?.toString() ?? '',
                courseTitle: item['courseTitle'] as String? ?? 'دوره آموزشی',
                instructorName: item['instructorName'] as String? ?? 'استاد دوره',
                grade: item['grade'] as String? ?? 'عالی (A)',
                scorePercent: (item['scorePercent'] as num?)?.toDouble() ?? 95.0,
                issueDateJalali: item['issueDateJalali'] as String? ?? '۱۴۰۵/۰۶/۰۱',
              ));
            }
          }
        }
        notifyListeners();
      }
    } catch (_) {
      // offline
    }
  }

  Future<Result<CourseCertificateModel>> updateCertificate(
      CourseCertificateModel updatedCert) async {
    final idx = _certificates.indexWhere((c) => c.certificateId == updatedCert.certificateId);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'گواهی‌نامه مورد نظر یافت نشد'));
    }

    final modified = updatedCert.copyWith(updatedAt: DateTime.now());
    _certificates[idx] = modified;
    notifyListeners();
    return Result.success(modified);
  }

  Future<Result<bool>> deleteCertificate(String certificateId) async {
    final idx = _certificates.indexWhere((c) => c.certificateId == certificateId);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'گواهی‌نامه مورد نظر یافت نشد'));
    }

    _certificates.removeAt(idx);
    notifyListeners();
    return Result.success(true);
  }

  Future<Result<bool>> togglePublish(String certificateId, bool isPublished) async {
    final idx = _certificates.indexWhere((c) => c.certificateId == certificateId);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'گواهی‌نامه مورد نظر یافت نشد'));
    }

    _certificates[idx] = _certificates[idx].copyWith(isPublished: isPublished);
    notifyListeners();
    return Result.success(true);
  }
}

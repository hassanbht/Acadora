import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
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
        verificationUrl =
            verificationUrl ?? 'https://acadora.ir/verify/$certificateNumber',
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  factory CourseCertificateModel.fromJson(Map<String, dynamic> json) {
    final certNumber = json['certificateNumber']?.toString() ?? 'ACD-1405';
    return CourseCertificateModel(
      certificateId:
          json['certificateId']?.toString() ?? json['id']?.toString() ?? '',
      certificateNumber: certNumber,
      studentId: json['studentId']?.toString() ??
          json['studentPersonId']?.toString() ??
          '',
      studentName: json['studentName']?.toString() ?? 'هنرجو',
      courseId: json['courseId']?.toString() ?? '',
      courseTitle: json['courseTitle']?.toString() ?? 'دوره آموزشی',
      courseHours: (json['courseHours'] is num)
          ? (json['courseHours'] as num).toInt()
          : 36,
      instructorName: (json['instructorName']?.toString().isNotEmpty == true && json['instructorName']?.toString() != 'استاد دوره') ? json['instructorName']!.toString() : 'تعیین‌نشده',
      grade: json['grade']?.toString() ?? 'ممتاز (A+)',
      scorePercent: (json['scorePercent'] is num)
          ? (json['scorePercent'] as num).toDouble()
          : 95.0,
      issueDateJalali: json['issueDateJalali']?.toString() ?? '۱۴۰۵/۰۶/۰۱',
      issueDate: json['issueDate'] != null
          ? DateTime.tryParse(json['issueDate'].toString())
          : null,
      descriptionEn: json['descriptionEn']?.toString() ??
          'Has successfully completed the accredited professional curriculum in Digital Art & Creative Media.',
      verificationUrl: json['verificationUrl']?.toString() ??
          'https://acadora.ir/verify/$certNumber',
      digitalSeal:
          json['digitalSeal']?.toString() ?? 'SEAL-ACADORA-OFFICIAL-VERIFIED',
      isPublished:
          json['isPublished'] == null ? true : json['isPublished'] == true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'certificateId': certificateId,
        'certificateNumber': certificateNumber,
        'studentId': studentId,
        'studentName': studentName,
        'courseId': courseId,
        'courseTitle': courseTitle,
        'courseHours': courseHours,
        'instructorName': instructorName,
        'grade': grade,
        'scorePercent': scorePercent,
        'issueDateJalali': issueDateJalali,
        'issueDate': issueDate.toIso8601String(),
        'descriptionEn': descriptionEn,
        'verificationUrl': verificationUrl,
        'digitalSeal': digitalSeal,
        'isPublished': isPublished,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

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

  CertificatesRepository(this._apiClient);

  List<CourseCertificateModel> getCertificates({
    String? courseId,
    String? studentId,
    String? teacherName,
  }) {
    return _certificates.where((c) {
      if (courseId != null && c.courseId != courseId) return false;
      if (studentId != null && c.studentId != studentId) return false;
      if (teacherName != null && !c.instructorName.contains(teacherName)) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<Result<List<CourseCertificateModel>>> fetchCertificates({
    String? courseId,
    String? studentId,
    String? teacherName,
  }) async {
    try {
      final res = await _apiClient.get<List<CourseCertificateModel>>(
        ApiEndpoints.certificates,
        queryParameters: {
          if (courseId != null) 'courseId': courseId,
          if (studentId != null) 'studentId': studentId,
        },
        fromJson: (json) {
          if (json is List) {
            return json
                .map((e) =>
                    CourseCertificateModel.fromJson(e as Map<String, dynamic>))
                .toList();
          }
          return [];
        },
      );
      if (res.isSuccess) {
        _certificates.clear();
        _certificates.addAll(res.value);
        notifyListeners();
        return res;
      }
    } catch (_) {}
    return Result.success(getCertificates(
        courseId: courseId, studentId: studentId, teacherName: teacherName));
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
      descriptionEn: descriptionEn ??
          'Official Certificate of Course Completion in $courseTitle',
      isPublished: isPublished,
    );

    _certificates.insert(0, newCert);
    notifyListeners();

    _apiClient
        .post<CourseCertificateModel>(
          ApiEndpoints.certificates,
          data: newCert.toJson(),
          fromJson: (json) =>
              CourseCertificateModel.fromJson(json as Map<String, dynamic>),
        )
        .catchError((_) => Result.failure<CourseCertificateModel>(
            const AppError(code: 'network', message: 'offline')));

    return Result.success(newCert);
  }

  /// همگام‌سازی مدارک صادرشده از سرور
  Future<void> syncFromApi() async {
    await fetchCertificates();
  }

  Future<Result<CourseCertificateModel>> updateCertificate(
      CourseCertificateModel updatedCert) async {
    final idx = _certificates
        .indexWhere((c) => c.certificateId == updatedCert.certificateId);
    if (idx == -1) {
      return Result.failure(const AppError(
          code: 'not_found', message: 'گواهی‌نامه مورد نظر یافت نشد'));
    }

    final modified = updatedCert.copyWith(updatedAt: DateTime.now());
    _certificates[idx] = modified;

    try {
      await _apiClient.put(
        ApiEndpoints.certificateDetail(updatedCert.certificateId),
        data: modified.toJson(),
        fromJson: (json) => json,
      );
    } catch (_) {}

    notifyListeners();
    return Result.success(modified);
  }

  Future<Result<bool>> deleteCertificate(String certificateId) async {
    final idx =
        _certificates.indexWhere((c) => c.certificateId == certificateId);
    if (idx == -1) {
      return Result.failure(const AppError(
          code: 'not_found', message: 'گواهی‌نامه مورد نظر یافت نشد'));
    }

    _certificates.removeAt(idx);

    try {
      await _apiClient.delete(
        ApiEndpoints.certificateDetail(certificateId),
        fromJson: (json) => json,
      );
    } catch (_) {}

    notifyListeners();
    return Result.success(true);
  }

  Future<Result<bool>> togglePublish(
      String certificateId, bool isPublished) async {
    final idx =
        _certificates.indexWhere((c) => c.certificateId == certificateId);
    if (idx == -1) {
      return Result.failure(const AppError(
          code: 'not_found', message: 'گواهی‌نامه مورد نظر یافت نشد'));
    }

    _certificates[idx] = _certificates[idx].copyWith(isPublished: isPublished);

    try {
      await _apiClient.put(
        ApiEndpoints.certificateDetail(certificateId),
        data: {'isPublished': isPublished},
        fromJson: (json) => json,
      );
    } catch (_) {}

    notifyListeners();
    return Result.success(true);
  }
}

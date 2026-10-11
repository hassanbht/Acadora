import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import '../../../core/jalali_utils.dart';

final evaluationsRepositoryProvider = Provider<EvaluationsRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return EvaluationsRepository(apiClient);
});

class SkillMetricModel {
  final String skillId;
  final String skillName;
  final int scoreOutOf10; // ۱ تا ۱۰
  final int maxScore;
  final String? description;

  SkillMetricModel({
    required this.skillId,
    required this.skillName,
    required this.scoreOutOf10,
    this.maxScore = 10,
    this.description,
  });

  factory SkillMetricModel.fromJson(Map<String, dynamic> json) {
    return SkillMetricModel(
      skillId: json['skillId']?.toString() ?? '',
      skillName: json['skillName']?.toString() ?? '',
      scoreOutOf10: (json['scoreOutOf10'] is num) ? (json['scoreOutOf10'] as num).toInt() : 0,
      maxScore: (json['maxScore'] is num) ? (json['maxScore'] as num).toInt() : 10,
      description: json['description']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'skillId': skillId,
        'skillName': skillName,
        'scoreOutOf10': scoreOutOf10,
        'maxScore': maxScore,
        'description': description,
      };

  String get descriptiveLabel {
    if (scoreOutOf10 >= 9) return 'عالی';
    if (scoreOutOf10 >= 7) return 'خیلی خوب';
    if (scoreOutOf10 >= 5) return 'خوب';
    if (scoreOutOf10 > 0) return 'نیازمند تمرین بیشتر';
    return 'در انتظار ارزیابی';
  }

  Color get scoreColor {
    if (scoreOutOf10 >= 9) return const Color(0xFF10B981);
    if (scoreOutOf10 >= 7) return const Color(0xFF0D9488);
    if (scoreOutOf10 >= 5) return const Color(0xFFF59E0B);
    if (scoreOutOf10 > 0) return const Color(0xFFEF4444);
    return Colors.grey;
  }

  SkillMetricModel copyWith({
    String? skillName,
    int? scoreOutOf10,
    String? description,
  }) {
    return SkillMetricModel(
      skillId: skillId,
      skillName: skillName ?? this.skillName,
      scoreOutOf10: scoreOutOf10 ?? this.scoreOutOf10,
      maxScore: maxScore,
      description: description ?? this.description,
    );
  }
}

class ReportCardModel {
  final String reportCardId;
  final String studentId;
  final String studentName;
  final String classId;
  final String courseTitle;
  final String instructorName;
  final String termJalali;
  final String overallGrade;
  final double gpaOutOf100;
  final String evalDateJalali;
  final List<SkillMetricModel> skills;
  final List<String> strengths;
  final List<String> areasToImprove;
  final String overallFeedback;
  final String teacherSignatureSeal;
  final bool isPublishedToParents;
  final DateTime createdAt;
  final DateTime updatedAt;

  ReportCardModel({
    required this.reportCardId,
    required this.studentId,
    required this.studentName,
    this.classId = '',
    required this.courseTitle,
    required this.instructorName,
    required this.termJalali,
    required this.overallGrade,
    this.gpaOutOf100 = 0.0,
    required this.evalDateJalali,
    required this.skills,
    this.strengths = const [],
    this.areasToImprove = const [],
    required this.overallFeedback,
    required this.teacherSignatureSeal,
    required this.isPublishedToParents,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  factory ReportCardModel.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'] as List<dynamic>? ?? [];
    final skillsList = rawSkills.map((s) => SkillMetricModel.fromJson(s as Map<String, dynamic>)).toList();
    final rawStrengths = json['strengths'] as List<dynamic>? ?? [];
    final rawAreas = json['areasToImprove'] as List<dynamic>? ?? [];

    return ReportCardModel(
      reportCardId: json['reportCardId']?.toString() ?? json['id']?.toString() ?? '',
      studentId: json['studentId']?.toString() ?? '',
      studentName: json['studentName']?.toString() ?? '',
      classId: json['classId']?.toString() ?? '',
      courseTitle: json['courseTitle']?.toString() ?? '',
      instructorName: json['instructorName']?.toString() ?? '',
      termJalali: json['termJalali']?.toString() ?? '',
      overallGrade: json['overallGrade']?.toString() ?? '',
      gpaOutOf100: (json['gpaOutOf100'] is num) ? (json['gpaOutOf100'] as num).toDouble() : 0.0,
      evalDateJalali: json['evalDateJalali']?.toString() ?? '',
      skills: skillsList,
      strengths: rawStrengths.map((e) => e.toString()).toList(),
      areasToImprove: rawAreas.map((e) => e.toString()).toList(),
      overallFeedback: json['overallFeedback']?.toString() ?? '',
      teacherSignatureSeal: json['teacherSignatureSeal']?.toString() ?? '',
      isPublishedToParents: json['isPublishedToParents'] == true,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
      updatedAt: json['updatedAt'] != null ? DateTime.tryParse(json['updatedAt'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'reportCardId': reportCardId,
        'studentId': studentId,
        'studentName': studentName,
        'classId': classId,
        'courseTitle': courseTitle,
        'instructorName': instructorName,
        'termJalali': termJalali,
        'overallGrade': overallGrade,
        'gpaOutOf100': gpaOutOf100,
        'evalDateJalali': evalDateJalali,
        'skills': skills.map((s) => s.toJson()).toList(),
        'strengths': strengths,
        'areasToImprove': areasToImprove,
        'overallFeedback': overallFeedback,
        'teacherSignatureSeal': teacherSignatureSeal,
        'isPublishedToParents': isPublishedToParents,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  ReportCardModel copyWith({
    String? studentId,
    String? studentName,
    String? classId,
    String? courseTitle,
    String? instructorName,
    String? termJalali,
    String? overallGrade,
    double? gpaOutOf100,
    String? evalDateJalali,
    List<SkillMetricModel>? skills,
    List<String>? strengths,
    List<String>? areasToImprove,
    String? overallFeedback,
    String? teacherSignatureSeal,
    bool? isPublishedToParents,
    DateTime? updatedAt,
  }) {
    return ReportCardModel(
      reportCardId: reportCardId,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      classId: classId ?? this.classId,
      courseTitle: courseTitle ?? this.courseTitle,
      instructorName: instructorName ?? this.instructorName,
      termJalali: termJalali ?? this.termJalali,
      overallGrade: overallGrade ?? this.overallGrade,
      gpaOutOf100: gpaOutOf100 ?? this.gpaOutOf100,
      evalDateJalali: evalDateJalali ?? this.evalDateJalali,
      skills: skills ?? this.skills,
      strengths: strengths ?? this.strengths,
      areasToImprove: areasToImprove ?? this.areasToImprove,
      overallFeedback: overallFeedback ?? this.overallFeedback,
      teacherSignatureSeal: teacherSignatureSeal ?? this.teacherSignatureSeal,
      isPublishedToParents: isPublishedToParents ?? this.isPublishedToParents,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}

class EvaluationsRepository extends ChangeNotifier {
  final ApiClient _apiClient;
  final List<ReportCardModel> _reportCards = [];

  EvaluationsRepository(this._apiClient);

  List<ReportCardModel> getAllReportCards({String? teacherName, String? classId, String? studentId}) {
    return _reportCards.where((rc) {
      if (teacherName != null && !rc.instructorName.contains(teacherName)) return false;
      if (classId != null && rc.classId != classId) return false;
      if (studentId != null && rc.studentId != studentId) return false;
      return true;
    }).toList();
  }

  Future<Result<List<ReportCardModel>>> fetchReportCards({String? teacherName, String? classId, String? studentId}) async {
    try {
      final res = await _apiClient.get<List<ReportCardModel>>(
        ApiEndpoints.evaluations,
        queryParameters: {
          if (classId != null) 'classId': classId,
          if (studentId != null) 'studentId': studentId,
          if (teacherName != null) 'teacherName': teacherName,
        },
        fromJson: (json) {
          if (json is List) {
            return json.map((e) => ReportCardModel.fromJson(e as Map<String, dynamic>)).toList();
          }
          return [];
        },
      );
      if (res.isSuccess) {
        _reportCards.clear();
        _reportCards.addAll(res.value);
        notifyListeners();
      }
      return res;
    } catch (e) {
      return Result.failure(AppError(code: 'evaluations.fetch_error', message: e.toString()));
    }
  }

  Future<Result<List<ReportCardModel>>> getStudentReportCards(String studentId) async {
    final list = _reportCards.where((rc) => rc.studentId == studentId || rc.isPublishedToParents).toList();
    return Result.success(list);
  }

  Future<Result<ReportCardModel>> submitReportCard({
    required String studentId,
    required String studentName,
    String classId = '',
    required String courseTitle,
    required String instructorName,
    required String termJalali,
    required String overallGrade,
    required List<SkillMetricModel> skills,
    List<String> strengths = const [],
    List<String> areasToImprove = const [],
    required String overallFeedback,
    required bool publishDirectly,
  }) async {
    // محاسبه خودکار میانگین نمرات مهارت‌ها از ۱۰۰
    double calculatedGpa = 0.0;
    if (skills.isNotEmpty) {
      final sum = skills.map((s) => s.scoreOutOf10).fold(0, (a, b) => a + b);
      calculatedGpa = (sum / (skills.length * 10)) * 100;
    }

    final newCard = ReportCardModel(
      reportCardId: 'rc-${DateTime.now().millisecondsSinceEpoch}',
      studentId: studentId,
      studentName: studentName,
      classId: classId,
      courseTitle: courseTitle,
      instructorName: instructorName,
      termJalali: termJalali,
      overallGrade: overallGrade,
      gpaOutOf100: double.parse(calculatedGpa.toStringAsFixed(1)),
      evalDateJalali: JalaliUtils.formatJalali(DateTime.now()),
      skills: skills,
      strengths: strengths,
      areasToImprove: areasToImprove,
      overallFeedback: overallFeedback,
      teacherSignatureSeal: 'SEAL-DIGITAL-TEACHER-OFFICIAL',
      isPublishedToParents: publishDirectly,
    );

    _reportCards.insert(0, newCard);
    notifyListeners();

    try {
      final res = await _apiClient.post<ReportCardModel>(
        ApiEndpoints.evaluations,
        data: newCard.toJson(),
        fromJson: (json) => ReportCardModel.fromJson(json as Map<String, dynamic>),
      );
      if (res.isSuccess) {
        final serverCard = res.value;
        final idx = _reportCards.indexWhere((rc) => rc.reportCardId == newCard.reportCardId);
        if (idx != -1) {
          _reportCards[idx] = serverCard;
          notifyListeners();
        }
        return Result.success(serverCard);
      }
    } catch (_) {}

    return Result.success(newCard);
  }

  Future<Result<ReportCardModel>> updateReportCard(ReportCardModel updatedCard) async {
    final idx = _reportCards.indexWhere((rc) => rc.reportCardId == updatedCard.reportCardId);
    if (idx == -1) {
      return Result.failure(const AppError(code: 'not_found', message: 'کارنامه مورد نظر یافت نشد'));
    }

    // محاسبه مجدد معدل
    double calculatedGpa = updatedCard.gpaOutOf100;
    if (updatedCard.skills.isNotEmpty) {
      final sum = updatedCard.skills.map((s) => s.scoreOutOf10).fold(0, (a, b) => a + b);
      calculatedGpa = (sum / (updatedCard.skills.length * 10)) * 100;
    }

    final modified = updatedCard.copyWith(
      gpaOutOf100: double.parse(calculatedGpa.toStringAsFixed(1)),
      updatedAt: DateTime.now(),
    );

    _reportCards[idx] = modified;

    try {
      await _apiClient.put(
        ApiEndpoints.evaluationDetail(updatedCard.reportCardId),
        data: modified.toJson(),
        fromJson: (json) => json,
      );
    } catch (_) {}

    notifyListeners();
    return Result.success(modified);
  }

  Future<Result<bool>> deleteReportCard(String reportCardId) async {
    final idx = _reportCards.indexWhere((rc) => rc.reportCardId == reportCardId);
    if (idx == -1) {
      return Result.failure(const AppError(code: 'not_found', message: 'کارنامه مورد نظر یافت نشد'));
    }

    _reportCards.removeAt(idx);

    try {
      await _apiClient.delete(
        ApiEndpoints.evaluationDetail(reportCardId),
        fromJson: (json) => json,
      );
    } catch (_) {}

    notifyListeners();
    return Result.success(true);
  }

  // مهارت‌های پیش‌فرض دوره
  static List<SkillMetricModel> getDefaultSkillsForCourse(String courseTitle) {
    if (courseTitle.contains('انیمیشن')) {
      return [
        SkillMetricModel(skillId: 's1', skillName: 'طراحی فریم‌های کلیدی و تایمینگ', scoreOutOf10: 5),
        SkillMetricModel(skillId: 's2', skillName: 'اصول ۱۲گانه انیمیشن (اسکواش و استرچ)', scoreOutOf10: 5),
        SkillMetricModel(skillId: 's3', skillName: 'طراحی استوری‌بورد و دکوپاژ', scoreOutOf10: 5),
        SkillMetricModel(skillId: 's4', skillName: 'نرم‌افزار انیمیشن و خروجی ویدیو', scoreOutOf10: 5),
        SkillMetricModel(skillId: 's5', skillName: 'خلاقیت داستانی و طراحی شخصیت', scoreOutOf10: 5),
      ];
    } else if (courseTitle.contains('پایتون') || courseTitle.contains('برنامه‌نویسی')) {
      return [
        SkillMetricModel(skillId: 's1', skillName: 'درک منطق الگوریتم و فلوچارت', scoreOutOf10: 5),
        SkillMetricModel(skillId: 's2', skillName: 'توابع، ساختارهای داده و لیست‌ها', scoreOutOf10: 5),
        SkillMetricModel(skillId: 's3', skillName: 'برنامه‌نویسی شی‌گرا و ماژولار', scoreOutOf10: 5),
        SkillMetricModel(skillId: 's4', skillName: 'دیباگ و حل مسئله کد', scoreOutOf10: 5),
        SkillMetricModel(skillId: 's5', skillName: 'پیاده‌سازی پروژه نهایی بازی‌سازی', scoreOutOf10: 5),
      ];
    }

    return [
      SkillMetricModel(skillId: 's1', skillName: 'تکنیک و تسلط بر قلم‌نوری و ابزار', scoreOutOf10: 5),
      SkillMetricModel(skillId: 's2', skillName: 'خلاقیت، ایده‌پردازی و تفکر بصری', scoreOutOf10: 5),
      SkillMetricModel(skillId: 's3', skillName: 'ترکیب‌بندی، تناسبات و پرسپکتیو', scoreOutOf10: 5),
      SkillMetricModel(skillId: 's4', skillName: 'رنگ‌شناسی، نور و هارمونی دیجیتال', scoreOutOf10: 5),
      SkillMetricModel(skillId: 's5', skillName: 'انضباط کلاسی، پشتکار و انجام تکالیف', scoreOutOf10: 5),
    ];
  }
}

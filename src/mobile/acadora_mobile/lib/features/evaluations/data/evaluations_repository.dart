import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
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

  String get descriptiveLabel {
    if (scoreOutOf10 >= 9) return 'عالی';
    if (scoreOutOf10 >= 7) return 'خیلی خوب';
    if (scoreOutOf10 >= 5) return 'خوب';
    return 'نیازمند تمرین بیشتر';
  }

  Color get scoreColor {
    if (scoreOutOf10 >= 9) return const Color(0xFF10B981);
    if (scoreOutOf10 >= 7) return const Color(0xFF0D9488);
    if (scoreOutOf10 >= 5) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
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
  final String overallGrade; // 'عالی (رتبه ممتاز)', 'خیلی خوب (ارتقا به سطح بعد)', 'خوب و قابل قبول', 'نیازمند تلاش و تمرین'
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
    this.classId = 'cls-101',
    required this.courseTitle,
    required this.instructorName,
    required this.termJalali,
    required this.overallGrade,
    this.gpaOutOf100 = 92.0,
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

  EvaluationsRepository(this._apiClient) {
    _initSampleReportCards();
  }

  void _initSampleReportCards() {
    _reportCards.addAll([
      ReportCardModel(
        reportCardId: 'rc-01',
        studentId: 'child-1',
        studentName: 'آوا کاظمی',
        classId: 'cls-101',
        courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
        instructorName: 'استاد علیرضا کاظمی',
        termJalali: 'ترم تابستان ۱۴۰۵',
        overallGrade: 'عالی (رتبه ممتاز - ارتقا به سطح پیشرفته)',
        gpaOutOf100: 95.0,
        evalDateJalali: '۱۴۰۵/۰۶/۱۵',
        skills: [
          SkillMetricModel(skillId: 's1', skillName: 'تکنیک و تسلط بر قلم‌نوری', scoreOutOf10: 10),
          SkillMetricModel(skillId: 's2', skillName: 'خلاقیت و ایده‌پردازی کاراکتر', scoreOutOf10: 9),
          SkillMetricModel(skillId: 's3', skillName: 'ترکیب‌بندی، تناسبات و پرسپکتیو', scoreOutOf10: 9),
          SkillMetricModel(skillId: 's4', skillName: 'رنگ‌شناسی، نور و هارمونی دیجیتال', scoreOutOf10: 10),
          SkillMetricModel(skillId: 's5', skillName: 'انضباط کلاسی، پشتکار و انجام تکالیف', scoreOutOf10: 9),
        ],
        strengths: ['تسلط فوق‌العاده بر لایه‌بندی و براش‌های نوری', 'خلاقیت بالا در فضاسازی فانتزی'],
        areasToImprove: ['تمرین بیشتر روی آناتومی دست و فیگورهای پویا'],
        overallFeedback:
            'آوا در این ترم پیشرفت خیره‌کننده‌ای در فضاسازی دیجیتال و درک عمق میدان داشت. با توجه به استعداد بالا، ورود ایشان به کارگاه مت‌پینتینگ و کانسپت آرت پیشرفته تایید می‌گردد.',
        teacherSignatureSeal: 'SEAL-ALIREZA-KAZEMI-CERTIFIED-1405',
        isPublishedToParents: true,
      ),
      ReportCardModel(
        reportCardId: 'rc-02',
        studentId: 'std-102',
        studentName: 'پرهام رضایی',
        classId: 'cls-101',
        courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
        instructorName: 'استاد علیرضا کاظمی',
        termJalali: 'ترم تابستان ۱۴۰۵',
        overallGrade: 'خیلی خوب (ارتقا به سطح بعد)',
        gpaOutOf100: 84.0,
        evalDateJalali: '۱۴۰۵/۰۶/۱۶',
        skills: [
          SkillMetricModel(skillId: 's1', skillName: 'تکنیک و تسلط بر قلم‌نوری', scoreOutOf10: 8),
          SkillMetricModel(skillId: 's2', skillName: 'خلاقیت و ایده‌پردازی کاراکتر', scoreOutOf10: 9),
          SkillMetricModel(skillId: 's3', skillName: 'ترکیب‌بندی، تناسبات و پرسپکتیو', scoreOutOf10: 8),
          SkillMetricModel(skillId: 's4', skillName: 'رنگ‌شناسی، نور و هارمونی دیجیتال', scoreOutOf10: 8),
          SkillMetricModel(skillId: 's5', skillName: 'انضباط کلاسی، پشتکار و انجام تکالیف', scoreOutOf10: 9),
        ],
        strengths: ['علاقه‌مندی بسیار بالا به طراحی کاراکترهای کمیک'],
        areasToImprove: ['کنترل فشار قلم و خطوط محیطی تمیزتر'],
        overallFeedback:
            'پرهام هنرجوی پرانرژی و خلاقی است. در صورت استمرار تمرینات خطی در منزل، کیفیت آثارش دوچندان خواهد شد.',
        teacherSignatureSeal: 'SEAL-ALIREZA-KAZEMI-CERTIFIED-1405',
        isPublishedToParents: true,
      ),
    ]);
  }

  List<ReportCardModel> getAllReportCards({String? teacherName, String? classId, String? studentId}) {
    return _reportCards.where((rc) {
      if (teacherName != null && !rc.instructorName.contains(teacherName)) return false;
      if (classId != null && rc.classId != classId) return false;
      if (studentId != null && rc.studentId != studentId) return false;
      return true;
    }).toList();
  }

  Future<Result<List<ReportCardModel>>> getStudentReportCards(String studentId) async {
    final list = _reportCards.where((rc) => rc.studentId == studentId || rc.isPublishedToParents).toList();
    return Result.success(list.isNotEmpty ? list : _reportCards);
  }

  Future<Result<ReportCardModel>> submitReportCard({
    required String studentId,
    required String studentName,
    String classId = 'cls-101',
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
    return Result.success(newCard);
  }

  Future<Result<ReportCardModel>> updateReportCard(ReportCardModel updatedCard) async {
    final idx = _reportCards.indexWhere((rc) => rc.reportCardId == updatedCard.reportCardId);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'کارنامه مورد نظر یافت نشد'));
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
    notifyListeners();
    return Result.success(modified);
  }

  Future<Result<bool>> deleteReportCard(String reportCardId) async {
    final idx = _reportCards.indexWhere((rc) => rc.reportCardId == reportCardId);
    if (idx == -1) {
      return Result.failure(AppError(code: 'not_found', message: 'کارنامه مورد نظر یافت نشد'));
    }

    _reportCards.removeAt(idx);
    notifyListeners();
    return Result.success(true);
  }

  // نمونه مهارت‌های پیش‌فرض دوره
  static List<SkillMetricModel> getDefaultSkillsForCourse(String courseTitle) {
    if (courseTitle.contains('انیمیشن')) {
      return [
        SkillMetricModel(skillId: 's1', skillName: 'طراحی فریم‌های کلیدی و تایمینگ', scoreOutOf10: 9),
        SkillMetricModel(skillId: 's2', skillName: 'اصول ۱۲گانه انیمیشن (اسکواش و استرچ)', scoreOutOf10: 8),
        SkillMetricModel(skillId: 's3', skillName: 'طراحی استوری‌بورد و دکوپاژ', scoreOutOf10: 9),
        SkillMetricModel(skillId: 's4', skillName: 'نرم‌افزار انیمیشن و خروجی ویدیو', scoreOutOf10: 8),
        SkillMetricModel(skillId: 's5', skillName: 'خلاقیت داستانی و طراحی شخصیت', scoreOutOf10: 10),
      ];
    } else if (courseTitle.contains('پایتون') || courseTitle.contains('برنامه‌نویسی')) {
      return [
        SkillMetricModel(skillId: 's1', skillName: 'درک منطق الگوریتم و فلوچارت', scoreOutOf10: 9),
        SkillMetricModel(skillId: 's2', skillName: 'توابع، ساختارهای داده و لیست‌ها', scoreOutOf10: 8),
        SkillMetricModel(skillId: 's3', skillName: 'برنامه‌نویسی شی‌گرا و ماژولار', scoreOutOf10: 8),
        SkillMetricModel(skillId: 's4', skillName: 'دیباگ و حل مسئله کد', scoreOutOf10: 9),
        SkillMetricModel(skillId: 's5', skillName: 'پیاده‌سازی پروژه نهایی بازی‌سازی', scoreOutOf10: 10),
      ];
    }

    return [
      SkillMetricModel(skillId: 's1', skillName: 'تکنیک و تسلط بر قلم‌نوری و ابزار', scoreOutOf10: 9),
      SkillMetricModel(skillId: 's2', skillName: 'خلاقیت، ایده‌پردازی و تفکر بصری', scoreOutOf10: 9),
      SkillMetricModel(skillId: 's3', skillName: 'ترکیب‌بندی، تناسبات و پرسپکتیو', scoreOutOf10: 8),
      SkillMetricModel(skillId: 's4', skillName: 'رنگ‌شناسی، نور و هارمونی دیجیتال', scoreOutOf10: 9),
      SkillMetricModel(skillId: 's5', skillName: 'انضباط کلاسی، پشتکار و انجام تکالیف', scoreOutOf10: 10),
    ];
  }
}

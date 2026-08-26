import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final evaluationsRepositoryProvider = Provider<EvaluationsRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return EvaluationsRepository(apiClient);
});

class SkillMetricModel {
  final String skillId;
  final String skillName;
  final int scoreOutOf10;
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
}

class ReportCardModel {
  final String reportCardId;
  final String studentId;
  final String studentName;
  final String courseTitle;
  final String instructorName;
  final String termJalali;
  final String overallGrade; // 'عالی (رتبه ممتاز)', 'خیلی خوب', 'خوب'
  final String evalDateJalali;
  final List<SkillMetricModel> skills;
  final String overallFeedback;
  final String teacherSignatureSeal;
  final bool isPublishedToParents;

  ReportCardModel({
    required this.reportCardId,
    required this.studentId,
    required this.studentName,
    required this.courseTitle,
    required this.instructorName,
    required this.termJalali,
    required this.overallGrade,
    required this.evalDateJalali,
    required this.skills,
    required this.overallFeedback,
    required this.teacherSignatureSeal,
    required this.isPublishedToParents,
  });

  ReportCardModel copyWith({
    bool? isPublishedToParents,
  }) {
    return ReportCardModel(
      reportCardId: reportCardId,
      studentId: studentId,
      studentName: studentName,
      courseTitle: courseTitle,
      instructorName: instructorName,
      termJalali: termJalali,
      overallGrade: overallGrade,
      evalDateJalali: evalDateJalali,
      skills: skills,
      overallFeedback: overallFeedback,
      teacherSignatureSeal: teacherSignatureSeal,
      isPublishedToParents: isPublishedToParents ?? this.isPublishedToParents,
    );
  }
}

class EvaluationsRepository {
  final ApiClient _apiClient;

  EvaluationsRepository(this._apiClient);

  Future<Result<List<ReportCardModel>>> getStudentReportCards(String studentId) async {
    return Result.success([
      ReportCardModel(
        reportCardId: 'rc-01',
        studentId: studentId,
        studentName: 'آوا کاظمی',
        courseTitle: 'نقاشی دیجیتال و کانسپت آرت کودکان و نوجوانان',
        instructorName: 'استاد سحر علیزاده',
        termJalali: 'ترم تابستان ۱۴۰۳',
        overallGrade: 'عالی (رتبه ممتاز)',
        evalDateJalali: '۱۴۰۳/۰۶/۱۵',
        skills: [
          SkillMetricModel(skillId: 's1', skillName: 'تکنیک و تسلط بر قلم‌نوری', scoreOutOf10: 10),
          SkillMetricModel(skillId: 's2', skillName: 'خلاقیت و ایده‌پردازی کاراکتر', scoreOutOf10: 9),
          SkillMetricModel(skillId: 's3', skillName: 'ترکیب‌بندی و پرسپکتیو', scoreOutOf10: 8),
          SkillMetricModel(skillId: 's4', skillName: 'رنگ‌شناسی و هارمونی نور', scoreOutOf10: 9),
          SkillMetricModel(skillId: 's5', skillName: 'انضباط، پشتکار و تمرین در منزل', scoreOutOf10: 10),
        ],
        overallFeedback:
            'آوا در این ترم پیشرفت خیره‌کننده‌ای در فضاسازی دیجیتال و درک عمق میدان داشت. پیشنهاد می‌شود در ترم بعد وارد کارگاه مت‌پینتینگ و فوتوبشینگ پیشرفته شود.',
        teacherSignatureSeal: 'SEAL-INSTRUCTOR-SAHAR-ALIZADEH-VERIFIED',
        isPublishedToParents: true,
      ),
    ]);
  }

  Future<Result<ReportCardModel>> submitReportCard({
    required String studentId,
    required String studentName,
    required String courseTitle,
    required String instructorName,
    required String termJalali,
    required String overallGrade,
    required List<SkillMetricModel> skills,
    required String overallFeedback,
    required bool publishDirectly,
  }) async {
    final newCard = ReportCardModel(
      reportCardId: 'rc-${DateTime.now().millisecondsSinceEpoch}',
      studentId: studentId,
      studentName: studentName,
      courseTitle: courseTitle,
      instructorName: instructorName,
      termJalali: termJalali,
      overallGrade: overallGrade,
      evalDateJalali: 'امروز',
      skills: skills,
      overallFeedback: overallFeedback,
      teacherSignatureSeal: 'SEAL-DIGITAL-TEACHER-OFFICIAL',
      isPublishedToParents: publishDirectly,
    );

    return Result.success(newCard);
  }
}

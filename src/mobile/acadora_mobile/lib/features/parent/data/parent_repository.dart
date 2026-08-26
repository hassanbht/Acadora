import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final parentRepositoryProvider = Provider<ParentRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ParentRepository(apiClient);
});

class ChildProfileModel {
  final String studentId;
  final String fullName;
  final String avatarUrl;
  final String levelTitle;
  final int makeupCreditsCount;
  final int attendanceRatePercent;

  ChildProfileModel({
    required this.studentId,
    required this.fullName,
    required this.avatarUrl,
    required this.levelTitle,
    required this.makeupCreditsCount,
    required this.attendanceRatePercent,
  });

  factory ChildProfileModel.fromJson(Map<String, dynamic> json) {
    return ChildProfileModel(
      studentId: json['studentId'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String? ?? '',
      levelTitle: json['levelTitle'] as String? ?? 'سطح مقدماتی',
      makeupCreditsCount: json['makeupCreditsCount'] as int? ?? 0,
      attendanceRatePercent: json['attendanceRatePercent'] as int? ?? 100,
    );
  }
}

class ChildCourseScheduleModel {
  final String courseId;
  final String title;
  final String teacherName;
  final String weeklyTime;
  final String roomName;
  final int nextSessionNumber;
  final String nextSessionDate;

  ChildCourseScheduleModel({
    required this.courseId,
    required this.title,
    required this.teacherName,
    required this.weeklyTime,
    required this.roomName,
    required this.nextSessionNumber,
    required this.nextSessionDate,
  });
}

class ParentRepository {
  final ApiClient _apiClient;

  ParentRepository(this._apiClient);

  Future<Result<List<ChildProfileModel>>> getFamilyChildren() async {
    return Result.success([
      ChildProfileModel(
        studentId: 'child-1',
        fullName: 'آوا کاظمی',
        avatarUrl: '',
        levelTitle: 'طراحی کاراکتر پیشرفته',
        makeupCreditsCount: 2,
        attendanceRatePercent: 95,
      ),
      ChildProfileModel(
        studentId: 'child-2',
        fullName: 'امیرعلی کاظمی',
        avatarUrl: '',
        levelTitle: 'مبانی نقاشی دیجیتال',
        makeupCreditsCount: 0,
        attendanceRatePercent: 100,
      ),
    ]);
  }

  Future<Result<List<ChildCourseScheduleModel>>> getChildSchedule(String studentId) async {
    if (studentId == 'child-2') {
      return Result.success([
        ChildCourseScheduleModel(
          courseId: 'c2',
          title: 'مبانی نقاشی دیجیتال کودکان',
          teacherName: 'استاد نیلوفر حسینی',
          weeklyTime: 'یکشنبه‌ها و سه‌شنبه‌ها • ۱۷:۰۰ الی ۱۸:۳۰',
          roomName: 'آتلیه رنگ و خلاقیت',
          nextSessionNumber: 2,
          nextSessionDate: 'سه‌شنبه ۲۸ مرداد',
        ),
      ]);
    }

    return Result.success([
      ChildCourseScheduleModel(
        courseId: 'c1',
        title: 'طراحی کاراکتر و تصویرسازی دیجیتال',
        teacherName: 'استاد علیرضا کاظمی',
        weeklyTime: 'روزهای زوج • ۱۶:۰۰ الی ۱۸:۰۰',
        roomName: 'آتلیه هنر ۲',
        nextSessionNumber: 5,
        nextSessionDate: 'دوشنبه ۲۷ مرداد',
      ),
      ChildCourseScheduleModel(
        courseId: 'c3',
        title: 'کارگاه انیمیشن دو بعدی',
        teacherName: 'استاد مهدی نادری',
        weeklyTime: 'پنج‌شنبه‌ها • ۱۰:۰۰ الی ۱۲:۰۰',
        roomName: 'سایت انیمیشن ۱',
        nextSessionNumber: 8,
        nextSessionDate: 'پنج‌شنبه ۳۰ مرداد',
      ),
    ]);
  }
}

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
  final String todayAttendanceStatus;
  final String todayAttendanceDetail;
  final int remainingDebtTomans;

  ChildProfileModel({
    required this.studentId,
    required this.fullName,
    required this.avatarUrl,
    required this.levelTitle,
    required this.makeupCreditsCount,
    required this.attendanceRatePercent,
    this.todayAttendanceStatus = 'حاضر در آکادمی',
    this.todayAttendanceDetail = 'ثبت ورود از گیت تردد هوشمند',
    this.remainingDebtTomans = 0,
  });

  factory ChildProfileModel.fromJson(Map<String, dynamic> json) {
    final courses = (json['activeCourses'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];
    final firstCourse = courses.isNotEmpty ? courses.first : 'دوره آموزشی فعال';

    return ChildProfileModel(
      studentId: json['studentId']?.toString() ?? json['id']?.toString() ?? '',
      fullName: json['studentName'] as String? ??
          json['fullName'] as String? ??
          'هنرجو',
      avatarUrl: json['avatarUrl'] as String? ?? '',
      levelTitle: json['levelTitle'] as String? ?? firstCourse,
      makeupCreditsCount: (json['makeupCreditsCount'] as num?)?.toInt() ?? 1,
      attendanceRatePercent:
          (json['attendancePercentage'] as num?)?.toInt() ??
              (json['attendanceRatePercent'] as num?)?.toInt() ??
              95,
      todayAttendanceStatus: json['todaySchedule'] != null &&
              json['todaySchedule'].toString().contains('بدون کلاس')
          ? 'بدون کلاس برای امروز'
          : (json['todayAttendanceStatus'] as String? ?? 'حاضر در آکادمی'),
      todayAttendanceDetail: json['todaySchedule'] as String? ??
          json['todayAttendanceDetail'] as String? ??
          'ورود با کارت هوشمند',
      remainingDebtTomans:
          (json['remainingDebtTomans'] as num?)?.toInt() ?? 0,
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

  factory ChildCourseScheduleModel.fromJson(Map<String, dynamic> json) {
    return ChildCourseScheduleModel(
      courseId: json['id']?.toString() ?? json['courseId']?.toString() ?? '',
      title: json['title'] as String? ?? 'کلاس آکادمی',
      teacherName: json['teacherName'] as String? ?? 'استاد دوره',
      weeklyTime: json['startDateJalali'] != null
          ? 'شروع: ${json['startDateJalali']} • ${json['durationHours'] ?? 36} ساعت'
          : 'روزهای زوج • ۱۶:۰۰ الی ۱۸:۰۰',
      roomName: json['roomName'] as String? ?? 'آتلیه تخصصی هنر',
      nextSessionNumber: (json['sessionsCount'] as num?)?.toInt() ?? 1,
      nextSessionDate: json['startDateJalali'] as String? ?? 'جلسه بعد',
    );
  }
}

class ParentRepository {
  final ApiClient _apiClient;

  ParentRepository(this._apiClient);

  static final List<ChildProfileModel> defaultChildren = [
    ChildProfileModel(
      studentId: 'child-1',
      fullName: 'آوا کاظمی',
      avatarUrl: '',
      levelTitle: 'طراحی کاراکتر پیشرفته',
      makeupCreditsCount: 2,
      attendanceRatePercent: 95,
      todayAttendanceStatus: 'حاضر در آکادمی',
      todayAttendanceDetail: 'ورود با کارت هوشمند: ساعت ۱۵:۴۵ (آتلیه هنر ۲)',
    ),
    ChildProfileModel(
      studentId: 'child-2',
      fullName: 'امیرعلی کاظمی',
      avatarUrl: '',
      levelTitle: 'مبانی نقاشی دیجیتال',
      makeupCreditsCount: 0,
      attendanceRatePercent: 100,
      todayAttendanceStatus: 'بدون کلاس برای امروز',
      todayAttendanceDetail: 'جلسه بعدی: سه‌شنبه ساعت ۱۷:۰۰',
    ),
  ];

  static final List<ChildCourseScheduleModel> defaultSchedule = [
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
  ];

  Future<Result<List<ChildProfileModel>>> getFamilyChildren({
    String? guardianId,
  }) async {
    try {
      final gid = guardianId ?? '00000000-0000-0000-0000-000000000001';
      final result = await _apiClient.get<List<ChildProfileModel>>(
        ApiEndpoints.parentDashboard(gid),
        fromJson: (json) {
          if (json is Map<String, dynamic> && json['children'] is List) {
            return (json['children'] as List)
                .map((e) =>
                    ChildProfileModel.fromJson(e as Map<String, dynamic>))
                .toList();
          }
          return [];
        },
      );

      if (result.isSuccess && result.value.isNotEmpty) {
        return result;
      }

      // Fallback به اندپوینت /students
      final studentsResult = await _apiClient.get<List<ChildProfileModel>>(
        '/api/v1/people/students',
        fromJson: (json) {
          if (json is List) {
            return json
                .map((e) =>
                    ChildProfileModel.fromJson(e as Map<String, dynamic>))
                .toList();
          }
          return [];
        },
      );

      if (studentsResult.isSuccess && studentsResult.value.isNotEmpty) {
        return studentsResult;
      }
    } catch (_) {
      // حالت آفلاین / تست
    }

    return Result.success(defaultChildren);
  }

  Future<Result<List<ChildCourseScheduleModel>>> getChildSchedule(
      String studentId) async {
    try {
      final result = await _apiClient.get<List<ChildCourseScheduleModel>>(
        ApiEndpoints.classes,
        fromJson: (json) {
          if (json is List) {
            return json
                .map((e) => ChildCourseScheduleModel.fromJson(
                    e as Map<String, dynamic>))
                .toList();
          }
          return [];
        },
      );

      if (result.isSuccess && result.value.isNotEmpty) {
        return result;
      }
    } catch (_) {
      // حالت آفلاین / تست
    }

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

    return Result.success(defaultSchedule);
  }
}

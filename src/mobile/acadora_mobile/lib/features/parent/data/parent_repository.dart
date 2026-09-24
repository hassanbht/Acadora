import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import '../../staff/data/staff_repository.dart';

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
      attendanceRatePercent: (json['attendancePercentage'] as num?)?.toInt() ??
          (json['attendanceRatePercent'] as num?)?.toInt() ??
          95,
      todayAttendanceStatus: json['todaySchedule'] != null &&
              json['todaySchedule'].toString().contains('بدون کلاس')
          ? 'بدون کلاس برای امروز'
          : (json['todayAttendanceStatus'] as String? ?? 'حاضر در آکادمی'),
      todayAttendanceDetail: json['todaySchedule'] as String? ??
          json['todayAttendanceDetail'] as String? ??
          'ورود با کارت هوشمند',
      remainingDebtTomans: (json['remainingDebtTomans'] as num?)?.toInt() ?? 0,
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
      roomName: json['roomName'] as String? ?? 'اتاق تخصصی هنر',
      nextSessionNumber: (json['sessionsCount'] as num?)?.toInt() ?? 1,
      nextSessionDate: json['startDateJalali'] as String? ?? 'جلسه بعد',
    );
  }
}

class ParentRepository {
  final ApiClient _apiClient;

  ParentRepository(this._apiClient);

  static final List<ChildProfileModel> defaultChildren = const [];

  static final List<ChildCourseScheduleModel> defaultSchedule = const [];

  static final List<ChildProfileModel> _mockChildren = [];
  static final Map<String, List<ChildCourseScheduleModel>> _mockSchedules = {};

  static void resetForTesting() {
    _mockChildren.clear();
    _mockSchedules.clear();
  }

  static void seedForTesting({
    List<ChildProfileModel>? children,
    Map<String, List<ChildCourseScheduleModel>>? schedules,
  }) {
    resetForTesting();
    if (children != null) _mockChildren.addAll(children);
    if (schedules != null) _mockSchedules.addAll(schedules);
  }

  Future<Result<List<ChildProfileModel>>> getFamilyChildren({
    String? guardianId,
    String? phoneNumber,
    String? nationalCode,
    String? fullName,
  }) async {
    if (_mockChildren.isNotEmpty) {
      return Result.success(List.from(_mockChildren));
    }

    // ۱. بررسی پاسخ آنلاین سرور /api/v1/b2c/parents/$guardianId/dashboard
    if (guardianId != null && guardianId.isNotEmpty && guardianId.length == 36) {
      try {
        final result = await _apiClient.get<List<ChildProfileModel>>(
          ApiEndpoints.parentDashboard(guardianId),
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
      } catch (_) {}
    }

    // ۲. اتصال هوشمند بر اساس پرونده‌های ثبت‌نامی آموزشگاه (StaffRepository)
    final registeredForms = StaffRepository.instance.registeredForms;
    final cleanPhone = phoneNumber != null ? JalaliUtils.toEnglishDigits(phoneNumber.trim()) : '';
    final cleanNatCode = nationalCode != null ? JalaliUtils.toEnglishDigits(nationalCode.trim()) : '';
    final cleanFullName = fullName?.trim().toLowerCase() ?? '';
    final cleanGuardianId = guardianId?.trim() ?? '';

    final matchedForms = registeredForms.where((f) {
      final fParentNat = JalaliUtils.toEnglishDigits(f.parentNationalCode.trim());
      final fStudentNat = JalaliUtils.toEnglishDigits(f.studentNationalCode.trim());
      final fMobile = JalaliUtils.toEnglishDigits(f.mobilePhone.trim());
      final fParentMobile = JalaliUtils.toEnglishDigits(f.parentMobilePhone.trim());
      final fParentName = f.parentName.trim().toLowerCase();
      final fFatherName = f.fatherName.trim().toLowerCase();

      final matchesNatCode = cleanNatCode.isNotEmpty &&
          (fParentNat == cleanNatCode || fStudentNat == cleanNatCode);
      final matchesPhone = cleanPhone.isNotEmpty &&
          (fMobile == cleanPhone || fParentMobile == cleanPhone);
      final matchesName = cleanFullName.isNotEmpty &&
          (fParentName.contains(cleanFullName) ||
              cleanFullName.contains(fParentName) ||
              fFatherName.contains(cleanFullName));
      final matchesId = cleanGuardianId.isNotEmpty &&
          (f.id == cleanGuardianId ||
              fParentNat == cleanGuardianId ||
              fStudentNat == cleanGuardianId);

      return matchesNatCode || matchesPhone || matchesName || matchesId;
    }).toList();

    if (matchedForms.isNotEmpty) {
      final List<ChildProfileModel> children = [];
      for (final form in matchedForms) {
        children.add(
          ChildProfileModel(
            studentId: form.id,
            fullName: form.studentFullName,
            avatarUrl: '',
            levelTitle: form.courseTitle,
            makeupCreditsCount: 1,
            attendanceRatePercent: 100,
            todayAttendanceStatus: 'حاضر در آموزشگاه',
            todayAttendanceDetail:
                '${form.courseTitle} • ${form.scheduleDays} ${form.scheduleHours}',
            remainingDebtTomans:
                form.paymentMethod != 'pos' && !form.isPaymentApproved
                    ? form.finalPayableTomans
                    : 0,
          ),
        );

        _mockSchedules[form.id] = [
          ChildCourseScheduleModel(
            courseId: form.classId,
            title: form.courseTitle,
            teacherName: form.teacherName,
            weeklyTime: '${form.scheduleDays} • ${form.scheduleHours}',
            roomName: 'کارگاه هنری سیب',
            nextSessionNumber: 1,
            nextSessionDate: 'جلسه بعد',
          ),
        ];
      }

      return Result.success(children);
    }

    return Result.success(const <ChildProfileModel>[]);
  }

  Future<Result<List<ChildCourseScheduleModel>>> getChildSchedule(
      String studentId) async {
    if (_mockSchedules.containsKey(studentId)) {
      return Result.success(List.from(_mockSchedules[studentId]!));
    }

    final matched = StaffRepository.instance.registeredForms
        .where((f) =>
            f.id == studentId ||
            f.studentNationalCode == studentId ||
            f.studentFullName == studentId)
        .toList();
    if (matched.isNotEmpty) {
      final list = matched
          .map((form) => ChildCourseScheduleModel(
                courseId: form.classId,
                title: form.courseTitle,
                teacherName: form.teacherName,
                weeklyTime: '${form.scheduleDays} • ${form.scheduleHours}',
                roomName: 'کارگاه هنری سیب',
                nextSessionNumber: 1,
                nextSessionDate: 'جلسه بعد',
              ))
          .toList();
      return Result.success(list);
    }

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

      if (result.isSuccess) {
        return result;
      }
    } catch (_) {
      // حالت آفلاین / بدون اتصال
    }

    return Result.success(const <ChildCourseScheduleModel>[]);
  }
}

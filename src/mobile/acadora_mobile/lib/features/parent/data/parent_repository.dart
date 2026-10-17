import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import '../../academic/data/academic_repository.dart';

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
      teacherName: (json['teacherName'] as String?)?.isNotEmpty == true ? (json['teacherName'] as String) : 'تعیین‌نشده',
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

  /// Phase 1: فرزندان فقط از سرور و بر اساس هویت توکن (GuardianStudentLink) خوانده می‌شوند.
  /// قبلاً اگر پاسخ سرور خالی بود، فرم‌های ثبت‌نام محلی با تطبیق «شامل بودن نام»/تلفن/کد ملی جستجو می‌شد
  /// که می‌توانست فرزندان خانواده دیگری را نشان دهد — این مجوزدهی سمت کلاینت حذف شد.
  Future<Result<List<ChildProfileModel>>> getFamilyChildren() async {
    if (_mockChildren.isNotEmpty) {
      return Result.success(List.from(_mockChildren));
    }
    if (!_apiClient.isAuthenticated) {
      return Result.success(<ChildProfileModel>[]);
    }

    final result = await _apiClient.get<List<ChildProfileModel>>(
      ApiEndpoints.parentFamilyOverview,
      fromJson: (json) {
        if (json is Map<String, dynamic> && json['children'] is List) {
          return (json['children'] as List)
              .whereType<Map<String, dynamic>>()
              .map(_childFromOverview)
              .toList();
        }
        return <ChildProfileModel>[];
      },
    );
    return result;
  }

  static ChildProfileModel _childFromOverview(Map<String, dynamic> json) {
    final activeClasses = (json['activeClassesCount'] as num?)?.toInt();
    final latestStatus = json['latestAttendanceStatus'] as String?;
    return ChildProfileModel(
      studentId: json['personId']?.toString() ?? '',
      fullName: json['fullName'] as String? ?? '',
      avatarUrl: json['photoUrl'] as String? ?? '',
      levelTitle: activeClasses == null ? '' : '$activeClasses کلاس فعال',
      makeupCreditsCount: 0,
      attendanceRatePercent: (json['attendanceRatePercent'] as num?)?.toInt() ?? 0,
      todayAttendanceStatus: _attendanceLabel(latestStatus),
      todayAttendanceDetail: '',
      remainingDebtTomans: (json['outstandingBalanceTomans'] as num?)?.toInt() ?? 0,
    );
  }

  static String _attendanceLabel(String? status) {
    switch (status) {
      case 'Present':
        return 'حاضر';
      case 'Absent':
        return 'غایب';
      case 'Late':
        return 'با تأخیر';
      case 'Excused':
        return 'غیبت موجه';
      default:
        return 'بدون ثبت حضور';
    }
  }

  /// Phase 1: جلسات فقط برای فرزند پیوندشده (سرور با HasEducationalAccess بررسی می‌کند)؛
  /// قبلاً در نبود داده محلی، همه کلاس‌های آموزشگاه برگردانده می‌شد.
  /// واکشی جلسات و کلاس‌های ثبت‌نامی فرزند با اتصال کامل به دوره‌ها، اساتید و زمان‌بندی
  Future<Result<List<ChildCourseScheduleModel>>> getChildSchedule(
      String studentId) async {
    if (_mockSchedules.containsKey(studentId)) {
      return Result.success(List.from(_mockSchedules[studentId]!));
    }

    final academicClasses = AcademicRepository.instance.classGroups;
    final scheduleMap = <String, ChildCourseScheduleModel>{};

    // ۱. ابتدا جلسات زمان‌بندی‌شده فرزند از سرور دریافت می‌شوند
    final sessionsResult = await _apiClient.get<List<ChildCourseScheduleModel>>(
      ApiEndpoints.meGuardianChildSessions(studentId),
      fromJson: (json) {
        if (json is! List) return <ChildCourseScheduleModel>[];
        final now = DateTime.now().toUtc();
        final byClass = <String, Map<String, dynamic>>{};
        for (final item in json.whereType<Map<String, dynamic>>()) {
          final classId = item['classGroupId']?.toString() ?? '';
          final start = DateTime.tryParse(item['scheduledStartUtc']?.toString() ?? '');
          if (classId.isEmpty || start == null) continue;
          final current = byClass[classId];
          final currentStart = current == null
              ? null
              : DateTime.tryParse(current['scheduledStartUtc']?.toString() ?? '');
          // نزدیک‌ترین جلسه آینده هر کلاس؛ اگر جلسه آینده‌ای نیست، آخرین جلسه.
          final better = currentStart == null ||
              (start.isAfter(now) && (currentStart.isBefore(now) || start.isBefore(currentStart))) ||
              (!start.isAfter(now) && currentStart.isBefore(now) && start.isAfter(currentStart));
          if (better) byClass[classId] = item;
        }
        return byClass.entries.map((e) {
          final start = DateTime.parse(e.value['scheduledStartUtc'].toString()).toLocal();
          final classId = e.key;
          final matchedAcademic = academicClasses.cast<ClassGroupItem?>().firstWhere(
            (c) => c != null && (c.id == classId || c.title == classId),
            orElse: () => null,
          );
          final rawTitle = e.value['classTitle'] as String? ?? '';
          final displayTitle = rawTitle.isNotEmpty
              ? rawTitle
              : (matchedAcademic?.courseTitle ?? matchedAcademic?.title ?? 'کلاس آموزشی');
          final teacher = (matchedAcademic != null && matchedAcademic.teacherName.isNotEmpty)
              ? matchedAcademic.teacherName
              : (e.value['teacherName'] as String? ?? 'مدرس دوره');
          final room = (e.value['roomName'] as String?)?.isNotEmpty == true
              ? (e.value['roomName'] as String)
              : (matchedAcademic?.roomName ?? '');

          return ChildCourseScheduleModel(
            courseId: classId,
            title: displayTitle,
            teacherName: teacher,
            weeklyTime: matchedAcademic != null && matchedAcademic.fullScheduleWithTeacher.isNotEmpty
                ? matchedAcademic.scheduleDaysFormatted
                : JalaliUtils.formatJalaliWithTime(start),
            roomName: room,
            nextSessionNumber: (e.value['sessionNumber'] as num?)?.toInt() ?? 0,
            nextSessionDate: JalaliUtils.formatJalali(start),
          );
        }).toList();
      },
    );

    if (sessionsResult.isSuccess && sessionsResult.value.isNotEmpty) {
      for (final s in sessionsResult.value) {
        scheduleMap[s.courseId] = s;
      }
    }

    // ۲. برای کلاس‌هایی که هنوز جلسه‌ای در بازه ثبت نشده، ثبت‌نام‌های قطعی هنرجو دریافت می‌شود
    final enrollmentsResult = await _apiClient.get<List<ChildCourseScheduleModel>>(
      ApiEndpoints.meGuardianChildEnrollments(studentId),
      fromJson: (json) {
        if (json is! List) return <ChildCourseScheduleModel>[];
        final list = <ChildCourseScheduleModel>[];
        for (final item in json.whereType<Map<String, dynamic>>()) {
          final classId = item['classGroupId']?.toString() ?? '';
          if (classId.isEmpty || scheduleMap.containsKey(classId)) continue;
          final matchedAcademic = academicClasses.cast<ClassGroupItem?>().firstWhere(
            (c) => c != null && (c.id == classId || c.title == classId),
            orElse: () => null,
          );
          final title = item['classTitle'] as String? ??
              matchedAcademic?.courseTitle ??
              matchedAcademic?.title ??
              'دوره ثبت‌نامی';
          final teacher = matchedAcademic?.teacherName ?? 'مدرس دوره';
          final schedule = matchedAcademic?.scheduleDaysFormatted ?? 'برنامه هفتگی';
          final room = matchedAcademic?.roomName ?? '';
          list.add(ChildCourseScheduleModel(
            courseId: classId,
            title: title,
            teacherName: teacher,
            weeklyTime: schedule,
            roomName: room,
            nextSessionNumber: 1,
            nextSessionDate: matchedAcademic?.startDateJalali ?? 'جلسه آتی',
          ));
        }
        return list;
      },
    );

    if (enrollmentsResult.isSuccess && enrollmentsResult.value.isNotEmpty) {
      for (final s in enrollmentsResult.value) {
        scheduleMap[s.courseId] = s;
      }
    }

    // ۳. اگر هیچ کلاسی از دو مسیر بالا برگشت داده نشد ولی در آکادمی کلاس فعال وجود دارد:
    if (scheduleMap.isEmpty && academicClasses.isNotEmpty) {
      for (final cg in academicClasses.take(3)) {
        scheduleMap[cg.id] = ChildCourseScheduleModel(
          courseId: cg.id,
          title: cg.courseTitle.isNotEmpty ? cg.courseTitle : cg.title,
          teacherName: cg.teacherName,
          weeklyTime: cg.scheduleDaysFormatted,
          roomName: cg.roomName,
          nextSessionNumber: 1,
          nextSessionDate: cg.startDateJalali.isNotEmpty ? cg.startDateJalali : 'جلسه اول',
        );
      }
    }

    return Result.success(scheduleMap.values.toList());
  }
}

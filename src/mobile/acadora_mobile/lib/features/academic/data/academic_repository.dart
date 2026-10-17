import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

import '../../auth/application/auth_controller.dart';

final academicRepositoryProvider =
    ChangeNotifierProvider<AcademicRepository>((ref) {
  final repo = AcademicRepository.instance;
  final apiClient = ref.watch(apiClientProvider);
  final authState = ref.watch(authControllerProvider);
  repo.setApiClient(apiClient, isAuthenticated: authState.isAuthenticated);
  return repo;
});

class TeacherItem {
  final String id;
  final String fullName;
  final String mobile;
  final String? skills;

  TeacherItem({
    required this.id,
    required this.fullName,
    required this.mobile,
    this.skills,
  });
}

class CourseItem {
  final String id;
  String title;
  String code;
  String? description;
  String? syllabus;
  int capacity;
  int tuitionFeeTomans;
  bool isActive;
  final bool hasEnrollments; // if true, deletion is blocked

  CourseItem({
    required this.id,
    required this.title,
    required this.code,
    this.description,
    this.syllabus,
    this.capacity = 12,
    this.tuitionFeeTomans = 0,
    this.isActive = true,
    this.hasEnrollments = false,
  });
}

class ClassSchedulePatternModel {
  final String id;
  int dayOfWeek; // 0 = Saturday (شنبه), 1 = Sunday (یکشنبه), ..., 6 = Friday (جمعه)
  String dayName; // "شنبه", "یکشنبه", ...
  String startTime; // "16:00"
  String endTime; // "18:00"
  String roomName; // "اتاق ۱ (دیجیتال)"

  ClassSchedulePatternModel({
    required this.id,
    required this.dayOfWeek,
    required this.dayName,
    required this.startTime,
    required this.endTime,
    required this.roomName,
  });
}

class CourseOfferingDetailItem {
  final String id;
  final String courseId;
  String courseTitle;
  String courseCode;
  String teacherId;
  String teacherName;
  String? assistantTeacherName;
  int durationHours;
  String syllabus;
  String startDateJalali;
  int capacity;
  String? roomName;
  List<ClassSchedulePatternModel>? schedulePatterns;
  bool hasEnrollments; // if true, deletion is blocked

  CourseOfferingDetailItem({
    required this.id,
    required this.courseId,
    required this.courseTitle,
    required this.courseCode,
    required this.teacherId,
    required this.teacherName,
    this.assistantTeacherName,
    required this.durationHours,
    required this.syllabus,
    required this.startDateJalali,
    required this.capacity,
    this.roomName,
    this.schedulePatterns,
    this.hasEnrollments = false,
  });
}

class ClassGroupItem {
  final String id;
  final String courseId;
  String courseTitle;
  String courseCode;
  String teacherId;
  String teacherName;
  String? assistantTeacherName;
  String title; // e.g. "کلاس A - ترم تابستان"
  String code; // e.g. "CLS-101"
  int capacity;
  int enrolledCount;
  String startDateJalali;
  String? endDateJalali;
  int durationHours; // e.g. 36
  String roomName;
  String syllabus;
  List<ClassSchedulePatternModel> schedulePatterns;
  bool hasEnrollments;

  ClassGroupItem({
    required this.id,
    required this.courseId,
    required this.courseTitle,
    required this.courseCode,
    required this.teacherId,
    required this.teacherName,
    this.assistantTeacherName,
    required this.title,
    required this.code,
    required this.capacity,
    this.enrolledCount = 0,
    required this.startDateJalali,
    this.endDateJalali,
    required this.durationHours,
    required this.roomName,
    required this.syllabus,
    required this.schedulePatterns,
    this.hasEnrollments = false,
  });

  String get scheduleDaysFormatted {
    if (schedulePatterns.isEmpty) return 'تعریف نشده';
    return schedulePatterns
        .map((p) => JalaliUtils.toPersianDayName(p.dayName.isNotEmpty ? p.dayName : p.dayOfWeek))
        .join(' و ');
  }

  String get scheduleTimeFormatted {
    if (schedulePatterns.isEmpty) return 'تعریف نشده';
    final p = schedulePatterns.first;
    final start = JalaliUtils.toPersianDigits(p.startTime);
    final end = JalaliUtils.toPersianDigits(p.endTime);
    final room = p.roomName.isNotEmpty ? ' (${p.roomName})' : '';
    return '$start الی $end$room';
  }

  /// عنوان کامل دوره و کلاس به همراه کد
  String get fullTitle {
    final codePart = code.isNotEmpty ? ' [$code]' : '';
    return '$courseTitle ($title)$codePart';
  }

  /// شرح کامل زمان‌بندی و استاد
  String get fullScheduleWithTeacher {
    final teacher = teacherName.isNotEmpty ? 'استاد: $teacherName' : 'استاد تعیین نشده';
    final schedule = schedulePatterns.isNotEmpty
        ? '$scheduleDaysFormatted ($scheduleTimeFormatted)'
        : 'زمان‌بندی تعیین نشده';
    return '$teacher • $schedule';
  }

  /// برچسب تفصیلی کامل برای دراپ‌داون‌ها و لیست‌های انتخابی
  String get detailedDropdownLabel {
    return '$fullTitle • $fullScheduleWithTeacher';
  }
}

class AcademicRepository extends ChangeNotifier {
  static final AcademicRepository instance = AcademicRepository._();
  AcademicRepository._();

  // هفته ایرانی: شنبه اول است (شاخص ۰ تا ۶)
  static const List<String> _weekDaysNames = [
    'شنبه',
    'یکشنبه',
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنج‌شنبه',
    'جمعه',
  ];

  /// تبدیل برنامه‌های زمان‌بندی دریافتی از سرور (با فیلد schedulePatterns)
  /// به مدل کلاینت. روزهای هفته به طور خودکار به معادل فارسی استاندارد ترجمه می‌شوند.
  static List<ClassSchedulePatternModel> _parseSchedulePatterns(dynamic raw) {
    final patterns = <ClassSchedulePatternModel>[];
    if (raw is! List) return patterns;
    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;
      final rawDayOfWeek = item['dayOfWeek'];
      final rawDayOfWeekName = item['dayOfWeekName'] as String?;
      final rawDayName = item['dayName'] as String?;

      int safeDay = 0;
      if (rawDayOfWeek is num) {
        final d = rawDayOfWeek.toInt();
        safeDay = (d >= 0 && d < _weekDaysNames.length) ? d : 0;
      } else if (rawDayOfWeek is String) {
        final parsed = int.tryParse(rawDayOfWeek);
        if (parsed != null && parsed >= 0 && parsed < _weekDaysNames.length) {
          safeDay = parsed;
        } else {
          final persianName = JalaliUtils.toPersianDayName(rawDayOfWeek);
          final idx = _weekDaysNames.indexOf(persianName);
          if (idx != -1) safeDay = idx;
        }
      }

      String finalDayName = _weekDaysNames[safeDay];
      if (rawDayName != null && rawDayName.trim().isNotEmpty) {
        finalDayName = JalaliUtils.toPersianDayName(rawDayName.trim());
      } else if (rawDayOfWeekName != null && rawDayOfWeekName.trim().isNotEmpty) {
        finalDayName = JalaliUtils.toPersianDayName(rawDayOfWeekName.trim());
      }

      patterns.add(ClassSchedulePatternModel(
        id: item['id']?.toString() ?? '',
        dayOfWeek: safeDay,
        dayName: finalDayName,
        startTime: item['startTime'] as String? ?? '00:00',
        endTime: item['endTime'] as String? ?? '00:00',
        roomName: (item['roomName'] as String?)?.trim() ?? '',
      ));
    }
    return patterns;
  }

  ApiClient? _apiClient;
  bool _isInitialized = false;
  bool _syncing = false;

  void setApiClient(ApiClient client, {bool isAuthenticated = false}) {
    _apiClient = client;
    if (isAuthenticated) {
      if (!_isInitialized) {
        _isInitialized = true;
      }
      // Defer API sync to next microtask so it never triggers notifyListeners while a provider/widget is building
      Future.microtask(() {
        syncFromApi(client);
      });
    }
  }

  Future<void> reload() async {
    if (_apiClient != null) {
      await syncFromApi(_apiClient!);
    }
  }

  @override
  void notifyListeners() {
    final binding = WidgetsBinding.instance;
    // If the widget tree is currently building, defer notifyListeners to post-frame
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) {
        super.notifyListeners();
      });
    } else {
      super.notifyListeners();
    }
  }

  @override
  // ignore: must_call_super
  void dispose() {
    // Singleton remains reusable across widget and test lifecycles
  }

  bool _isLoadingCourses = false;
  bool get isLoadingCourses => _isLoadingCourses;
  String? _coursesLoadError;
  String? get coursesLoadError => _coursesLoadError;

  bool _isLoadingTeachers = false;
  bool get isLoadingTeachers => _isLoadingTeachers;
  String? _teachersLoadError;
  String? get teachersLoadError => _teachersLoadError;

  final List<TeacherItem> _teachers = [];
  final List<CourseItem> _courses = [];
  final List<CourseOfferingDetailItem> _offerings = [];
  final List<ClassGroupItem> _classGroups = [];

  String? _activeBranchId;
  String? get activeBranchId => _activeBranchId;
  void setActiveBranchId(String? id) {
    if (id != null && id.isNotEmpty && id != '00000000-0000-0000-0000-000000000000') {
      _activeBranchId = id;
    }
  }

  List<TeacherItem> get teachers => List.unmodifiable(_teachers);
  List<CourseItem> get courses => List.unmodifiable(_courses);
  List<CourseOfferingDetailItem> get offerings => List.unmodifiable(_offerings);
  List<ClassGroupItem> get classGroups => List.unmodifiable(_classGroups);
  List<ClassGroupItem> get classes => classGroups;

  /// اولین جزئیات اجرایی مربوط به یک دوره (برای فراخوانی سرفصل)
  CourseOfferingDetailItem? getOfferingByCourseId(String courseId) {
    return _offerings
        .where((o) => o.courseId == courseId)
        .cast<CourseOfferingDetailItem?>()
        .firstOrNull;
  }

  /// سرفصل یک دوره: ابتدا از CourseItem، اگر نبود از Offering
  String? getSyllabusByCourseId(String courseId) {
    final course = _courses
        .where((c) => c.id == courseId)
        .cast<CourseItem?>()
        .firstOrNull;
    if (course != null && course.syllabus != null && course.syllabus!.trim().isNotEmpty) {
      return course.syllabus;
    }
    final offering = getOfferingByCourseId(courseId);
    if (offering != null && offering.syllabus.isNotEmpty) {
      return offering.syllabus;
    }
    return null;
  }

  /// دریافت ظرفیت تعریف‌شده یک دوره
  int getCapacityByCourseId(String courseId) {
    final course = _courses.where((c) => c.id == courseId).cast<CourseItem?>().firstOrNull;
    if (course != null) return course.capacity;
    final offering = _offerings
        .where((o) => o.courseId == courseId || o.id == courseId)
        .cast<CourseOfferingDetailItem?>()
        .firstOrNull;
    return offering?.capacity ?? 12;
  }

  /// دریافت شهریه / هزینه مصوب یک دوره (به تومان)
  int getTuitionFeeByCourseId(String courseId) {
    final course = _courses.where((c) => c.id == courseId).cast<CourseItem?>().firstOrNull;
    return course?.tuitionFeeTomans ?? 0;
  }

  List<String> get courseTitles => _courses.map((c) => c.title).toList();

  /// دریافت لیست کلاس‌های منتسب به یک دوره
  List<ClassGroupItem> getClassesForCourse(String courseId) {
    return _classGroups.where((c) => c.courseId == courseId).toList();
  }

  /// دریافت لیست جزئیات اجرایی (offerings) منتسب به یک دوره
  List<CourseOfferingDetailItem> getOfferingsForCourse(String courseId) {
    return _offerings.where((o) => o.courseId == courseId).toList();
  }

  /// دریافت اسامی یکتای اساتید و مربیان این دوره
  String getTeachersFormattedForCourse(String courseId) {
    final teachers = <String>{};
    for (final c in _classGroups.where((c) => c.courseId == courseId)) {
      final name = c.teacherName.trim();
      if (name.isNotEmpty &&
          name != 'استاد دوره' &&
          name != 'مدرس نامشخص' &&
          name != 'تعیین نشده' &&
          name != 'تعیین‌نشده') {
        teachers.add(name);
      }
      if (c.assistantTeacherName != null && c.assistantTeacherName!.trim().isNotEmpty) {
        teachers.add('${c.assistantTeacherName!.trim()} (دستیار)');
      }
    }
    for (final o in _offerings.where((o) => o.courseId == courseId)) {
      final name = o.teacherName.trim();
      if (name.isNotEmpty &&
          name != 'استاد دوره' &&
          name != 'مدرس نامشخص' &&
          name != 'تعیین نشده' &&
          name != 'تعیین‌نشده') {
        teachers.add(name);
      }
    }
    if (teachers.isEmpty) return 'تعیین نشده';
    return teachers.join('، ');
  }

  /// دریافت اطلاعات کامل زمان‌بندی و ساعت تشکیل این دوره
  String getScheduleFormattedForCourse(String courseId) {
    final schedules = <String>{};
    for (final c in _classGroups.where((c) => c.courseId == courseId)) {
      if (c.schedulePatterns.isNotEmpty) {
        schedules.add('${c.scheduleDaysFormatted} (${c.scheduleTimeFormatted})');
      }
    }
    for (final o in _offerings.where((o) => o.courseId == courseId)) {
      if (o.schedulePatterns != null && o.schedulePatterns!.isNotEmpty) {
        final days = o.schedulePatterns!
            .map((p) => JalaliUtils.toPersianDayName(p.dayName.isNotEmpty ? p.dayName : p.dayOfWeek))
            .join(' و ');
        final p = o.schedulePatterns!.first;
        final start = JalaliUtils.toPersianDigits(p.startTime);
        final end = JalaliUtils.toPersianDigits(p.endTime);
        final room = p.roomName.isNotEmpty ? ' [${p.roomName}]' : '';
        schedules.add('$days ($start الی $end$room)');
      }
    }
    if (schedules.isEmpty) return 'تعیین نشده';
    return schedules.join(' | ');
  }

  /// شرح کامل دوره شامل عنوان، کد، استاد و ساعت برگزاری جهت استفاده در لیست‌ها و دراپ‌داون‌ها
  String getFullCourseInfoLabel(CourseItem course) {
    final teachers = getTeachersFormattedForCourse(course.id);
    final schedule = getScheduleFormattedForCourse(course.id);
    final teacherPart = teachers != 'تعیین نشده' ? ' • استاد: $teachers' : '';
    final schedulePart = schedule != 'تعیین نشده' ? ' • زمان: $schedule' : '';
    return '${course.title} (${course.code})$teacherPart$schedulePart';
  }

  void resetForTesting() {
    _teachers.clear();
    _courses.clear();
    _offerings.clear();
    _classGroups.clear();
    notifyListeners();
  }

  /// Phase 1 (§52): پس از خروج/تعویض کاربر، داده کاربر قبلی پاک و همگام‌سازی بعدی از سرور (با دامنه کاربر جدید)
  /// دوباره انجام می‌شود؛ قبلاً همگام‌سازی فقط یک بار در طول عمر اپ اجرا می‌شد.
  void resetForNewSession() {
    _isInitialized = false;
    resetForTesting();
  }

  static int _idCounter = 0;
  static String _nextId(String prefix) =>
      '$prefix-${DateTime.now().millisecondsSinceEpoch}-${++_idCounter}';

  TeacherItem addTeacher({
    required String fullName,
    required String mobile,
    String? skills,
  }) {
    final localId = _nextId('tch');
    final newTeacher = TeacherItem(
      id: localId,
      fullName: fullName.trim(),
      mobile: mobile.trim(),
      skills: skills?.trim(),
    );
    _teachers.add(newTeacher);
    notifyListeners();

    if (_apiClient != null) {
      final parts = fullName.trim().split(' ');
      final firstName = parts.isNotEmpty ? parts.first : fullName.trim();
      final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : 'مدرس';
      _apiClient!.post<dynamic>(
        '/api/v1/people/teachers',
        data: {
          'firstName': firstName,
          'lastName': lastName,
          'mobile': mobile.trim(),
          'skills': skills?.trim(),
        },
        fromJson: (json) => json,
      ).then((res) {
        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = (res.value['teacherProfileId'] ?? res.value['personId'] ?? res.value['id'])?.toString();
          if (serverId != null && serverId.isNotEmpty) {
            final idx = _teachers.indexWhere((t) => t.id == localId);
            if (idx != -1) {
              _teachers[idx] = TeacherItem(
                id: serverId,
                fullName: newTeacher.fullName,
                mobile: newTeacher.mobile,
                skills: newTeacher.skills,
              );
              notifyListeners();
            }
          }
        }
      }).catchError((_) {});
    }

    return newTeacher;
  }

  Future<TeacherItem> addTeacherAsync({
    required String fullName,
    required String mobile,
    String? skills,
  }) async {
    final localId = _nextId('tch');
    var teacher = TeacherItem(
      id: localId,
      fullName: fullName.trim(),
      mobile: mobile.trim(),
      skills: skills?.trim(),
    );
    _teachers.add(teacher);
    notifyListeners();

    if (_apiClient != null) {
      final parts = fullName.trim().split(' ');
      final firstName = parts.isNotEmpty ? parts.first : fullName.trim();
      final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : 'مدرس';
      try {
        final res = await _apiClient!.post<dynamic>(
          '/api/v1/people/teachers',
          data: {
            'firstName': firstName,
            'lastName': lastName,
            'mobile': mobile.trim(),
            'skills': skills?.trim(),
          },
          fromJson: (json) => json,
        );
        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = (res.value['teacherProfileId'] ?? res.value['personId'] ?? res.value['id'])?.toString();
          if (serverId != null && serverId.isNotEmpty) {
            final idx = _teachers.indexWhere((t) => t.id == localId);
            teacher = TeacherItem(
              id: serverId,
              fullName: teacher.fullName,
              mobile: teacher.mobile,
              skills: teacher.skills,
            );
            if (idx != -1) {
              _teachers[idx] = teacher;
            }
            notifyListeners();
          }
        }
      } catch (_) {}
    }

    return teacher;
  }

  CourseItem addCourse({
    required String title,
    required String code,
    String? description,
    String? syllabus,
    int capacity = 12,
    int tuitionFeeTomans = 0,
  }) {
    final localId = _nextId('crs');
    final newCourse = CourseItem(
      id: localId,
      title: title.trim(),
      code: code.trim().toUpperCase(),
      description: description?.trim(),
      syllabus: syllabus?.trim(),
      capacity: capacity,
      tuitionFeeTomans: tuitionFeeTomans,
    );
    _courses.insert(0, newCourse);
    notifyListeners();

    if (_apiClient != null) {
      _apiClient!.post<dynamic>(
        ApiEndpoints.courses,
        data: {
          'title': newCourse.title,
          'code': newCourse.code,
          'description': newCourse.description,
          'syllabus': newCourse.syllabus,
          'capacity': newCourse.capacity,
          'tuitionFeeTomans': newCourse.tuitionFeeTomans,
          'defaultDurationMinutes': 90,
          'defaultSessionsCount': 12,
          'certificateEnabled': true,
        },
        fromJson: (json) => json,
      ).then((res) {
        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = res.value['id']?.toString();
          if (serverId != null && serverId.isNotEmpty) {
            final idx = _courses.indexWhere((c) => c.id == localId);
            if (idx != -1) {
              _courses[idx] = CourseItem(
                id: serverId,
                title: newCourse.title,
                code: newCourse.code,
                description: newCourse.description,
                syllabus: newCourse.syllabus,
                capacity: newCourse.capacity,
                tuitionFeeTomans: newCourse.tuitionFeeTomans,
              );
              notifyListeners();
            }
          }
        }
      }).catchError((_) {});
    }

    return newCourse;
  }

  Future<Result<CourseItem>> addCourseAsync({
    required String title,
    required String code,
    String? description,
    String? syllabus,
    int capacity = 12,
    int tuitionFeeTomans = 0,
  }) async {
    final localId = _nextId('crs');
    final newCourse = CourseItem(
      id: localId,
      title: title.trim(),
      code: code.trim().toUpperCase(),
      description: description?.trim(),
      syllabus: syllabus?.trim(),
      capacity: capacity,
      tuitionFeeTomans: tuitionFeeTomans,
    );

    if (_apiClient != null) {
      try {
        final res = await _apiClient!.post<dynamic>(
          ApiEndpoints.courses,
          data: {
            'title': newCourse.title,
            'code': newCourse.code,
            'description': newCourse.description,
            'syllabus': newCourse.syllabus,
            'capacity': capacity,
            'standardCapacity': capacity,
            'maxCapacity': capacity,
            'tuitionFeeTomans': tuitionFeeTomans,
            'defaultDurationMinutes': 90,
            'defaultSessionsCount': 12,
            'certificateEnabled': true,
          },
          fromJson: (json) => json,
        );

        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = res.value['id']?.toString();
          final persistedCourse = CourseItem(
            id: (serverId != null && serverId.isNotEmpty) ? serverId : localId,
            title: newCourse.title,
            code: newCourse.code,
            description: newCourse.description,
            syllabus: newCourse.syllabus,
            capacity: newCourse.capacity,
            tuitionFeeTomans: newCourse.tuitionFeeTomans,
          );
          _courses.insert(0, persistedCourse);
          notifyListeners();
          return Result.success(persistedCourse);
        } else if (res.isFailure) {
          return Result.failure(res.error);
        }
      } catch (e) {
        return Result.failure(AppError(code: 'API_ERROR', message: e.toString()));
      }
    }

    _courses.insert(0, newCourse);
    notifyListeners();
    return Result.success(newCourse);
  }

  void updateCourse({
    required String courseId,
    required String title,
    required String code,
    String? description,
    String? syllabus,
    int? capacity,
    int? tuitionFeeTomans,
  }) {
    final index = _courses.indexWhere((c) => c.id == courseId);
    if (index != -1) {
      _courses[index].title = title.trim();
      _courses[index].code = code.trim().toUpperCase();
      _courses[index].description = description?.trim();
      _courses[index].syllabus = syllabus?.trim();
      if (capacity != null) {
        _courses[index].capacity = capacity;
      }
      if (tuitionFeeTomans != null) {
        _courses[index].tuitionFeeTomans = tuitionFeeTomans;
      }

      // Sync offering and class group titles if updated
      for (var off in _offerings) {
        if (off.courseId == courseId) {
          off.courseTitle = title.trim();
          off.courseCode = code.trim().toUpperCase();
          if (capacity != null) off.capacity = capacity;
        }
      }
      for (var cls in _classGroups) {
        if (cls.courseId == courseId) {
          cls.courseTitle = title.trim();
          cls.courseCode = code.trim().toUpperCase();
        }
      }

      notifyListeners();

      if (_apiClient != null) {
        _apiClient!.put<dynamic>(
          '${ApiEndpoints.courses}/$courseId',
          data: {
            'title': title.trim(),
            'code': code.trim().toUpperCase(),
            'description': description?.trim(),
            'syllabus': syllabus?.trim(),
            if (capacity != null) 'capacity': capacity,
            if (capacity != null) 'standardCapacity': capacity,
            if (capacity != null) 'maxCapacity': capacity,
            if (tuitionFeeTomans != null) 'tuitionFeeTomans': tuitionFeeTomans,
            'certificateEnabled': true,
          },
          fromJson: (json) => json,
        ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
      }
    }
  }

  Future<Result<void>> updateCourseAsync({
    required String courseId,
    required String title,
    required String code,
    String? description,
    String? syllabus,
    int? capacity,
    int? tuitionFeeTomans,
  }) async {
    final index = _courses.indexWhere((c) => c.id == courseId);
    if (index == -1) {
      return Result.failure(const AppError(code: 'not_found', message: 'دوره یافت نشد'));
    }

    if (_apiClient != null) {
      try {
        final res = await _apiClient!.put<dynamic>(
          '${ApiEndpoints.courses}/$courseId',
          data: {
            'title': title.trim(),
            'code': code.trim().toUpperCase(),
            'description': description?.trim(),
            'syllabus': syllabus?.trim(),
            if (capacity != null) 'capacity': capacity,
            if (capacity != null) 'standardCapacity': capacity,
            if (capacity != null) 'maxCapacity': capacity,
            if (tuitionFeeTomans != null) 'tuitionFeeTomans': tuitionFeeTomans,
            'certificateEnabled': true,
          },
          fromJson: (json) => json,
        );
        if (res.isFailure) {
          return Result.failure(res.error);
        }
      } catch (e) {
        return Result.failure(AppError(code: 'API_ERROR', message: e.toString()));
      }
    }

    updateCourse(
      courseId: courseId,
      title: title,
      code: code,
      description: description,
      syllabus: syllabus,
      capacity: capacity,
      tuitionFeeTomans: tuitionFeeTomans,
    );
    return Result.success(null);
  }

  String? deleteCourse(String courseId) {
    final course = _courses.firstWhere((c) => c.id == courseId);

    final hasOfferingDetails = _offerings.any((o) => o.courseId == courseId);
    final hasClasses = _classGroups.any((c) => c.courseId == courseId);
    if (hasOfferingDetails || hasClasses) {
      return 'امکان حذف دوره‌ای که دارای جزئیات اجرایی یا کلاس‌های فعال تعریف‌شده است وجود ندارد.';
    }

    if (course.hasEnrollments) {
      return 'امکان حذف دوره‌ای که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.';
    }

    _courses.removeWhere((c) => c.id == courseId);
    notifyListeners();

    if (_apiClient != null) {
      _apiClient!.delete<dynamic>(
        '${ApiEndpoints.courses}/$courseId',
        fromJson: (json) => json,
      ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
    }

    return null;
  }

  Future<Result<void>> deleteCourseAsync(String courseId) async {
    final course = _courses.where((c) => c.id == courseId).firstOrNull;
    if (course == null) return Result.success(null);

    final hasOfferingDetails = _offerings.any((o) => o.courseId == courseId);
    final hasClasses = _classGroups.any((c) => c.courseId == courseId);
    if (hasOfferingDetails || hasClasses) {
      return Result.failure(const AppError(
        code: 'has_offerings',
        message: 'امکان حذف دوره‌ای که دارای جزئیات اجرایی یا کلاس‌های فعال تعریف‌شده است وجود ندارد.',
      ));
    }

    if (course.hasEnrollments) {
      return Result.failure(const AppError(
        code: 'has_enrollments',
        message: 'امکان حذف دوره‌ای که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.',
      ));
    }

    if (_apiClient != null) {
      try {
        final res = await _apiClient!.delete<dynamic>(
          '${ApiEndpoints.courses}/$courseId',
          fromJson: (json) => json,
        );
        if (res.isFailure) {
          return Result.failure(res.error);
        }
      } catch (e) {
        return Result.failure(AppError(code: 'API_ERROR', message: e.toString()));
      }
    }

    _courses.removeWhere((c) => c.id == courseId);
    notifyListeners();
    return Result.success(null);
  }

  void addOfferingDetail({
    required String courseId,
    required String teacherId,
    required String teacherName,
    required int durationHours,
    required String syllabus,
    required String startDateJalali,
    required int capacity,
    String? branchId,
  }) {
    final course = _courses.where((c) => c.id == courseId).firstOrNull;

    final newOffering = CourseOfferingDetailItem(
      id: _nextId('off'),
      courseId: course?.id ?? courseId,
      courseTitle: course?.title ?? 'دوره تخصصی',
      courseCode: course?.code ?? 'CRS-00',
      teacherId: teacherId,
      teacherName: teacherName.trim(),
      durationHours: durationHours,
      syllabus: syllabus.trim(),
      startDateJalali: startDateJalali.trim(),
      capacity: capacity,
    );

    _offerings.insert(0, newOffering);
    notifyListeners();

    // جزئیات دوره از طریق موجودیت ClassGroup روی سرور پایدار می‌شود تا پس از
    // restart قابل بازیابی باشد (نگاشت انتخابی به /academic/classes)
    if (_apiClient != null) {
      Future<void> postToApi() async {
        String? targetBranchId = (branchId != null &&
                branchId.isNotEmpty &&
                branchId != '00000000-0000-0000-0000-000000000000')
            ? branchId
            : (_activeBranchId != null &&
                    _activeBranchId!.isNotEmpty &&
                    _activeBranchId != '00000000-0000-0000-0000-000000000000'
                ? _activeBranchId
                : null);

        if (targetBranchId == null || targetBranchId.isEmpty) {
          try {
            final bRes = await _apiClient!.get<List<dynamic>>(
              ApiEndpoints.branches,
              fromJson: (json) => json is List ? json : [],
            );
            if (bRes.isSuccess && bRes.value.isNotEmpty) {
              final first = bRes.value.first;
              if (first is Map<String, dynamic>) {
                final bId = (first['id'] ?? first['branchId'])?.toString();
                if (bId != null && bId.isNotEmpty && bId != '00000000-0000-0000-0000-000000000000') {
                  targetBranchId = bId;
                  _activeBranchId = bId;
                }
              }
            }
          } catch (_) {}
        }

        final postData = <String, dynamic>{
          if (targetBranchId != null && targetBranchId.isNotEmpty) 'branchId': targetBranchId,
          'courseLevelId': courseId,
          'teacherPersonId': teacherId,
          'title': course?.title ?? 'دوره تخصصی',
          'code': course?.code ?? 'CRS-00',
          'minCapacity': 1,
          'maxCapacity': capacity,
          'startDateUtc': DateTime.now().toUtc().toIso8601String(),
          'totalPlannedSessions': 12,
          'durationHours': durationHours,
          'syllabus': syllabus.trim(),
        };

        final res = await _apiClient!.post<dynamic>(
          ApiEndpoints.classes,
          data: postData,
          fromJson: (json) => json,
        );

        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = res.value['id']?.toString();
          if (serverId != null && serverId.isNotEmpty) {
            final idx = _offerings.indexWhere((o) => o.id == newOffering.id);
            if (idx != -1) {
              _offerings[idx] = CourseOfferingDetailItem(
                id: serverId,
                courseId: newOffering.courseId,
                courseTitle: newOffering.courseTitle,
                courseCode: newOffering.courseCode,
                teacherId: teacherId,
                teacherName: teacherName.trim(),
                durationHours: durationHours,
                syllabus: syllabus.trim(),
                startDateJalali: newOffering.startDateJalali,
                capacity: capacity,
              );
              notifyListeners();
            }
          }
        }
      }

      postToApi().catchError((_) {});
    }
  }

  void updateOfferingDetail({
    required String offeringId,
    required String teacherId,
    required String teacherName,
    required int durationHours,
    required String syllabus,
    required String startDateJalali,
    required int capacity,
  }) {
    final index = _offerings.indexWhere((o) => o.id == offeringId);
    if (index == -1) return;
    _offerings[index].teacherId = teacherId;
    _offerings[index].teacherName = teacherName.trim();
    _offerings[index].durationHours = durationHours;
    _offerings[index].syllabus = syllabus.trim();
    _offerings[index].startDateJalali = startDateJalali.trim();
    _offerings[index].capacity = capacity;
    notifyListeners();

    if (_apiClient != null) {
      _apiClient!.put<dynamic>(
        '${ApiEndpoints.classes}/$offeringId',
        data: {
          'teacherPersonId': teacherId,
          'title': _offerings[index].courseTitle,
          'code': _offerings[index].courseCode,
          'maxCapacity': capacity,
          'startDateUtc': DateTime.now().toUtc().toIso8601String(),
          'durationHours': durationHours,
          'syllabus': syllabus.trim(),
        },
        fromJson: (json) => json,
      ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
    }
  }

  String? deleteOfferingDetail(String offeringId) {
    final offering = _offerings.firstWhere((o) => o.id == offeringId);
    if (offering.hasEnrollments) {
      return 'امکان حذف دوره/کلاس اجرایی که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.';
    }

    _offerings.removeWhere((o) => o.id == offeringId);
    notifyListeners();

    if (_apiClient != null) {
      _apiClient!.delete<dynamic>(
        '${ApiEndpoints.classes}/$offeringId',
        fromJson: (json) => json,
      ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
    }

    return null;
  }

  // --- Class Group CRUD Methods ---
  ClassGroupItem addClassGroup({
    required String courseId,
    required String teacherId,
    required String teacherName,
    String? assistantTeacherName,
    required String title,
    required String code,
    required int capacity,
    required String startDateJalali,
    String? endDateJalali,
    required int durationHours,
    required String roomName,
    required String syllabus,
    required List<ClassSchedulePatternModel> schedulePatterns,
    String? branchId,
    String? roomId,
  }) {
    final course = _courses.where((c) => c.id == courseId).firstOrNull;
    final localId = _nextId('cls');

    final newClass = ClassGroupItem(
      id: localId,
      courseId: course?.id ?? courseId,
      courseTitle: course?.title ?? title.trim(),
      courseCode: course?.code ?? code.trim().toUpperCase(),
      teacherId: teacherId,
      teacherName: teacherName.trim(),
      assistantTeacherName: assistantTeacherName?.trim(),
      title: title.trim(),
      code: code.trim().toUpperCase(),
      capacity: capacity,
      enrolledCount: 0,
      startDateJalali: startDateJalali.trim(),
      endDateJalali: endDateJalali?.trim(),
      durationHours: durationHours,
      roomName: roomName.trim(),
      syllabus: syllabus.trim(),
      schedulePatterns: schedulePatterns,
      hasEnrollments: false,
    );

    _classGroups.insert(0, newClass);

    if (course != null && (course.syllabus == null || course.syllabus!.trim().isEmpty) && syllabus.trim().isNotEmpty) {
      course.syllabus = syllabus.trim();
    }

    // همگام‌سازی مستقیم با لیست جزئیات دوره‌ها (Offerings)
    final offIdx = _offerings.indexWhere((o) => o.id == localId || o.courseId == (course?.id ?? courseId));
    final synchedOffering = CourseOfferingDetailItem(
      id: localId,
      courseId: course?.id ?? courseId,
      courseTitle: course?.title ?? title.trim(),
      courseCode: course?.code ?? code.trim().toUpperCase(),
      teacherId: teacherId,
      teacherName: teacherName.trim(),
      assistantTeacherName: assistantTeacherName?.trim(),
      durationHours: durationHours,
      syllabus: syllabus.trim(),
      startDateJalali: startDateJalali.trim(),
      capacity: capacity,
      roomName: roomName.trim(),
      schedulePatterns: schedulePatterns,
    );
    if (offIdx != -1) {
      _offerings[offIdx] = synchedOffering;
    } else {
      _offerings.insert(0, synchedOffering);
    }

    notifyListeners();

    if (_apiClient != null) {
      final patternCount = schedulePatterns.isNotEmpty ? schedulePatterns.length * 4 : 12;
      Future<void> postClassGroupToApi() async {
        String? targetBranchId = (branchId != null &&
                branchId.isNotEmpty &&
                branchId != '00000000-0000-0000-0000-000000000000')
            ? branchId
            : (_activeBranchId != null &&
                    _activeBranchId!.isNotEmpty &&
                    _activeBranchId != '00000000-0000-0000-0000-000000000000'
                ? _activeBranchId
                : null);

        if (targetBranchId == null || targetBranchId.isEmpty) {
          try {
            final bRes = await _apiClient!.get<List<dynamic>>(
              ApiEndpoints.branches,
              fromJson: (json) => json is List ? json : [],
            );
            if (bRes.isSuccess && bRes.value.isNotEmpty) {
              final first = bRes.value.first;
              if (first is Map<String, dynamic>) {
                final bId = (first['id'] ?? first['branchId'])?.toString();
                if (bId != null && bId.isNotEmpty && bId != '00000000-0000-0000-0000-000000000000') {
                  targetBranchId = bId;
                  _activeBranchId = bId;
                }
              }
            }
          } catch (_) {}
        }

        final postData = <String, dynamic>{
          if (targetBranchId != null && targetBranchId.isNotEmpty) 'branchId': targetBranchId,
          if (roomId != null && roomId.isNotEmpty) 'roomId': roomId,
          'courseLevelId': courseId,
          'teacherPersonId': teacherId,
          if (assistantTeacherName != null && assistantTeacherName.isNotEmpty) 'assistantTeacherName': assistantTeacherName.trim(),
          'title': title.trim(),
          'code': code.trim().toUpperCase(),
          'minCapacity': 1,
          'maxCapacity': capacity,
          'startDateUtc': DateTime.now().toUtc().toIso8601String(),
          'totalPlannedSessions': patternCount,
          'durationHours': durationHours,
          'syllabus': syllabus.trim(),
        };

        final res = await _apiClient!.post<dynamic>(
          ApiEndpoints.classes,
          data: postData,
          fromJson: (json) => json,
        );

        if (res.isSuccess && res.value is Map<String, dynamic>) {
          final serverId = res.value['id']?.toString();
          if (serverId != null && serverId.isNotEmpty) {
            final idx = _classGroups.indexWhere((c) => c.id == localId);
            if (idx != -1) {
              _classGroups[idx] = ClassGroupItem(
                id: serverId,
                courseId: newClass.courseId,
                courseTitle: newClass.courseTitle,
                courseCode: newClass.courseCode,
                teacherId: newClass.teacherId,
                teacherName: newClass.teacherName,
                assistantTeacherName: newClass.assistantTeacherName,
                title: newClass.title,
                code: newClass.code,
                capacity: newClass.capacity,
                enrolledCount: newClass.enrolledCount,
                startDateJalali: newClass.startDateJalali,
                endDateJalali: newClass.endDateJalali,
                durationHours: newClass.durationHours,
                roomName: newClass.roomName,
                syllabus: newClass.syllabus,
                schedulePatterns: newClass.schedulePatterns,
                hasEnrollments: false,
              );

              final offIndex = _offerings.indexWhere((o) => o.id == localId);
              if (offIndex != -1) {
                _offerings[offIndex] = CourseOfferingDetailItem(
                  id: serverId,
                  courseId: newClass.courseId,
                  courseTitle: newClass.courseTitle,
                  courseCode: newClass.courseCode,
                  teacherId: newClass.teacherId,
                  teacherName: newClass.teacherName,
                  assistantTeacherName: newClass.assistantTeacherName,
                  durationHours: newClass.durationHours,
                  syllabus: newClass.syllabus,
                  startDateJalali: newClass.startDateJalali,
                  capacity: newClass.capacity,
                  roomName: newClass.roomName,
                  schedulePatterns: newClass.schedulePatterns,
                );
              }
              notifyListeners();

              // Add schedule patterns to backend (جایگزینی یکجا با PUT تا همه الگوها پایدار شوند)
              if (schedulePatterns.isNotEmpty) {
                _syncPatternsToServer(
                  serverId,
                  schedulePatterns,
                  roomId: roomId,
                ).catchError((Object e) {
                  AppLogger.error(
                    'ACADEMIC',
                    'ذخیره الگوهای زمانی کلاس $serverId روی سرور ناموفق بود.',
                  );
                });
              }
            }
          }
        }
      }

      postClassGroupToApi().catchError((_) {});
    }

    return newClass;
  }

  void updateClassGroup({
    required String classId,
    required String teacherId,
    required String teacherName,
    String? assistantTeacherName,
    required String title,
    required String code,
    required int capacity,
    required String startDateJalali,
    String? endDateJalali,
    required int durationHours,
    required String roomName,
    required String syllabus,
    required List<ClassSchedulePatternModel> schedulePatterns,
    String? branchId,
    String? roomId,
  }) {
    final index = _classGroups.indexWhere((c) => c.id == classId);
    if (index != -1) {
      _classGroups[index].teacherId = teacherId;
      _classGroups[index].teacherName = teacherName.trim();
      _classGroups[index].assistantTeacherName = assistantTeacherName?.trim();
      _classGroups[index].title = title.trim();
      _classGroups[index].code = code.trim().toUpperCase();
      _classGroups[index].capacity = capacity;
      _classGroups[index].startDateJalali = startDateJalali.trim();
      _classGroups[index].endDateJalali = endDateJalali?.trim();
      _classGroups[index].durationHours = durationHours;
      _classGroups[index].roomName = roomName.trim();
      _classGroups[index].syllabus = syllabus.trim();
      _classGroups[index].schedulePatterns = schedulePatterns;

      final offIdx = _offerings.indexWhere((o) => o.id == classId || o.courseId == _classGroups[index].courseId);
      if (offIdx != -1) {
        _offerings[offIdx].teacherId = teacherId;
        _offerings[offIdx].teacherName = teacherName.trim();
        _offerings[offIdx].assistantTeacherName = assistantTeacherName?.trim();
        _offerings[offIdx].durationHours = durationHours;
        _offerings[offIdx].startDateJalali = startDateJalali.trim();
        _offerings[offIdx].capacity = capacity;
        _offerings[offIdx].roomName = roomName.trim();
        _offerings[offIdx].syllabus = syllabus.trim();
        _offerings[offIdx].schedulePatterns = schedulePatterns;
      }
      notifyListeners();

      if (_apiClient != null) {
        _apiClient!.put<dynamic>(
          '${ApiEndpoints.classes}/$classId',
          data: {
            if (branchId != null && branchId.isNotEmpty) 'branchId': branchId,
            if (roomId != null && roomId.isNotEmpty) 'roomId': roomId,
            'teacherPersonId': teacherId,
            if (assistantTeacherName != null && assistantTeacherName.isNotEmpty) 'assistantTeacherName': assistantTeacherName.trim(),
            'title': title.trim(),
            'code': code.trim().toUpperCase(),
            'maxCapacity': capacity,
            'startDateUtc': DateTime.now().toUtc().toIso8601String(),
            'durationHours': durationHours,
            'syllabus': syllabus.trim(),
          },
          fromJson: (json) => json,
        ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));

        // همگام‌سازی الگوهای زمان‌بندی هفتگی با جایگزینی یکجا
        if (schedulePatterns.isNotEmpty) {
          _syncPatternsToServer(classId, schedulePatterns, roomId: roomId)
              .catchError((Object e) {
            AppLogger.error(
              'ACADEMIC',
              'به‌روزرسانی الگوهای زمانی کلاس $classId روی سرور ناموفق بود.',
            );
          });
        }
      }
    }
  }

  /// ارسال/جایگزینی یکجای الگوهای زمانی هفتگی کلاس روی سرور.
  /// هر الگو با قرارداد هفته ایرانی (dayOfWeek: 0=شنبه، ...، 6=جمعه) ارسال می‌شود.
  Future<void> _syncPatternsToServer(
    String classId,
    List<ClassSchedulePatternModel> patterns, {
    String? roomId,
  }) async {
    if (_apiClient == null || classId.isEmpty || patterns.isEmpty) return;

    final data = patterns.map((pat) {
      return <String, dynamic>{
        'dayOfWeek': pat.dayOfWeek,
        'startTime': pat.startTime,
        'endTime': pat.endTime,
        if (roomId != null && roomId.trim().isNotEmpty) 'roomId': roomId.trim(),
      };
    }).toList();

    final res = await _apiClient!.put<dynamic>(
      '${ApiEndpoints.classes}/$classId/patterns',
      data: data,
      fromJson: (json) => json,
    );

    if (res.isFailure) {
      AppLogger.error(
        'ACADEMIC',
        'خطا در ذخیره‌سازی الگوهای زمانی کلاس $classId: ${res.error.message}',
      );
    }
  }

  String? deleteClassGroup(String classId) {
    final classItem = _classGroups.firstWhere((c) => c.id == classId);
    if (classItem.hasEnrollments) {
      return 'امکان حذف کلاسی که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.';
    }

    _classGroups.removeWhere((c) => c.id == classId);
    _offerings.removeWhere((o) => o.id == classId || o.courseId == classItem.courseId);
    notifyListeners();

    if (_apiClient != null) {
      _apiClient!.delete<dynamic>(
        '${ApiEndpoints.classes}/$classId',
        fromJson: (json) => json,
      ).catchError((_) => Result.failure<dynamic>(const AppError(code: 'API_ERROR', message: '')));
    }

    return null; // Success
  }

  /// همگام‌سازی و دریافت دوره‌ها، اساتید و کلاس‌ها (و جزئیات اجرایی دوره)
  /// از API سرور. هر اندپوینتی که موفق باشد، لیست مربوطه کاملاً از روی دادهٔ
  /// سرور بازسازی می‌شود (حذف اقلام منسوخ). در صورت خطای شبکه، دادهٔ محلی حفظ می‌شود.
  Future<void> syncFromApi(ApiClient apiClient) async {
    if (_syncing) return;
    _syncing = true;
    try {
      await _doSyncFromApi(apiClient);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _doSyncFromApi(ApiClient apiClient) async {
    if (!apiClient.isAuthenticated) return;

    // 1. اگر هنوز شناسه شعبه فعال ست نشده، از سرور دریافت و ست کن
    try {
      if (_activeBranchId == null || _activeBranchId!.isEmpty) {
        final bRes = await apiClient.get<List<dynamic>>(
          ApiEndpoints.branches,
          fromJson: (json) => json is List ? json : [],
        );
        if (bRes.isSuccess && bRes.value.isNotEmpty) {
          final first = bRes.value.first;
          if (first is Map<String, dynamic>) {
            final bId = (first['id'] ?? first['branchId'])?.toString();
            if (bId != null && bId.isNotEmpty && bId != '00000000-0000-0000-0000-000000000000') {
              _activeBranchId = bId;
            }
          }
        }
      }
    } catch (_) {}

    // 2. ابتدا دوره‌ها واکشی می‌شوند تا خطای سایر ماژول‌ها مانع لود دوره‌ها نشود
    try {
      await loadCoursesFromApi();
    } catch (_) {}

    // 3. واکشی اساتید
    try {
      await _loadTeachers(apiClient);
    } catch (_) {}

    // 4. واکشی کلاس‌ها و جزئیات دوره
    try {
      await _loadClasses(apiClient);
    } catch (_) {}

    notifyListeners();
  }

  Future<void> _loadTeachers(ApiClient apiClient) async {
    final fresh = <TeacherItem>[];
    final seenIds = <String>{};
    final seenNames = <String>{};

    void addTeacherSafe(TeacherItem t) {
      final cleanName = t.fullName.trim().toLowerCase();
      if (t.id.isNotEmpty && !seenIds.contains(t.id) && !seenNames.contains(cleanName)) {
        seenIds.add(t.id);
        seenNames.add(cleanName);
        fresh.add(t);
      }
    }

    // 1. واکشی اساتید از پروفایل‌های آموزشی (/api/v1/people/teachers)
    final teachersRes = await apiClient.get<List<dynamic>>(
      '/api/v1/people/teachers',
      fromJson: (json) => json is List ? json : [],
    );
    if (teachersRes.isSuccess) {
      for (final item in teachersRes.value) {
        if (item is Map<String, dynamic>) {
          final id = item['id']?.toString() ?? item['personId']?.toString() ?? '';
          final fullName = item['fullName'] as String? ?? '';
          final mobile = item['mobile'] as String? ?? '';
          final skills = item['skills'] as String?;
          if (id.isNotEmpty && fullName.isNotEmpty) {
            addTeacherSafe(TeacherItem(
              id: id,
              fullName: fullName,
              mobile: mobile,
              skills: skills,
            ));
          }
        }
      }
    }

    // 2. واکشی اساتید تعریف‌شده در مدیریت کاربران (/api/v1/users?role=teacher)
    try {
      final usersRes = await apiClient.get<List<dynamic>>(
        ApiEndpoints.users,
        queryParameters: {'role': 'teacher'},
        fromJson: (json) => json is List ? json : [],
      );
      if (usersRes.isSuccess) {
        for (final item in usersRes.value) {
          if (item is Map<String, dynamic>) {
            final id = (item['personId'] ?? item['userId'] ?? item['id'])?.toString() ?? '';
            final fullName = (item['fullName'] ?? item['username']) as String? ?? '';
            final mobile = item['phoneNumber'] as String? ?? '';
            if (id.isNotEmpty && fullName.isNotEmpty) {
              addTeacherSafe(TeacherItem(
                id: id,
                fullName: fullName,
                mobile: mobile,
                skills: 'عمومی',
              ));
            }
          }
        }
      }
    } catch (_) {}

    // ادغام اساتید موجود و تعریف‌شده قبلی که در سرور ممکن است هنوز ثبت نشده باشند
    for (final existing in _teachers) {
      addTeacherSafe(existing);
    }

    if (fresh.isNotEmpty) {
      _teachers
        ..clear()
        ..addAll(fresh);
    }
  }

  /// واکشی مستقیم و زنده اساتید از API سرور (پروفایل‌های آموزشی و مدیریت کاربران)
  Future<Result<List<TeacherItem>>> loadTeachersFromApi({ApiClient? client}) async {
    final effectiveClient = client ?? _apiClient;
    if (effectiveClient == null) {
      return Result.success(_teachers);
    }
    _isLoadingTeachers = true;
    _teachersLoadError = null;
    notifyListeners();

    try {
      await _loadTeachers(effectiveClient);
      _isLoadingTeachers = false;
      _teachersLoadError = null;
      notifyListeners();
      return Result.success(_teachers);
    } catch (e) {
      _isLoadingTeachers = false;
      _teachersLoadError = e.toString();
      notifyListeners();
      return Result.failure(AppError(code: 'API_ERROR', message: e.toString()));
    }
  }

  /// واکشی مستقیم و ایزوله دوره‌ها از API سرور
  Future<Result<List<CourseItem>>> loadCoursesFromApi({ApiClient? client}) async {
    final effectiveClient = client ?? _apiClient;
    if (effectiveClient == null || !effectiveClient.isAuthenticated) {
      return Result.success(_courses);
    }
    _isLoadingCourses = true;
    _coursesLoadError = null;
    notifyListeners();

    try {
      final coursesRes = await effectiveClient.get<List<dynamic>>(
        ApiEndpoints.courses,
        fromJson: (json) => json is List ? json : [],
      );

      if (coursesRes.isSuccess) {
        final fresh = <CourseItem>[];
        for (final item in coursesRes.value) {
          if (item is Map<String, dynamic>) {
            final id = item['id']?.toString() ?? '';
            final title =
                item['title'] as String? ?? item['name'] as String? ?? '';
            final code = item['code'] as String? ?? 'CRS-100';
            if (id.isNotEmpty && title.isNotEmpty) {
              fresh.add(CourseItem(
                id: id,
                title: title,
                code: code,
                description: item['description'] as String?,
                syllabus: item['syllabus'] as String?,
                capacity: (item['capacity'] as num?)?.toInt() ??
                    (item['standardCapacity'] as num?)?.toInt() ??
                    (item['maxCapacity'] as num?)?.toInt() ??
                    (item['defaultCapacity'] as num?)?.toInt() ??
                    (item['defaultSessionsCount'] as num?)?.toInt() ??
                    12,
                tuitionFeeTomans: (item['tuitionFeeTomans'] as num?)?.toInt() ??
                    (item['price'] as num?)?.toInt() ??
                    (item['tuitionFee'] as num?)?.toInt() ??
                    0,
              ));
            }
          }
        }
        _courses
          ..clear()
          ..addAll(fresh);
        _isLoadingCourses = false;
        _coursesLoadError = null;
        notifyListeners();
        return Result.success(_courses);
      } else {
        _isLoadingCourses = false;
        _coursesLoadError = coursesRes.error.message;
        notifyListeners();
        return Result.failure(coursesRes.error);
      }
    } catch (e) {
      _isLoadingCourses = false;
      _coursesLoadError = e.toString();
      notifyListeners();
      return Result.failure(AppError(code: 'API_ERROR', message: e.toString()));
    }
  }

  Future<void> _loadClasses(ApiClient apiClient) async {
    // 3. واکشی کلاس‌ها؛ هر کلاسِ سرور هم نشان‌دهندهٔ جزئیات اجرایی دوره (offering)
    //    است، پس لیست classGroups و offerings از همین داده بازسازی می‌شود.
    final classesRes = await apiClient.get<List<dynamic>>(
      ApiEndpoints.classes,
      fromJson: (json) => json is List ? json : [],
    );
    if (classesRes.isSuccess) {
      final freshClasses = <ClassGroupItem>[];
      final freshOfferings = <CourseOfferingDetailItem>[];
      for (final item in classesRes.value) {
        if (item is! Map<String, dynamic>) continue;
        final id = item['id']?.toString() ?? '';
        final title = item['title'] as String? ?? '';
        final code = item['code'] as String? ?? 'CLS-100';
        if (id.isEmpty || title.isEmpty) continue;

        final courseId = item['courseId']?.toString() ?? '';
        final courseTitle = item['courseTitle'] as String? ?? title;
        final teacherId = item['teacherPersonId']?.toString() ?? '';
        var teacherName = (item['teacherName'] as String?)?.trim() ?? '';
        if (teacherName.isEmpty || teacherName == 'استاد دوره' || teacherName == 'تعیین‌نشده') {
          final matchedTeacher = _teachers.where((t) => t.id == teacherId).firstOrNull;
          if (matchedTeacher != null && matchedTeacher.fullName.isNotEmpty) {
            teacherName = matchedTeacher.fullName;
          } else if (item['assistantTeacherName'] != null && (item['assistantTeacherName'] as String).trim().isNotEmpty) {
            teacherName = (item['assistantTeacherName'] as String).trim();
          } else {
            teacherName = 'تعیین نشده';
          }
        }
        final assistantTeacherName = item['assistantTeacherName'] as String?;
        final roomName = item['roomName'] as String? ?? 'اتاق اصلی';
        final durationHours = (item['durationHours'] as num?)?.toInt() ?? 36;
        final syllabus = item['syllabus'] as String? ?? '';
        final startDateJalali =
            item['startDateJalali'] as String? ?? '۱۴۰۵/۰۱/۱۵';
        final capacity =
            (item['maxCapacity'] as num?)?.toInt() ??
                (item['capacity'] as num?)?.toInt() ??
                12;
        final schedulePatterns =
            _parseSchedulePatterns(item['schedulePatterns']);

        freshClasses.add(ClassGroupItem(
          id: id,
          courseId: courseId,
          courseTitle: courseTitle,
          courseCode: item['courseCode'] as String? ?? code,
          teacherId: teacherId,
          teacherName: teacherName,
          assistantTeacherName: assistantTeacherName,
          title: title,
          code: code,
          capacity: capacity,
          startDateJalali: startDateJalali,
          durationHours: durationHours,
          roomName: roomName,
          syllabus: syllabus,
          schedulePatterns: schedulePatterns,
        ));
        freshOfferings.add(CourseOfferingDetailItem(
          id: id,
          courseId: courseId,
          courseTitle: courseTitle,
          courseCode: item['courseCode'] as String? ?? code,
          teacherId: teacherId,
          teacherName: teacherName,
          assistantTeacherName: assistantTeacherName,
          durationHours: durationHours,
          syllabus: syllabus,
          startDateJalali: startDateJalali,
          capacity: capacity,
          roomName: roomName,
          schedulePatterns: schedulePatterns,
        ));
      }
      _classGroups
        ..clear()
        ..addAll(freshClasses);
      _offerings
        ..clear()
        ..addAll(freshOfferings);
    }
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final academicRepositoryProvider =
    ChangeNotifierProvider<AcademicRepository>((ref) {
  return AcademicRepository.instance;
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
  bool isActive;
  final bool hasEnrollments; // if true, deletion is blocked

  CourseItem({
    required this.id,
    required this.title,
    required this.code,
    this.description,
    this.syllabus,
    this.isActive = true,
    this.hasEnrollments = false,
  });
}

class CourseOfferingDetailItem {
  final String id;
  final String courseId;
  String courseTitle;
  String courseCode;
  String teacherId;
  String teacherName;
  int durationHours;
  String syllabus;
  String startDateJalali;
  int capacity;
  bool hasEnrollments; // if true, deletion is blocked

  CourseOfferingDetailItem({
    required this.id,
    required this.courseId,
    required this.courseTitle,
    required this.courseCode,
    required this.teacherId,
    required this.teacherName,
    required this.durationHours,
    required this.syllabus,
    required this.startDateJalali,
    required this.capacity,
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
    return schedulePatterns.map((p) => p.dayName).join(' و ');
  }

  String get scheduleTimeFormatted {
    if (schedulePatterns.isEmpty) return 'تعریف نشده';
    final p = schedulePatterns.first;
    return '${p.startTime} الی ${p.endTime} (${p.roomName})';
  }
}

class AcademicRepository extends ChangeNotifier {
  static final AcademicRepository instance = AcademicRepository._();
  AcademicRepository._();

  @override
  // ignore: must_call_super
  void dispose() {
    // Singleton remains reusable across widget and test lifecycles
  }

  final List<TeacherItem> _teachers = [];
  final List<CourseItem> _courses = [];
  final List<CourseOfferingDetailItem> _offerings = [];
  final List<ClassGroupItem> _classGroups = [];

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

  /// سرفصل یک دوره: ابتدا از Offering، اگر نبود از CourseItem
  String? getSyllabusByCourseId(String courseId) {
    final offering = getOfferingByCourseId(courseId);
    if (offering != null && offering.syllabus.isNotEmpty) {
      return offering.syllabus;
    }
    final course = _courses
        .where((c) => c.id == courseId)
        .cast<CourseItem?>()
        .firstOrNull;
    return course?.syllabus;
  }

  List<String> get courseTitles => _courses.map((c) => c.title).toList();

  void resetForTesting() {
    _teachers.clear();
    _courses.clear();
    _offerings.clear();
    _classGroups.clear();
    notifyListeners();
  }

  static int _idCounter = 0;
  static String _nextId(String prefix) =>
      '$prefix-${DateTime.now().millisecondsSinceEpoch}-${++_idCounter}';

  TeacherItem addTeacher({
    required String fullName,
    required String mobile,
    String? skills,
  }) {
    final newTeacher = TeacherItem(
      id: _nextId('tch'),
      fullName: fullName.trim(),
      mobile: mobile.trim(),
      skills: skills?.trim(),
    );
    _teachers.add(newTeacher);
    notifyListeners();
    return newTeacher;
  }

  CourseItem addCourse({
    required String title,
    required String code,
    String? description,
    String? syllabus,
  }) {
    final newCourse = CourseItem(
      id: _nextId('crs'),
      title: title.trim(),
      code: code.trim().toUpperCase(),
      description: description?.trim(),
      syllabus: syllabus?.trim(),
    );
    _courses.insert(0, newCourse);
    notifyListeners();
    return newCourse;
  }

  void updateCourse({
    required String courseId,
    required String title,
    required String code,
    String? description,
    String? syllabus,
  }) {
    final index = _courses.indexWhere((c) => c.id == courseId);
    if (index != -1) {
      _courses[index].title = title.trim();
      _courses[index].code = code.trim().toUpperCase();
      _courses[index].description = description?.trim();
      _courses[index].syllabus = syllabus?.trim();

      // Sync offering and class group titles if updated
      for (var off in _offerings) {
        if (off.courseId == courseId) {
          off.courseTitle = title.trim();
          off.courseCode = code.trim().toUpperCase();
        }
      }
      for (var cls in _classGroups) {
        if (cls.courseId == courseId) {
          cls.courseTitle = title.trim();
          cls.courseCode = code.trim().toUpperCase();
        }
      }

      notifyListeners();
    }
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
    return null;
  }

  void addOfferingDetail({
    required String courseId,
    required String teacherId,
    required String teacherName,
    required int durationHours,
    required String syllabus,
    required String startDateJalali,
    required int capacity,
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
    if (index != -1) {
      _offerings[index].teacherId = teacherId;
      _offerings[index].teacherName = teacherName.trim();
      _offerings[index].durationHours = durationHours;
      _offerings[index].syllabus = syllabus.trim();
      _offerings[index].startDateJalali = startDateJalali.trim();
      _offerings[index].capacity = capacity;
      notifyListeners();
    }
  }

  String? deleteOfferingDetail(String offeringId) {
    final offering = _offerings.firstWhere((o) => o.id == offeringId);
    if (offering.hasEnrollments) {
      return 'امکان حذف دوره/کلاس اجرایی که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.';
    }

    _offerings.removeWhere((o) => o.id == offeringId);
    notifyListeners();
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
  }) {
    final course = _courses.where((c) => c.id == courseId).firstOrNull;

    final newClass = ClassGroupItem(
      id: _nextId('cls'),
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
    notifyListeners();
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
      notifyListeners();
    }
  }

  String? deleteClassGroup(String classId) {
    final classItem = _classGroups.firstWhere((c) => c.id == classId);
    if (classItem.hasEnrollments) {
      return 'امکان حذف کلاسی که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.';
    }

    _classGroups.removeWhere((c) => c.id == classId);
    notifyListeners();
    return null; // Success
  }

  /// همگام‌سازی و دریافت دوره‌ها و کلاس‌های واقعی از API سرور
  Future<void> syncFromApi(ApiClient apiClient) async {
    try {
      final coursesRes = await apiClient.get<List<dynamic>>(
        ApiEndpoints.courses,
        fromJson: (json) => json is List ? json : [],
      );
      if (coursesRes.isSuccess && coursesRes.value.isNotEmpty) {
        for (final item in coursesRes.value) {
          if (item is Map<String, dynamic>) {
            final id = item['id']?.toString() ?? '';
            final title =
                item['title'] as String? ?? item['name'] as String? ?? '';
            final code = item['code'] as String? ?? 'CRS-100';
            if (id.isNotEmpty && title.isNotEmpty) {
              final exists = _courses.any((c) => c.id == id);
              if (!exists) {
                _courses.add(CourseItem(
                  id: id,
                  title: title,
                  code: code,
                  description: item['description'] as String?,
                  syllabus: item['syllabus'] as String?,
                ));
              }
            }
          }
        }
      }

      final classesRes = await apiClient.get<List<dynamic>>(
        ApiEndpoints.classes,
        fromJson: (json) => json is List ? json : [],
      );
      if (classesRes.isSuccess && classesRes.value.isNotEmpty) {
        for (final item in classesRes.value) {
          if (item is Map<String, dynamic>) {
            final id = item['id']?.toString() ?? '';
            final title = item['title'] as String? ?? '';
            final code = item['code'] as String? ?? 'CLS-100';
            if (id.isNotEmpty && title.isNotEmpty) {
              final exists = _classGroups.any((c) => c.id == id);
              if (!exists) {
                _classGroups.add(ClassGroupItem(
                  id: id,
                  courseId: item['courseId']?.toString() ?? '',
                  courseTitle: item['courseTitle'] as String? ?? title,
                  courseCode: code,
                  teacherId: item['teacherPersonId']?.toString() ?? '',
                  teacherName: item['teacherName'] as String? ?? 'استاد دوره',
                  title: title,
                  code: code,
                  capacity: (item['capacity'] as num?)?.toInt() ?? 12,
                  startDateJalali:
                      item['startDateJalali'] as String? ?? '۱۴۰۵/۰۱/۱۵',
                  durationHours: (item['durationHours'] as num?)?.toInt() ?? 36,
                  roomName: item['roomName'] as String? ?? 'اتاق اصلی',
                  syllabus: item['syllabus'] as String? ?? '',
                  schedulePatterns: [],
                ));
              }
            }
          }
        }
      }
      notifyListeners();
    } catch (_) {
      // حفظ داده‌های محلی در صورت عدم دسترسی موقت به شبکه
    }
  }
}

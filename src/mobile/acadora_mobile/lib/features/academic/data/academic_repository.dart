import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final academicRepositoryProvider = ChangeNotifierProvider<AcademicRepository>((ref) {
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
  String roomName; // "آتلیه ۱ (دیجیتال)"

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

  final List<TeacherItem> _teachers = [
    TeacherItem(id: 'tch-01', fullName: 'استاد علیرضا کاظمی', mobile: '09121112233', skills: 'انیمیشن و تصویرسازی'),
    TeacherItem(id: 'tch-02', fullName: 'استاد مریم شریفی', mobile: '09122223344', skills: 'طراحی دیجیتال و Procreate'),
    TeacherItem(id: 'tch-03', fullName: 'استاد محمد حسینی', mobile: '09123334455', skills: 'پایتون و بازی‌سازی'),
    TeacherItem(id: 'tch-04', fullName: 'استاد نیلوفر حسینی', mobile: '09124445566', skills: 'سفال‌گری و لعاب'),
  ];

  final List<CourseItem> _courses = [
    CourseItem(
      id: 'crs-01',
      title: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
      code: 'ART-101',
      description: 'دوره پایه تا پیشرفته طراحی دیجیتال با تبلت و قلم هوشمند',
      syllabus: 'آشنایی با لایه‌ها، ترکیب‌بندی، رنگ‌شناسی، ساخت استوری‌بورد و کاراکتر',
      hasEnrollments: false,
    ),
    CourseItem(
      id: 'crs-02',
      title: 'کارگاه ساخت انیمیشن دوبعدی کودکان',
      code: 'ANIM-201',
      description: 'آموزش مفاهیم ۱۲ قانون انیمیشن و متحرک‌سازی فریم به فریم',
      syllabus: 'طراحی کلیدها (Keys)، این‌بین (Inbetweens)، صداگذاری و خروجی ویدیو',
      hasEnrollments: true,
    ),
    CourseItem(
      id: 'crs-03',
      title: 'دوره برنامه‌نویسی پایتون و توسعه بازی برای نوجوانان',
      code: 'CS-301',
      description: 'یادگیری الگوریتم‌ها و ساخت بازی با پایتون و Pygame',
      syllabus: 'متغیرها، حلقه‌ها، توابع، برنامه‌نویسی شی‌گرا و توسعه بازی دوبعدی',
      hasEnrollments: false,
    ),
    CourseItem(
      id: 'crs-04',
      title: 'دوره مجسمه‌سازی و سفال‌گری خلاق',
      code: 'CLAY-102',
      description: 'تقویت مهارت‌های حرکتی و دست‌ورزی کودکان',
      syllabus: 'احجام هندسی، فرم‌دهی سفال، لعاب‌کاری اولیه و پخت',
      hasEnrollments: false,
    ),
  ];

  final List<CourseOfferingDetailItem> _offerings = [
    CourseOfferingDetailItem(
      id: 'off-101',
      courseId: 'crs-01',
      courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
      courseCode: 'ART-101',
      teacherId: 'tch-01',
      teacherName: 'استاد علیرضا کاظمی',
      durationHours: 36,
      syllabus: 'مبانی رنگ‌شناسی، کار با فتوشاپ و نرم‌افزار Procreate، طراحی شخصیت و پس‌زمینه',
      startDateJalali: '۱۴۰۳/۰۶/۱۵',
      capacity: 12,
      hasEnrollments: false,
    ),
    CourseOfferingDetailItem(
      id: 'off-102',
      courseId: 'crs-02',
      courseTitle: 'کارگاه ساخت انیمیشن دوبعدی کودکان',
      courseCode: 'ANIM-201',
      teacherId: 'tch-02',
      teacherName: 'استاد مریم شریفی',
      durationHours: 48,
      syllabus: 'اصل استرچ و اسكواش، استوری‌بورد تصویری، کار با Animate و انیمیت کاراکتر',
      startDateJalali: '۱۴۰۳/۰۶/۲۰',
      capacity: 10,
      hasEnrollments: true,
    ),
  ];

  final List<ClassGroupItem> _classGroups = [
    ClassGroupItem(
      id: 'cls-101',
      courseId: 'crs-01',
      courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
      courseCode: 'ART-101',
      teacherId: 'tch-01',
      teacherName: 'استاد علیرضا کاظمی',
      title: 'کلاس تصویرسازی دیجیتال - گروه ۱',
      code: 'CLS-ART-01',
      capacity: 12,
      enrolledCount: 10,
      startDateJalali: '۱۴۰۳/۰۶/۱۵',
      durationHours: 36,
      roomName: 'آتلیه دیجیتال ۱',
      syllabus: 'طراحی فیگور، رنگ‌شناسی و پروژه‌های پورتفولیو',
      schedulePatterns: [
        ClassSchedulePatternModel(
          id: 'pat-1',
          dayOfWeek: 0, // شنبه
          dayName: 'شنبه',
          startTime: '16:00',
          endTime: '18:00',
          roomName: 'آتلیه دیجیتال ۱',
        ),
        ClassSchedulePatternModel(
          id: 'pat-2',
          dayOfWeek: 4, // چهارشنبه
          dayName: 'چهارشنبه',
          startTime: '16:00',
          endTime: '18:00',
          roomName: 'آتلیه دیجیتال ۱',
        ),
      ],
      hasEnrollments: false,
    ),
    ClassGroupItem(
      id: 'cls-102',
      courseId: 'crs-02',
      courseTitle: 'کارگاه ساخت انیمیشن دوبعدی کودکان',
      courseCode: 'ANIM-201',
      teacherId: 'tch-02',
      teacherName: 'استاد مریم شریفی',
      title: 'کارگاه انیمیشن - گروه پیشرفته',
      code: 'CLS-ANIM-02',
      capacity: 10,
      enrolledCount: 8,
      startDateJalali: '۱۴۰۳/۰۶/۲۰',
      durationHours: 48,
      roomName: 'آتلیه انیمیشن ۲',
      syllabus: 'استوری‌بورد و متحرک‌سازی فریم به فریم کاراکتر',
      schedulePatterns: [
        ClassSchedulePatternModel(
          id: 'pat-3',
          dayOfWeek: 1, // یکشنبه
          dayName: 'یکشنبه',
          startTime: '17:00',
          endTime: '19:00',
          roomName: 'آتلیه انیمیشن ۲',
        ),
        ClassSchedulePatternModel(
          id: 'pat-4',
          dayOfWeek: 3, // سه‌شنبه
          dayName: 'سه‌شنبه',
          startTime: '17:00',
          endTime: '19:00',
          roomName: 'آتلیه انیمیشن ۲',
        ),
      ],
      hasEnrollments: true,
    ),
    ClassGroupItem(
      id: 'cls-103',
      courseId: 'crs-03',
      courseTitle: 'دوره برنامه‌نویسی پایتون و توسعه بازی برای نوجوانان',
      courseCode: 'CS-301',
      teacherId: 'tch-03',
      teacherName: 'استاد محمد حسینی',
      title: 'کلاس پایتون و بازی‌سازی - کد ۱۰۳',
      code: 'CLS-PY-03',
      capacity: 15,
      enrolledCount: 12,
      startDateJalali: '۱۴۰۳/۰۷/۰۱',
      durationHours: 40,
      roomName: 'سایت کامپیوتر غرب',
      syllabus: 'الگوریتم، پایتون پایه و توسعه بازی با Pygame',
      schedulePatterns: [
        ClassSchedulePatternModel(
          id: 'pat-5',
          dayOfWeek: 5, // پنج‌شنبه
          dayName: 'پنج‌شنبه',
          startTime: '10:00',
          endTime: '12:30',
          roomName: 'سایت کامپیوتر غرب',
        ),
      ],
      hasEnrollments: false,
    ),
    ClassGroupItem(
      id: 'cls-104',
      courseId: 'crs-04',
      courseTitle: 'دوره مجسمه‌سازی و سفال‌گری خلاق',
      courseCode: 'CLAY-102',
      teacherId: 'tch-04',
      teacherName: 'استاد نیلوفر حسینی',
      title: 'کارگاه سفال‌گری و لعاب خلاق',
      code: 'CLS-CLAY-04',
      capacity: 8,
      enrolledCount: 5,
      startDateJalali: '۱۴۰۳/۰۶/۲۵',
      durationHours: 24,
      roomName: 'کارگاه هنر و لعاب',
      syllabus: 'احجام هندسی، فرم‌دهی و تکنیک‌های رنگ‌آمیزی لعاب',
      schedulePatterns: [
        ClassSchedulePatternModel(
          id: 'pat-6',
          dayOfWeek: 2, // دوشنبه
          dayName: 'دوشنبه',
          startTime: '14:30',
          endTime: '16:30',
          roomName: 'کارگاه هنر و لعاب',
        ),
      ],
      hasEnrollments: false,
    ),
  ];

  List<TeacherItem> get teachers => List.unmodifiable(_teachers);
  List<CourseItem> get courses => List.unmodifiable(_courses);
  List<CourseOfferingDetailItem> get offerings => List.unmodifiable(_offerings);
  List<ClassGroupItem> get classGroups => List.unmodifiable(_classGroups);
  List<ClassGroupItem> get classes => classGroups;

  List<String> get courseTitles => _courses.map((c) => c.title).toList();

  TeacherItem addTeacher({
    required String fullName,
    required String mobile,
    String? skills,
  }) {
    final newTeacher = TeacherItem(
      id: 'tch-${DateTime.now().millisecondsSinceEpoch}',
      fullName: fullName.trim(),
      mobile: mobile.trim(),
      skills: skills?.trim(),
    );
    _teachers.add(newTeacher);
    notifyListeners();
    return newTeacher;
  }

  void addCourse({
    required String title,
    required String code,
    String? description,
    String? syllabus,
  }) {
    final newCourse = CourseItem(
      id: 'crs-${DateTime.now().millisecondsSinceEpoch}',
      title: title.trim(),
      code: code.trim().toUpperCase(),
      description: description?.trim(),
      syllabus: syllabus?.trim(),
    );
    _courses.insert(0, newCourse);
    notifyListeners();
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
    final course = _courses.firstWhere(
      (c) => c.id == courseId,
      orElse: () => _courses.first,
    );

    final newOffering = CourseOfferingDetailItem(
      id: 'off-${DateTime.now().millisecondsSinceEpoch}',
      courseId: course.id,
      courseTitle: course.title,
      courseCode: course.code,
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
    final course = _courses.firstWhere(
      (c) => c.id == courseId,
      orElse: () => _courses.first,
    );

    final newClass = ClassGroupItem(
      id: 'cls-${DateTime.now().millisecondsSinceEpoch}',
      courseId: course.id,
      courseTitle: course.title,
      courseCode: course.code,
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
            final title = item['title'] as String? ?? item['name'] as String? ?? '';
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
                  startDateJalali: item['startDateJalali'] as String? ?? '۱۴۰۵/۰۱/۱۵',
                  durationHours: (item['durationHours'] as num?)?.toInt() ?? 36,
                  roomName: item['roomName'] as String? ?? 'آتلیه اصلی',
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

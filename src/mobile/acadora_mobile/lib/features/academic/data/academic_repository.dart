import 'package:flutter/foundation.dart';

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

class AcademicRepository extends ChangeNotifier {
  static final AcademicRepository instance = AcademicRepository._();
  AcademicRepository._();

  final List<TeacherItem> _teachers = [
    TeacherItem(id: 'tch-01', fullName: 'استاد علیرضا کاظمی', mobile: '09121112233', skills: 'انیمیشن و تصویرسازی'),
    TeacherItem(id: 'tch-02', fullName: 'استاد مریم شریفی', mobile: '09122223344', skills: 'طراحی دیجیتال و Procreate'),
    TeacherItem(id: 'tch-03', fullName: 'استاد محمد حسینی', mobile: '09123334455', skills: 'پایتون و بازی‌سازی'),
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
      hasEnrollments: true, // Example: has active students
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
      hasEnrollments: true, // Example: cannot delete because students enrolled
    ),
  ];

  List<TeacherItem> get teachers => List.unmodifiable(_teachers);
  List<CourseItem> get courses => List.unmodifiable(_courses);
  List<CourseOfferingDetailItem> get offerings => List.unmodifiable(_offerings);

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

      // Sync offering titles if updated
      for (var off in _offerings) {
        if (off.courseId == courseId) {
          off.courseTitle = title.trim();
          off.courseCode = code.trim().toUpperCase();
        }
      }

      notifyListeners();
    }
  }

  /// Deletes course ONLY if no course details exist and no students enrolled.
  /// Returns null if successful, or error message string if blocked.
  String? deleteCourse(String courseId) {
    final course = _courses.firstWhere((c) => c.id == courseId);

    // Rule 1: Check if details/offerings exist
    final hasOfferingDetails = _offerings.any((o) => o.courseId == courseId);
    if (hasOfferingDetails) {
      return 'امکان حذف دوره‌ای که دارای جزئیات اجرایی تعریف‌شده است وجود ندارد. ابتدا جزئیات دوره را حذف کنید.';
    }

    // Rule 2: Check if any student is enrolled
    if (course.hasEnrollments) {
      return 'امکان حذف دوره‌ای که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.';
    }

    _courses.removeWhere((c) => c.id == courseId);
    notifyListeners();
    return null; // Success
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

  /// Deletes offering detail ONLY if no student is enrolled.
  /// Returns null if successful, or error message string if blocked.
  String? deleteOfferingDetail(String offeringId) {
    final offering = _offerings.firstWhere((o) => o.id == offeringId);
    if (offering.hasEnrollments) {
      return 'امکان حذف دوره/کلاس اجرایی که دارای هنرجوی ثبت‌نام‌شده است وجود ندارد.';
    }

    _offerings.removeWhere((o) => o.id == offeringId);
    notifyListeners();
    return null; // Success
  }
}

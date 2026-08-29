import 'package:flutter/foundation.dart';

class CourseItem {
  final String id;
  final String title;
  final String code;
  final String? description;
  final String? syllabus;
  final bool isActive;

  CourseItem({
    required this.id,
    required this.title,
    required this.code,
    this.description,
    this.syllabus,
    this.isActive = true,
  });
}

class CourseOfferingDetailItem {
  final String id;
  final String courseId;
  final String courseTitle;
  final String courseCode;
  final String teacherName;
  final int durationHours;
  final String syllabus;
  final String startDateJalali;
  final int capacity;

  CourseOfferingDetailItem({
    required this.id,
    required this.courseId,
    required this.courseTitle,
    required this.courseCode,
    required this.teacherName,
    required this.durationHours,
    required this.syllabus,
    required this.startDateJalali,
    required this.capacity,
  });
}

class AcademicRepository extends ChangeNotifier {
  static final AcademicRepository instance = AcademicRepository._();
  AcademicRepository._();

  final List<CourseItem> _courses = [
    CourseItem(
      id: 'crs-01',
      title: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
      code: 'ART-101',
      description: 'دوره پایه تا پیشرفته طراحی دیجیتال با تبلت و قلم هوشمند',
      syllabus: 'آشنایی با لایه‌ها، ترکیب‌بندی، رنگ‌شناسی، ساخت استوری‌بورد و کاراکتر',
    ),
    CourseItem(
      id: 'crs-02',
      title: 'کارگاه ساخت انیمیشن دوبعدی کودکان',
      code: 'ANIM-201',
      description: 'آموزش مفاهیم ۱۲ قانون انیمیشن و متحرک‌سازی فریم به فریم',
      syllabus: 'طراحی کلیدها (Keys)، این‌بین (Inbetweens)، صداگذاری و خروجی ویدیو',
    ),
    CourseItem(
      id: 'crs-03',
      title: 'دوره برنامه‌نویسی پایتون و توسعه بازی برای نوجوانان',
      code: 'CS-301',
      description: 'یادگیری الگوریتم‌ها و ساخت بازی با پایتون و Pygame',
      syllabus: 'متغیرها، حلقه‌ها، توابع، برنامه‌نویسی شی‌گرا و توسعه بازی دوبعدی',
    ),
    CourseItem(
      id: 'crs-04',
      title: 'دوره مجسمه‌سازی و سفال‌گری خلاق',
      code: 'CLAY-102',
      description: 'تقویت مهارت‌های حرکتی و دست‌ورزی کودکان',
      syllabus: 'احجام هندسی، فرم‌دهی سفال، لعاب‌کاری اولیه و پخت',
    ),
  ];

  final List<CourseOfferingDetailItem> _offerings = [
    CourseOfferingDetailItem(
      id: 'off-101',
      courseId: 'crs-01',
      courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
      courseCode: 'ART-101',
      teacherName: 'استاد علیرضا کاظمی',
      durationHours: 36,
      syllabus: 'مبانی رنگ‌شناسی، کار با فتوشاپ و نرم‌افزار Procreate، طراحی شخصیت و پس‌زمینه',
      startDateJalali: '۱۴۰۳/۰۶/۱۵',
      capacity: 12,
    ),
    CourseOfferingDetailItem(
      id: 'off-102',
      courseId: 'crs-02',
      courseTitle: 'کارگاه ساخت انیمیشن دوبعدی کودکان',
      courseCode: 'ANIM-201',
      teacherName: 'استاد مریم شریفی',
      durationHours: 48,
      syllabus: 'اصل استرچ و اسكواش، استوری‌بورد تصویری، کار با Animate و انیمیت کاراکتر',
      startDateJalali: '۱۴۰۳/۰۶/۲۰',
      capacity: 10,
    ),
  ];

  List<CourseItem> get courses => List.unmodifiable(_courses);
  List<CourseOfferingDetailItem> get offerings => List.unmodifiable(_offerings);

  List<String> get courseTitles => _courses.map((c) => c.title).toList();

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

  void addOfferingDetail({
    required String courseId,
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
      teacherName: teacherName.trim(),
      durationHours: durationHours,
      syllabus: syllabus.trim(),
      startDateJalali: startDateJalali.trim(),
      capacity: capacity,
    );

    _offerings.insert(0, newOffering);
    notifyListeners();
  }
}

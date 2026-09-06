import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';
import 'package:acadora_mobile/features/academic/presentation/weekly_schedule_report_screen.dart';

void main() {
  group('AcademicRepository Class Group CRUD Tests', () {
    final repo = AcademicRepository.instance;

    setUp(() {
      if (repo.courses.isEmpty) {
        repo.addCourse(
          title: 'تصویرسازی دیجیتال',
          code: 'CRS-TEST-01',
          description: '',
          syllabus: '',
        );
      }
      if (repo.teachers.isEmpty) {
        repo.addTeacher(
          fullName: 'استاد علیرضا کاظمی',
          skills: 'تصویرسازی',
          mobile: '09121110001',
        );
      }
    });

    test('Initial state allows adding class groups with schedule patterns', () {
      final initialCount = repo.classGroups.length;
      final newClass = repo.addClassGroup(
        courseId: repo.courses.first.id,
        teacherId: repo.teachers.first.id,
        teacherName: repo.teachers.first.fullName,
        title: 'کلاس تصویرسازی دیجیتال گروه A',
        code: 'CLS-TEST-01',
        capacity: 12,
        startDateJalali: '۱۴۰۵/۰۱/۱۵',
        durationHours: 36,
        roomName: 'اتاق ۱',
        syllabus: 'طراحی',
        schedulePatterns: [
          ClassSchedulePatternModel(
            id: 'pat-01',
            dayOfWeek: 0,
            dayName: 'شنبه',
            startTime: '16:00',
            endTime: '18:00',
            roomName: 'اتاق ۱',
          ),
        ],
      );
      expect(repo.classGroups.length, initialCount + 1);
      expect(newClass.title, isNotEmpty);
      expect(newClass.teacherName, isNotEmpty);
      expect(newClass.schedulePatterns, isNotEmpty);
    });

    test('addClassGroup creates new class group', () {
      final initialCount = repo.classGroups.length;

      final newClass = repo.addClassGroup(
        courseId: repo.courses.first.id,
        teacherId: repo.teachers.first.id,
        teacherName: repo.teachers.first.fullName,
        title: 'کلاس انیمیشن پیشرفته گروه B',
        code: 'CLS-TEST-99',
        capacity: 15,
        startDateJalali: '۱۴۰۳/۰۷/۱۰',
        durationHours: 40,
        roomName: 'اتاق ۳',
        syllabus: 'تکنیک‌های پیشرفته رندرینگ',
        schedulePatterns: [
          ClassSchedulePatternModel(
            id: 'pat-test',
            dayOfWeek: 0,
            dayName: 'شنبه',
            startTime: '10:00',
            endTime: '12:00',
            roomName: 'اتاق ۳',
          ),
        ],
      );

      expect(repo.classGroups.length, equals(initialCount + 1));
      expect(newClass.code, equals('CLS-TEST-99'));
    });

    test('deleteClassGroup succeeds when no active enrollments exist', () {
      final newClass = repo.addClassGroup(
        courseId: repo.courses.first.id,
        teacherId: repo.teachers.first.id,
        teacherName: repo.teachers.first.fullName,
        title: 'کلاس موقت بدون هنرجو',
        code: 'CLS-TEMP',
        capacity: 10,
        startDateJalali: '۱۴۰۳/۰۷/۱۵',
        durationHours: 30,
        roomName: 'اتاق ۱',
        syllabus: 'مقدماتی',
        schedulePatterns: [],
      );

      final beforeDeleteCount = repo.classGroups.length;
      final error = repo.deleteClassGroup(newClass.id);

      expect(error, isNull);
      expect(repo.classGroups.length, equals(beforeDeleteCount - 1));
    });

    test('deleteClassGroup fails when class has active enrollments', () {
      final busyClass = repo.addClassGroup(
        courseId: repo.courses.first.id,
        teacherId: repo.teachers.first.id,
        teacherName: repo.teachers.first.fullName,
        title: 'کلاس شلوغ پر از هنرجو',
        code: 'CLS-BUSY',
        capacity: 20,
        startDateJalali: '۱۴۰۳/۰۷/۰۱',
        durationHours: 50,
        roomName: 'اتاق ۲',
        syllabus: 'پیشرفته',
        schedulePatterns: [],
      );

      busyClass.enrolledCount = 5;
      busyClass.hasEnrollments = true;

      final error = repo.deleteClassGroup(busyClass.id);

      expect(error, isNotNull);
      expect(error, contains('هنرجوی ثبت‌نام‌شده'));
    });
  });

  group('WeeklyScheduleReportScreen Widget Tests', () {
    testWidgets('Renders screen header, tabs, and class items', (tester) async {
      final repo = AcademicRepository.instance;
      if (repo.courses.isEmpty) {
        repo.addCourse(
            title: 'تصویرسازی دیجیتال',
            code: 'CRS-1',
            description: '',
            syllabus: '');
      }
      if (repo.teachers.isEmpty) {
        repo.addTeacher(
            fullName: 'استاد تست', skills: 'هنر', mobile: '09120000000');
      }
      if (repo.classGroups.isEmpty) {
        repo.addClassGroup(
          courseId: repo.courses.first.id,
          teacherId: repo.teachers.first.id,
          teacherName: repo.teachers.first.fullName,
          title: 'کلاس تصویرسازی',
          code: 'CLS-1',
          capacity: 10,
          startDateJalali: '۱۴۰۵/۰۱/۰۱',
          durationHours: 20,
          roomName: 'اتاق ۱',
          syllabus: '',
          schedulePatterns: [],
        );
      }

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: WeeklyScheduleReportScreen(),
        ),
      
              ),
            );

      // Verify Header
      expect(find.text('برنامه هفتگی و گزارش کلاس‌ها'), findsOneWidget);
      expect(find.text('کلاس‌های فعال'), findsOneWidget);
      expect(find.text('ساعات تدریس هفتگی'), findsOneWidget);

      // Verify Tabs
      expect(find.text('به تفکیک دوره'), findsOneWidget);
      expect(find.text('به تفکیک استاد'), findsOneWidget);
      expect(find.text('به تفکیک کلاس / اتاق'), findsOneWidget);
      expect(find.text('جدول تقویم هفتگی'), findsOneWidget);

      // Verify Class Card Title
      expect(find.textContaining('تصویرسازی'), findsWidgets);
    });
  });
}
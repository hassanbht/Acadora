import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';
import 'package:acadora_mobile/features/academic/presentation/weekly_schedule_report_screen.dart';

void main() {
  group('AcademicRepository Class Group CRUD Tests', () {
    final repo = AcademicRepository.instance;

    test('Initial seed data contains class groups with schedule patterns', () {
      expect(repo.classGroups.isNotEmpty, isTrue);
      final firstClass = repo.classGroups.first;
      expect(firstClass.title, isNotEmpty);
      expect(firstClass.teacherName, isNotEmpty);
      expect(firstClass.schedulePatterns, isNotEmpty);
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
        roomName: 'آتلیه ۳',
        syllabus: 'تکنیک‌های پیشرفته رندرینگ',
        schedulePatterns: [
          ClassSchedulePatternModel(
            id: 'pat-test',
            dayOfWeek: 0,
            dayName: 'شنبه',
            startTime: '10:00',
            endTime: '12:00',
            roomName: 'آتلیه ۳',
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
        startDateJalali: '۱۴۰۳/۰۸/۰۱',
        durationHours: 20,
        roomName: 'آتلیه ۴',
        syllabus: 'تست',
        schedulePatterns: [],
      );

      final error = repo.deleteClassGroup(newClass.id);
      expect(error, isNull);
    });

    test('deleteClassGroup returns error when class has active enrollments', () {
      final enrolledClass = repo.classGroups.firstWhere((c) => c.hasEnrollments);
      final error = repo.deleteClassGroup(enrolledClass.id);
      expect(error, isNotNull);
      expect(error, contains('هنرجوی ثبت‌نام‌شده'));
    });
  });

  group('WeeklyScheduleReportScreen Widget Tests', () {
    testWidgets('Renders screen header, tabs, and class items', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WeeklyScheduleReportScreen(),
        ),
      );

      // Verify Header
      expect(find.text('برنامه هفتگی و گزارش کلاس‌ها'), findsOneWidget);
      expect(find.text('کلاس‌های فعال'), findsOneWidget);
      expect(find.text('ساعات تدریس هفتگی'), findsOneWidget);

      // Verify Tabs
      expect(find.text('به تفکیک دوره'), findsOneWidget);
      expect(find.text('به تفکیک استاد'), findsOneWidget);
      expect(find.text('به تفکیک کلاس / آتلیه'), findsOneWidget);
      expect(find.text('جدول تقویم هفتگی'), findsOneWidget);

      // Verify Class Card Title
      expect(find.textContaining('تصویرسازی'), findsWidgets);
    });
  });
}

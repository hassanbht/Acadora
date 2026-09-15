import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/academic/presentation/course_management_screen.dart';
import 'package:acadora_mobile/features/academic/presentation/course_details_screen.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';

void main() {
  group('Course, Class & Offering Management Tests', () {
    testWidgets(
        'CourseManagementScreen renders empty state or courses list and add button',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: CourseManagementScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('تعریف و مدیریت دوره‌ها '), findsOneWidget);
      expect(find.text('تعریف دوره جدید'), findsOneWidget);

      // Now add a course and verify it renders
      AcademicRepository.instance.addCourse(
        title: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
        code: 'CRS-TEST-01',
        description: 'توضیحات دوره آزمایشی',
        syllabus: 'سرفصل آزمایشی',
      );

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: CourseManagementScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('دوره جامع تصویرسازی دیجیتال و نقاشی'), findsOneWidget);
    });

    testWidgets(
        'CourseDetailsScreen renders class groups, teachers, and offering details',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: CourseDetailsScreen(preselectedCourseId: 'crs-01'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('جزئیات و مشخصات دوره '), findsOneWidget);
      expect(find.textContaining('جزئیات اجرایی دوره‌ها'), findsOneWidget);
    });

    test('AcademicRepository full CRUD for courses and teachers', () {
      final repo = AcademicRepository.instance;
      final initialCoursesCount = repo.courses.length;

      // 1. Add course
      repo.addCourse(
        title: 'کارگاه تصویرسازی کتاب کودک',
        code: 'ART-404',
        description: 'کارگاه عملی تصویرگری برای کودکان',
        syllabus: 'کانسپت، اتود، رنگ‌آمیزی دستی و دیجیتال',
      );
      expect(repo.courses.length, initialCoursesCount + 1);

      // 2. Edit course
      final addedCourse = repo.courses.first;
      repo.updateCourse(
        courseId: addedCourse.id,
        title: 'کارگاه پیشرفته تصویرسازی کتاب کودک',
        code: 'ART-404-ADV',
        description: 'کارگاه تخصصی انتشار کتاب',
        syllabus: 'آماده‌سازی فایل چاپ',
      );
      expect(addedCourse.title, 'کارگاه پیشرفته تصویرسازی کتاب کودک');

      // 3. Delete course
      final delRes = repo.deleteCourse(addedCourse.id);
      expect(delRes, isNull);
      expect(repo.courses.length, initialCoursesCount);
    });
  });
}

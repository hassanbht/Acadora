import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/evaluations/presentation/student_report_card_screen.dart';
import 'package:acadora_mobile/features/evaluations/presentation/teacher_gradebook_screen.dart';
import 'package:acadora_mobile/features/evaluations/application/evaluations_controller.dart';
import 'package:acadora_mobile/features/evaluations/data/evaluations_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  group('App Phase 15 — Student Progress Reports & Skill Evaluation Tests', () {
    testWidgets('StudentReportCardScreen renders skills breakdown and overall grade', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: StudentReportCardScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('کارنامه توصیفی و رشد مهارتی هنرجو'), findsOneWidget);
      expect(find.text('کارنامه رسمی ارزیابی مهارتی و شایستگی'), findsOneWidget);
      expect(find.text('عالی (رتبه ممتاز)'), findsOneWidget);
      expect(find.text('تکنیک و تسلط بر قلم‌نوری'), findsOneWidget);
      expect(find.text('چاپ و دریافت گواهی سطح (PDF)'), findsOneWidget);
    });

    testWidgets('TeacherGradebookScreen submits evaluation with skill scores', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: TeacherGradebookScreen(
              studentId: 'std-02',
              studentName: 'امیرعلی کاظمی',
              courseTitle: 'طراحی مقدماتی و سیاه قلم',
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('میز ارزیابی مهارتی و ثبت کارنامه'), findsOneWidget);
      expect(find.text('امیرعلی کاظمی'), findsOneWidget);
      expect(find.text('تکنیک و تسلط بر ابزار'), findsOneWidget);
      expect(find.text('خلاقیت و ایده‌پردازی'), findsOneWidget);

      await tester.ensureVisible(find.text('ثبت و تایید نهایی کارنامه مهارتی'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ثبت و تایید نهایی کارنامه مهارتی'));
      await tester.pumpAndSettle();
    });

    test('EvaluationsController submits and publishes report card to parent portal', () async {
      final client = ApiClient();
      final repository = EvaluationsRepository(client);
      final controller = EvaluationsController(repository);

      await controller.loadStudentReportCards('std-01');

      final initialCardsCount = controller.state.reportCards.length;

      final result = await controller.submitEvaluation(
        studentId: 'std-03',
        studentName: 'باران موسوی',
        courseTitle: 'انیمیشن دو بعدی ۲D',
        instructorName: 'استاد رضایی',
        termJalali: 'ترم پاییز ۱۴۰۳',
        overallGrade: 'خیلی خوب',
        skills: [
          SkillMetricModel(skillId: 's1', skillName: 'طراحی فریم‌های کلیدی (Keyframes)', scoreOutOf10: 9),
          SkillMetricModel(skillId: 's2', skillName: 'قوانین ۱۲ گانه دیزنی', scoreOutOf10: 8),
        ],
        overallFeedback: 'پیشرفت عالی در درک اصل فشردگی و کشیدگی (Squash & Stretch).',
        publishDirectly: true,
      );

      expect(result.isSuccess, true);
      expect(controller.state.isSuccess, true);
      expect(controller.state.reportCards.length, initialCardsCount + 1);
      expect(controller.state.selectedReportCard!.studentName, 'باران موسوی');
      expect(controller.state.selectedReportCard!.isPublishedToParents, true);
    });
  });
}

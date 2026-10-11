import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/evaluations/presentation/student_report_card_screen.dart';
import 'package:acadora_mobile/features/evaluations/data/evaluations_repository.dart';
import 'package:acadora_mobile/features/evaluations/application/evaluations_controller.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

class FakeEvaluationsRepository extends EvaluationsRepository {
  FakeEvaluationsRepository() : super(ApiClient());

  @override
  Future<Result<List<ReportCardModel>>> fetchReportCards({
    String? teacherName,
    String? classId,
    String? studentId,
  }) async {
    return Result.success(getAllReportCards(
      teacherName: teacherName,
      classId: classId,
      studentId: studentId,
    ));
  }
}

EvaluationsRepository _createTwoReportCardsRepo() {
  final repo = FakeEvaluationsRepository();
  repo.submitReportCard(
    studentId: 'std-1',
    studentName: 'آوا کاظمی',
    classId: 'cls-1',
    courseTitle: 'تصویرسازی دیجیتال',
    instructorName: 'استاد کاظمی',
    termJalali: 'پاییز ۱۴۰۵',
    overallGrade: 'خیلی خوب (A)',
    skills: [
      SkillMetricModel(skillId: 's1', skillName: 'رنگ‌آمیزی', scoreOutOf10: 9),
    ],
    overallFeedback: 'پیشرفت عالی.',
    publishDirectly: true,
  );
  repo.submitReportCard(
    studentId: 'std-1',
    studentName: 'آوا کاظمی',
    classId: 'cls-2',
    courseTitle: 'طراحی پایه',
    instructorName: 'استاد نادری',
    termJalali: 'تابستان ۱۴۰۵',
    overallGrade: 'عالی',
    skills: [
      SkillMetricModel(skillId: 's2', skillName: 'پرسپکتیو', scoreOutOf10: 10),
    ],
    overallFeedback: 'استعداد فوق‌العاده.',
    publishDirectly: true,
  );
  return repo;
}

void main() {
  group('Student & Guardian Report Card Viewing Tests', () {
    testWidgets('Empty state is rendered when no report cards exist for student', (tester) async {
      final emptyRepo = FakeEvaluationsRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            evaluationsRepositoryProvider.overrideWithValue(emptyRepo),
            evaluationsControllerProvider.overrideWith((ref) =>
                EvaluationsController(emptyRepo)),
          ],
          child: const MaterialApp(
            home: StudentReportCardScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('هنوز کارنامه‌ای برای این دوره صادر نشده است'), findsOneWidget);
      expect(find.text('بروزرسانی'), findsOneWidget);
    });

    testWidgets('Multiple report cards render selector chips and allow switching', (tester) async {
      tester.view.physicalSize = const Size(2000, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final repo = _createTwoReportCardsRepo();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            evaluationsRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            home: StudentReportCardScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('انتخاب کارنامه دوره:'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNWidgets(2));

      // The latest inserted card (طراحی پایه) is selected by default
      expect(find.text('دوره: طراحی پایه'), findsOneWidget);

      // Switch to the other card
      await tester.tap(find.byType(ChoiceChip).last);
      await tester.pumpAndSettle();

      expect(find.text('دوره: تصویرسازی دیجیتال'), findsOneWidget);
    });
  });
}

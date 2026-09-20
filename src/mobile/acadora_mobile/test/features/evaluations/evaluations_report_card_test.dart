import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/evaluations/presentation/student_report_card_screen.dart';
import 'package:acadora_mobile/features/evaluations/presentation/teacher_report_cards_management_screen.dart';
import 'package:acadora_mobile/features/evaluations/presentation/widgets/create_edit_report_card_dialog.dart';
import 'package:acadora_mobile/features/evaluations/application/evaluations_controller.dart';
import 'package:acadora_mobile/features/evaluations/data/evaluations_repository.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/database/local_database.dart';

class _MockTeacherAlirezaAuthController extends AuthController {
  _MockTeacherAlirezaAuthController()
      : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = AuthState(
      activeExperience: 'teacher',
      session: AuthSessionResult(
        accessToken: 'mock_token',
        refreshToken: 'mock_refresh',
        tenant: TenantContextModel(
          tenantId: 'tenant-1',
          brandName: 'آکادمی هنر ',
        ),
        user: SessionUserModel(
          userId: 'tch-01',
          fullName: 'استاد علیرضا کاظمی',
          phoneNumber: '09121112233',
          role: 'teacher',
          capabilities: ['attendance.mark', 'evaluations.create'],
        ),
      ),
    );
  }
}

EvaluationsRepository _createSeededEvalRepo() {
  final repo = EvaluationsRepository(ApiClient());
  repo.submitReportCard(
    studentId: 'std-101',
    studentName: 'آوا کاظمی',
    classId: 'cls-101',
    courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
    instructorName: 'استاد علیرضا کاظمی',
    termJalali: 'ترم پاییز ۱۴۰۵',
    overallGrade: 'خیلی خوب (A)',
    skills: [
      SkillMetricModel(
          skillId: 's1',
          skillName: 'تکنیک و تسلط بر قلم‌نوری',
          scoreOutOf10: 9),
      SkillMetricModel(
          skillId: 's2', skillName: 'ترکیب‌بندی و پرسپکتیو', scoreOutOf10: 8),
    ],
    overallFeedback: 'هنرجوی بسیار مستعد و منظم با درک عالی از رنگ و نور.',
    publishDirectly: true,
  );
  repo.submitReportCard(
    studentId: 'std-102',
    studentName: 'پرهام رضایی',
    classId: 'cls-101',
    courseTitle: 'دوره جامع تصویرسازی دیجیتال و نقاشی',
    instructorName: 'استاد علیرضا کاظمی',
    termJalali: 'ترم پاییز ۱۴۰۵',
    overallGrade: 'خوب (B)',
    skills: [
      SkillMetricModel(
          skillId: 's1',
          skillName: 'تکنیک و تسلط بر قلم‌نوری',
          scoreOutOf10: 8),
    ],
    overallFeedback: 'پیشرفت محسوس نسبت به ابتدای ترم.',
    publishDirectly: true,
  );
  return repo;
}

void main() {
  group('Teacher Report Cards Management & Grading Tests', () {
    testWidgets(
        'StudentReportCardScreen renders skills breakdown and official certificate',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            evaluationsRepositoryProvider
                .overrideWithValue(_createSeededEvalRepo()),
          ],
          child: const MaterialApp(
            home: StudentReportCardScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('کارنامه توصیفی و رشد مهارتی هنرجو'), findsOneWidget);
      expect(
          find.text('کارنامه رسمی ارزیابی مهارتی و شایستگی'), findsOneWidget);
      expect(find.text('تکنیک و تسلط بر قلم‌نوری'), findsOneWidget);
      expect(find.text('چاپ و دریافت گواهی سطح (PDF)'), findsOneWidget);

      // Tap share button in AppBar
      final shareBtn = find.byIcon(Icons.share_outlined);
      await tester.tap(shareBtn);
      await tester.pumpAndSettle();

      expect(find.text('اشتراک‌گذاری تصویر باکیفیت (PNG)'), findsOneWidget);
      expect(find.text('اشتراک‌گذاری فایل رسمی (PDF)'), findsOneWidget);
      expect(find.text('کپی لینک استعلام و مشاهده برخط'), findsOneWidget);

      // Tap copy link option
      await tester.tap(find.text('کپی لینک استعلام و مشاهده برخط'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(
          find.text('لینک استعلام برخط کپی شد و آماده ارسال به اولیا می‌باشد.'),
          findsOneWidget);
    });

    testWidgets(
        'TeacherReportCardsManagementScreen renders students and class selector',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAlirezaAuthController()),
            evaluationsRepositoryProvider
                .overrideWithValue(_createSeededEvalRepo()),
          ],
          child: const MaterialApp(
            home: TeacherReportCardsManagementScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('ثبت و صدور کارنامه توصیفی شاگردان'), findsOneWidget);
      expect(find.text('استاد علیرضا کاظمی'), findsOneWidget);
      expect(find.text('آوا کاظمی'), findsOneWidget);
      expect(find.text('پرهام رضایی'), findsOneWidget);
      expect(find.text('صدور کارنامه جدید'), findsOneWidget);
    });

    testWidgets('Creates and submits new descriptive report card via dialog',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAlirezaAuthController()),
            evaluationsRepositoryProvider
                .overrideWithValue(_createSeededEvalRepo()),
          ],
          child: const MaterialApp(
            home: TeacherReportCardsManagementScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap "صدور کارنامه جدید" FAB
      final newFab = find.text('صدور کارنامه جدید');
      expect(newFab, findsOneWidget);

      await tester.tap(newFab);
      await tester.pumpAndSettle();

      // Dialog opens
      expect(find.text('ثبت و صدور کارنامه توصیفی جدید'), findsOneWidget);
      expect(find.text('صدور و ثبت کارنامه رسمی'), findsOneWidget);

      // Submit
      await tester.tap(find.text('صدور و ثبت کارنامه رسمی'));
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت صادر و ثبت شد'), findsOneWidget);
    });

    testWidgets('Edits an existing report card and updates grades and feedback',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAlirezaAuthController()),
            evaluationsRepositoryProvider
                .overrideWithValue(_createSeededEvalRepo()),
          ],
          child: const MaterialApp(
            home: TeacherReportCardsManagementScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find "ویرایش نمرات" on existing report card
      final editBtn = find.text('ویرایش نمرات').first;
      expect(editBtn, findsOneWidget);

      await tester.ensureVisible(editBtn);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      // Dialog opens in edit mode
      expect(find.text('ویرایش کارنامه توصیفی و نمرات'), findsOneWidget);
      expect(find.text('ذخیره تغییرات کارنامه'), findsOneWidget);

      // Save
      await tester.tap(find.text('ذخیره تغییرات کارنامه'));
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت ویرایش گردید'), findsOneWidget);
    });

    testWidgets('Deletes a report card with confirmation dialog',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAlirezaAuthController()),
            evaluationsRepositoryProvider
                .overrideWithValue(_createSeededEvalRepo()),
          ],
          child: const MaterialApp(
            home: TeacherReportCardsManagementScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find delete icon button
      final deleteIcon = find.byIcon(Icons.delete_outline).first;
      expect(deleteIcon, findsOneWidget);

      await tester.ensureVisible(deleteIcon);
      await tester.tap(deleteIcon);
      await tester.pumpAndSettle();

      // Confirmation dialog
      expect(find.text('حذف کارنامه توصیفی'), findsOneWidget);
      expect(find.text('تایید حذف'), findsOneWidget);

      await tester.tap(find.text('تایید حذف'));
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت حذف گردید'), findsOneWidget);
    });

    test('EvaluationsController full CRUD operations test', () async {
      final client = ApiClient();
      final repository = EvaluationsRepository(client);
      final controller = EvaluationsController(repository);

      await controller.loadAllReportCards();
      final initialCount = controller.state.reportCards.length;

      // 1. Create
      final createRes = await controller.submitEvaluation(
        studentId: 'std-03',
        studentName: 'باران موسوی',
        classId: 'cls-101',
        courseTitle: 'انیمیشن دو بعدی ۲D',
        instructorName: 'استاد علیرضا کاظمی',
        termJalali: 'ترم پاییز ۱۴۰۵',
        overallGrade: 'خیلی خوب (ارتقا به سطح بعد)',
        skills: [
          SkillMetricModel(
              skillId: 's1',
              skillName: 'طراحی فریم‌های کلیدی',
              scoreOutOf10: 9),
          SkillMetricModel(
              skillId: 's2',
              skillName: 'قوانین ۱۲ گانه دیزنی',
              scoreOutOf10: 8),
        ],
        strengths: ['خلاقیت داستانی'],
        areasToImprove: ['تایمینگ'],
        overallFeedback: 'پیشرفت عالی در درک اصل فشردگی و کشیدگی.',
        publishDirectly: true,
      );

      expect(createRes.isSuccess, true);
      expect(controller.state.reportCards.length, initialCount + 1);

      final createdCard = createRes.value;
      expect(createdCard.studentName, 'باران موسوی');

      // 2. Update
      final updatedCard = createdCard.copyWith(
        overallFeedback: 'توضیحات ویرایش‌شده استاد پس از آزمون عملی.',
        overallGrade: 'عالی (رتبه ممتاز - ارتقا به سطح پیشرفته)',
      );
      final updateRes = await controller.updateEvaluation(updatedCard);
      expect(updateRes.isSuccess, true);
      expect(updateRes.value.overallFeedback,
          'توضیحات ویرایش‌شده استاد پس از آزمون عملی.');

      // 3. Delete
      final deleteRes =
          await controller.deleteEvaluation(createdCard.reportCardId);
      expect(deleteRes.isSuccess, true);
      expect(controller.state.reportCards.length, initialCount);
    });

    testWidgets(
        'CreateEditReportCardDialog for a class without defined students does not show mock test students and allows manual entry',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final emptyRepo = EvaluationsRepository(ApiClient());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAlirezaAuthController()),
            evaluationsRepositoryProvider.overrideWithValue(emptyRepo),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: CreateEditReportCardDialog(
                defaultClassId: 'cls-brand-new',
                defaultCourseTitle: 'دوره جدید بدون شاگرد',
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Ensure mock test students (Sara Mohammadi, Kian Alizadeh, etc.) are NOT displayed
      expect(find.text('سارا محمدی'), findsNothing);
      expect(find.text('کیان علیزاده'), findsNothing);
      expect(find.text('روژان بهرامی'), findsNothing);

      // Verify empty state indicator in dropdown
      expect(find.textContaining('هنرجویی برای این کلاس ثبت نشده است'),
          findsOneWidget);

      // Verify manual student name entry field is automatically visible
      final nameField =
          find.widgetWithText(TextField, 'نام و نام خانوادگی دستی هنرجو *');
      expect(nameField, findsOneWidget);

      // Enter manual student name
      await tester.enterText(nameField, 'آرتین راد');
      await tester.pumpAndSettle();

      // Submit
      await tester.tap(find.text('صدور و ثبت کارنامه رسمی'));
      await tester.pumpAndSettle();

      expect(
          emptyRepo
              .getAllReportCards()
              .any((rc) => rc.studentName == 'آرتین راد'),
          isTrue);
    });
  });
}

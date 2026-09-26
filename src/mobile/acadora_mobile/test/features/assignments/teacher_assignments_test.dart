import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:acadora_mobile/features/assignments/presentation/teacher_assignments_screen.dart';
import 'package:acadora_mobile/features/assignments/presentation/widgets/create_edit_assignment_dialog.dart';
import 'package:acadora_mobile/features/assignments/presentation/widgets/assignment_submissions_sheet.dart';
import 'package:acadora_mobile/features/assignments/application/assignments_controller.dart';
import 'package:acadora_mobile/features/assignments/data/assignments_repository.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import '../finance/fake_api_client.dart';

Widget _wrapWithApp(Widget child, [List<Override> overrides = const []]) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: const [Locale('fa'), Locale('en')],
      home: child,
    ),
  );
}

class _MockTeacherAuthController extends AuthController {
  _MockTeacherAuthController()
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
          capabilities: [
            'attendance.mark',
            'evaluations.create',
            'assignments.manage'
          ],
        ),
      ),
    );
  }
}

AssignmentsRepository _createSeededRepo() {
  final seededAsg = {
    'id': 'asg-101',
    'classId': 'cls-101',
    'courseTitle': 'دوره جامع تصویرسازی دیجیتال و نقاشی',
    'instructorName': 'استاد علیرضا کاظمی',
    'sessionNumber': 5,
    'title': 'طراحی کاراکتر فانتزی با سایه‌زنی ملایم',
    'description': 'یک کاراکتر فانتزی طراحی نمایید',
    'dueDateJalali': '۱۴۰۵/۰۶/۲۵',
    'dueDate': '2026-09-15T00:00:00.000Z',
    'dueDateUtc': '2026-09-15T00:00:00.000Z',
    'dueTime': '۲۳:۵۹',
    'maxScore': 100,
    'submissionsCount': 2,
    'totalStudentsCount': 12,
    'isClosed': false,
    'createdAt': '2026-09-01T00:00:00.000Z',
    'updatedAt': '2026-09-01T00:00:00.000Z',
  };
  final api = FakeApiClient((method, path, data) {
    if (method == 'GET') {
      return [seededAsg];
    }
    if (method == 'POST') {
      if (path.contains('/submit')) {
        return {
          'id': 'sub-srv-1',
          'assignmentId': data is Map ? data['assignmentId'] : 'asg-101',
          'studentId': data is Map ? data['studentId'] : 'std-101',
        };
      }
      return {
        'id': 'asg-srv-1',
        'title': (data is Map ? data['title'] : null) ?? 'طراحی کاراکتر فانتزی با سایه‌زنی ملایم',
      };
    }
    if (method == 'PUT') {
      final id = (data is Map ? data['id']?.toString() : null) ?? path.split('/').last;
      return {'id': id, 'title': (data is Map ? data['title'] : null) ?? 'ویرایش شده'};
    }
    if (method == 'DELETE') return {'status': 'ok'};
    return fakeServerRejection;
  });
  final repo = AssignmentsRepository(api);
  repo.seedForTesting(assignments: [
    AssignmentModel.fromJson(seededAsg),
  ]);
  return repo;
}

void main() {
  group('Teacher Assignments Management & Grading Tests', () {
    testWidgets(
        'TeacherAssignmentsScreen renders assignments list, class selector, and progress',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _wrapWithApp(
          const TeacherAssignmentsScreen(),
          [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAuthController()),
            assignmentsRepositoryProvider
                .overrideWithValue(_createSeededRepo()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('مدیریت و صدور تکالیف کلاسی'), findsOneWidget);
      expect(find.text('استاد علیرضا کاظمی'), findsOneWidget);
      expect(
          find.text('طراحی کاراکتر فانتزی با سایه‌زنی ملایم'), findsOneWidget);
      expect(find.text('جلسه ۵'), findsOneWidget);
      expect(find.text('تعریف تکلیف جدید'), findsOneWidget);
    });

    testWidgets('Creates and submits new assignment via dialog',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _wrapWithApp(
          const TeacherAssignmentsScreen(),
          [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAuthController()),
            assignmentsRepositoryProvider
                .overrideWithValue(_createSeededRepo()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      // Tap "تعریف تکلیف جدید"
      final newFab = find.text('تعریف تکلیف جدید');
      expect(newFab, findsOneWidget);

      await tester.tap(newFab);
      await tester.pumpAndSettle();

      // Dialog opens
      expect(find.text('تعریف تکلیف کلاسی جدید'), findsOneWidget);
      expect(find.text('تعریف و انتشار تکلیف'), findsOneWidget);

      // Enter title
      final titleField =
          find.widgetWithText(TextField, 'عنوان تکلیف یا تمرین کلاسی');
      expect(titleField, findsOneWidget);
      await tester.enterText(titleField, 'تمرین نورپردازی محیطی در شب');
      await tester.pumpAndSettle();

      // Submit
      await tester.tap(find.text('تعریف و انتشار تکلیف'));
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت تعریف و منتشر شد'), findsOneWidget);
    });

    testWidgets('Edits an existing assignment and updates details',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _wrapWithApp(
          const TeacherAssignmentsScreen(),
          [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAuthController()),
            assignmentsRepositoryProvider
                .overrideWithValue(_createSeededRepo()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      // Find "ویرایش" button on first card
      final editBtn = find.text('ویرایش').first;
      expect(editBtn, findsOneWidget);

      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      // Dialog opens in edit mode
      expect(find.text('ویرایش تکلیف کلاسی'), findsOneWidget);
      expect(find.text('ذخیره تغییرات تکلیف'), findsOneWidget);

      // Save
      await tester.tap(find.text('ذخیره تغییرات تکلیف'));
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت ویرایش گردید'), findsOneWidget);
    });

    testWidgets('Deletes an assignment with confirmation dialog',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _wrapWithApp(
          const TeacherAssignmentsScreen(),
          [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAuthController()),
            assignmentsRepositoryProvider
                .overrideWithValue(_createSeededRepo()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      // Find delete icon
      final deleteIcon = find.byIcon(Icons.delete_outline).first;
      expect(deleteIcon, findsOneWidget);

      await tester.tap(deleteIcon);
      await tester.pumpAndSettle();

      // Confirmation dialog
      expect(find.text('حذف تکلیف کلاسی'), findsOneWidget);
      expect(find.text('تایید حذف'), findsOneWidget);

      await tester.tap(find.text('تایید حذف'));
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت حذف گردید'), findsOneWidget);
    });

    testWidgets('Opens submissions sheet and grades student submission',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final submissionsRepo = _createSeededRepo();
      final asgId = submissionsRepo.getAssignments().first.id;
      submissionsRepo.seedForTesting(
        assignments: submissionsRepo.getAssignments(),
        submissions: {
          asgId: [
            AssignmentSubmissionModel(
              submissionId: 'sub-101',
              assignmentId: asgId,
              studentId: 'std-101',
              studentName: 'آوا کاظمی',
              submittedAtJalali: '۱۴۰۵/۰۶/۲۴ ساعت ۱۰:۰۰',
              submittedFileName: 'character_fantasy.png',
              status: SubmissionStatus.submitted,
            ),
            AssignmentSubmissionModel(
              submissionId: 'sub-102',
              assignmentId: asgId,
              studentId: 'std-102',
              studentName: 'پرهام رضایی',
              submittedAtJalali: '۱۴۰۵/۰۶/۲۴ ساعت ۱۱:۰۰',
              submittedFileName: 'character_sketch.jpg',
              status: SubmissionStatus.submitted,
            ),
          ],
        },
      );

      await tester.pumpWidget(
        _wrapWithApp(
          const TeacherAssignmentsScreen(),
          [
            authControllerProvider
                .overrideWith((ref) => _MockTeacherAuthController()),
            assignmentsRepositoryProvider.overrideWithValue(submissionsRepo),
          ],
        ),
      );

      await tester.pumpAndSettle();

      // Find "ارسال‌ها" button
      final submissionsBtn = find.textContaining('ارسال‌ها').first;
      expect(submissionsBtn, findsOneWidget);

      await tester.tap(submissionsBtn);
      await tester.pumpAndSettle();

      // Verify sheet content
      expect(find.text('آوا کاظمی'), findsOneWidget);
      expect(find.text('پرهام رضایی'), findsOneWidget);

      // Tap "ثبت نمره و بازخورد"
      final gradeBtn = find.text('ثبت نمره و بازخورد').first;
      expect(gradeBtn, findsOneWidget);

      await tester.tap(gradeBtn);
      await tester.pumpAndSettle();

      // Grading Dialog
      expect(find.text('ثبت نمره'), findsOneWidget);
      await tester.tap(find.text('ثبت نمره'));
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت ثبت شد'), findsOneWidget);
    });

    test('AssignmentsController full CRUD and grading test', () async {
      final repository = _createSeededRepo();
      final controller = AssignmentsController(repository);

      controller.loadAssignments();
      final initialCount = controller.state.assignments.length;

      // 1. Create
      final createRes = await controller.createAssignment(
        classId: 'cls-101',
        courseTitle: 'تصویرسازی دیجیتال',
        instructorName: 'استاد علیرضا کاظمی',
        sessionNumber: 7,
        title: 'طراحی محیط جنگلی با بافت طبیعی',
        description: 'تمرین براش‌های طبیعی و لایه‌های عمق میدان',
        dueDateJalali: '۱۴۰۵/۰۷/۱۰',
      );

      expect(createRes.isSuccess, true);
      expect(controller.state.assignments.length, initialCount + 1);

      final createdAsg = createRes.value;
      expect(createdAsg.title, 'طراحی محیط جنگلی با بافت طبیعی');

      // 2. Update
      final updatedAsg = createdAsg.copyWith(
        title: 'طراحی محیط جنگلی با بافت طبیعی (نسخه نهایی)',
        isClosed: true,
      );
      final updateRes = await controller.updateAssignment(updatedAsg);
      expect(updateRes.isSuccess, true);
      expect(
          updateRes.value.title, 'طراحی محیط جنگلی با بافت طبیعی (نسخه نهایی)');
      expect(updateRes.value.isClosed, true);

      // 3. Delete
      final deleteRes = await controller.deleteAssignment(createdAsg.id);
      expect(deleteRes.isSuccess, true);
      expect(controller.state.assignments.length, initialCount);
    });
  });
}

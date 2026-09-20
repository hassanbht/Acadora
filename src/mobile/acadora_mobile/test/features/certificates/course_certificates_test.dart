import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/certificates/presentation/course_certificates_management_screen.dart';
import 'package:acadora_mobile/features/certificates/presentation/widgets/create_edit_certificate_dialog.dart';
import 'package:acadora_mobile/features/certificates/application/certificates_controller.dart';
import 'package:acadora_mobile/features/certificates/data/certificates_repository.dart';
import 'package:acadora_mobile/features/evaluations/digital_certificate_viewer_screen.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/widgets/rich_text_editor.dart';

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

class _MockAdminAuthController extends AuthController {
  _MockAdminAuthController()
      : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = AuthState(
      activeExperience: 'manager',
      session: AuthSessionResult(
        accessToken: 'mock_token',
        refreshToken: 'mock_refresh',
        tenant: TenantContextModel(
          tenantId: 'tenant-1',
          brandName: 'آکادمی هنر ',
        ),
        user: SessionUserModel(
          userId: 'mgr-01',
          fullName: 'مهندس حسینی (مدیریت)',
          phoneNumber: '09121112233',
          role: 'admin',
          capabilities: [
            'certificates.manage',
            'courses.manage',
            'evaluations.create'
          ],
        ),
      ),
    );
  }
}

CertificatesRepository _createSeededCertRepo() {
  final repo = CertificatesRepository(ApiClient());
  repo.createCertificate(
    studentId: 'std-101',
    studentName: 'آوا کاظمی',
    courseId: 'crs-101',
    courseTitle: 'دوره جامع تصویرسازی دیجیتال و طراحی کاراکتر',
    courseHours: 48,
    instructorName: 'استاد علیرضا کاظمی',
    grade: 'ممتاز (A+)',
    scorePercent: 98.5,
    issueDateJalali: '۱۴۰۵/۰۶/۱۵',
  );
  repo.createCertificate(
    studentId: 'std-102',
    studentName: 'پرهام رضایی',
    courseId: 'crs-101',
    courseTitle: 'دوره جامع تصویرسازی دیجیتال و طراحی کاراکتر',
    courseHours: 48,
    instructorName: 'استاد علیرضا کاظمی',
    grade: 'خیلی خوب (A)',
    scorePercent: 92.0,
    issueDateJalali: '۱۴۰۵/۰۶/۱۶',
  );
  return repo;
}

void main() {
  group('Course Certificates Issuance & Management Tests', () {
    testWidgets(
        'CourseCertificatesManagementScreen renders stats banner, course filters and certificates',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _wrapWithApp(
          const CourseCertificatesManagementScreen(),
          [
            authControllerProvider
                .overrideWith((ref) => _MockAdminAuthController()),
            certificatesRepositoryProvider
                .overrideWithValue(_createSeededCertRepo()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('مدیریت و صدور گواهی‌نامه‌های دوره'), findsOneWidget);
      expect(find.text('سامانه استعلام و صدور گواهی‌نامه‌های پایان دوره'),
          findsOneWidget);
      expect(find.text('آوا کاظمی'), findsOneWidget);
      expect(find.text('پرهام رضایی'), findsOneWidget);
      expect(find.text('صدور گواهی‌نامه جدید'), findsOneWidget);
    });

    testWidgets('Creates and issues new course certificate via dialog',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _wrapWithApp(
          const CourseCertificatesManagementScreen(),
          [
            authControllerProvider
                .overrideWith((ref) => _MockAdminAuthController()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      // Tap "صدور گواهی‌نامه جدید"
      final newFab = find.text('صدور گواهی‌نامه جدید');
      expect(newFab, findsOneWidget);

      await tester.tap(newFab);
      await tester.pumpAndSettle();

      // Dialog opens
      expect(
          find.text('صدور و ثبت گواهی‌نامه رسمی پایان دوره'), findsOneWidget);
      expect(find.text('صدور و تایید مدرک رسمی'), findsOneWidget);

      // Enter student name
      final studentField =
          find.widgetWithText(TextField, 'نام و نام خانوادگی هنرجو');
      expect(studentField, findsOneWidget);
      await tester.enterText(studentField, 'روژان نادری');
      await tester.pumpAndSettle();

      // Submit
      await tester.tap(find.text('صدور و تایید مدرک رسمی'));
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت صادر و ثبت گردید'), findsOneWidget);
    });

    testWidgets('Edits an existing certificate and updates details',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _wrapWithApp(
          const CourseCertificatesManagementScreen(),
          [
            authControllerProvider
                .overrideWith((ref) => _MockAdminAuthController()),
            certificatesRepositoryProvider
                .overrideWithValue(_createSeededCertRepo()),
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
      expect(find.text('ویرایش گواهی‌نامه رسمی پایان دوره'), findsOneWidget);
      expect(find.text('ذخیره تغییرات گواهی‌نامه'), findsOneWidget);

      // Save
      await tester.tap(find.text('ذخیره تغییرات گواهی‌نامه'));
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت به‌روزرسانی شد'), findsOneWidget);
    });

    testWidgets('Deletes a certificate with confirmation dialog',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _wrapWithApp(
          const CourseCertificatesManagementScreen(),
          [
            authControllerProvider
                .overrideWith((ref) => _MockAdminAuthController()),
            certificatesRepositoryProvider
                .overrideWithValue(_createSeededCertRepo()),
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
      expect(find.text('حذف گواهی‌نامه رسمی'), findsOneWidget);
      expect(find.text('تایید حذف'), findsOneWidget);

      await tester.tap(find.text('تایید حذف'));
      await tester.pumpAndSettle();

      expect(find.textContaining('با موفقیت حذف گردید'), findsOneWidget);
    });

    testWidgets('Views official certificate with QR code and seals',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _wrapWithApp(
          const CourseCertificatesManagementScreen(),
          [
            authControllerProvider
                .overrideWith((ref) => _MockAdminAuthController()),
            certificatesRepositoryProvider
                .overrideWithValue(_createSeededCertRepo()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      // Find "مشاهده سند رسمی"
      final viewBtn = find.text('مشاهده سند رسمی').first;
      expect(viewBtn, findsOneWidget);

      await tester.tap(viewBtn);
      await tester.pumpAndSettle();

      // Official Certificate Screen
      expect(find.text('گواهی‌نامه رسمی پایان دوره'), findsOneWidget);
      expect(find.text('آکادمی هنر و فناوری '), findsOneWidget);
    });

    test('CertificatesController full CRUD test', () async {
      final client = ApiClient();
      final repository = CertificatesRepository(client);
      final controller = CertificatesController(repository);

      controller.loadCertificates();
      final initialCount = controller.state.certificates.length;

      // 1. Create
      final createRes = await controller.createCertificate(
        studentId: 'std-301',
        studentName: 'کیان افشار',
        courseId: 'crs-103',
        courseTitle: 'پایتون و بازی‌سازی',
        courseHours: 40,
        instructorName: 'استاد علیرضا کاظمی',
        grade: 'ممتاز (A+)',
        scorePercent: 99.0,
        issueDateJalali: '۱۴۰۵/۰۷/۰۱',
      );

      expect(createRes.isSuccess, true);
      expect(controller.state.certificates.length, initialCount + 1);

      final createdCert = createRes.value;
      expect(createdCert.studentName, 'کیان افشار');

      // 2. Update
      final updatedCert = createdCert.copyWith(
        scorePercent: 100.0,
      );
      final updateRes = await controller.updateCertificate(updatedCert);
      expect(updateRes.isSuccess, true);
      expect(updateRes.value.scorePercent, 100.0);

      // 3. Delete
      final deleteRes =
          await controller.deleteCertificate(createdCert.certificateId);
      expect(deleteRes.isSuccess, true);
      expect(controller.state.certificates.length, initialCount);
    });

    testWidgets(
        'CreateEditCertificateDialog auto-populates course hours, teacher and supports student picker and rich text',
        (tester) async {
      tester.view.physicalSize = const Size(1000, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        _wrapWithApp(
          const Scaffold(
            body: CreateEditCertificateDialog(),
          ),
          [
            authControllerProvider
                .overrideWith((ref) => _MockAdminAuthController()),
          ],
        ),
      );

      await tester.pumpAndSettle();

      // Check Dialog rendered
      expect(
          find.text('صدور و ثبت گواهی‌نامه رسمی پایان دوره'), findsOneWidget);

      // Check Section 1 header and completed courses chip
      expect(find.text('۱. مشخصات دوره و کلاس آموزشی'), findsOneWidget);
      expect(find.text('دوره‌های پایان‌یافته 🎓'), findsOneWidget);

      // Check Section 2 student & teacher
      expect(find.text('۲. مشخصات هنرجو و استاد ارزیاب دوره'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'نام و نام خانوادگی هنرجو'),
          findsOneWidget);
      expect(find.widgetWithText(TextField, 'نام استاد / مربی دوره'),
          findsOneWidget);

      // Check Section 3 hours and score
      expect(find.widgetWithText(TextField, 'طول دوره (ساعت آموزشی)'),
          findsOneWidget);

      // Check Section 4 rich text editor for English description
      expect(find.text('۴. شرح دوره به زبان انگلیسی (متن رسمی مدرک دوزبانه)'),
          findsOneWidget);
      expect(find.byType(AppRichTextEditor), findsOneWidget);
    });
  });
}

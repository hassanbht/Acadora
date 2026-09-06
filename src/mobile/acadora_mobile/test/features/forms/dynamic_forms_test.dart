import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/forms/presentation/dynamic_form_screen.dart';
import 'package:acadora_mobile/features/forms/presentation/forms_inbox_screen.dart';
import 'package:acadora_mobile/features/forms/presentation/widgets/signature_pad_canvas.dart';
import 'package:acadora_mobile/features/forms/application/forms_controller.dart';
import 'package:acadora_mobile/features/forms/data/forms_repository.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/database/local_database.dart';

class _MockStaffAuthController extends AuthController {
  _MockStaffAuthController()
      : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = AuthState(
      activeExperience: 'staff',
      session: AuthSessionResult(
        accessToken: 'tok-staff',
        refreshToken: 'ref-staff',
        tenant: TenantContextModel(
          tenantId: 'ten-default',
          brandName: 'آموزشگاه هنرهای تجسمی سیب',
        ),
        user: SessionUserModel(
          userId: 'staff-01',
          fullName: 'سارا احمدی (منشی)',
          phoneNumber: '09121112233',
          role: 'staff',
          capabilities: ['student.manage', 'forms.manage'],
        ),
      ),
    );
  }
}

void main() {
  group('App Phase 10 — Dynamic Digital Forms & Signature Tests', () {
    testWidgets('DynamicFormScreen renders template selector and dynamic fields for staff', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(
              (ref) => _MockStaffAuthController(),
            ),
          ],
          child: const MaterialApp(
            home: DynamicFormScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('فرم‌ها و رضایت‌نامه‌های دیجیتال'), findsOneWidget);
      expect(find.text('فرم ثبت‌نام آموزشگاه هنرهای تجسمی سیب'), findsWidgets);
      expect(find.text('نام و نام خانوادگی هنرجو'), findsOneWidget);
      expect(find.text('امضای دیجیتال و رضایت‌نامه رسمی ولی'), findsOneWidget);
    });

    testWidgets('SignaturePadCanvas captures drawing gesture and clears canvas', (tester) async {
      var strokeCount = 0;
      var wasCleared = false;

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: Scaffold(
            body: SignaturePadCanvas(
              onSignatureChanged: (points) {
                strokeCount = points.length;
              },
              onClear: () {
                wasCleared = true;
              },
            ),
          ),
        ),
      
              ),
            );

      await tester.pumpAndSettle();

      expect(find.text('بدون امضا'), findsOneWidget);

      // Perform a drag stroke to sign
      await tester.drag(find.byType(GestureDetector).first, const Offset(60, 40));
      await tester.pumpAndSettle();

      expect(strokeCount > 0, true);

      // Click clear signature button
      await tester.tap(find.text('پاک کردن و امضای مجدد'));
      await tester.pumpAndSettle();

      expect(wasCleared, true);
    });

    testWidgets('FormsInboxScreen filters submissions and allows staff approval', (tester) async {
      FormsRepository.seedForTesting([
        FormSubmissionModel(
          submissionId: 'sub-1405-01',
          templateId: 'tpl-comprehensive-reg',
          templateTitle: 'فرم ثبت‌نام سال ۱۴۰۵ آموزشگاه هنرهای تجسمی سیب',
          submitterName: 'علیرضا کاظمی (ولی آوا کاظمی)',
          submittedAtJalali: '۱۴۰۵/۰۲/۱۵',
          status: 'pending',
          fieldValues: {
            'student_name': 'آوا کاظمی',
            'national_id': '0012345678',
            'course_selection': 'دوره جامع تصویرسازی دیجیتال',
          },
          signatureHash: 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
        ),
        FormSubmissionModel(
          submissionId: 'sub-101',
          templateId: 'tpl-media-consent',
          templateTitle: 'رضایت‌نامه انتشار عکس و ویدیوی هنرجو',
          submitterName: 'مهدی رضایی',
          submittedAtJalali: '۱۴۰۵/۰۲/۱۰',
          status: 'approved',
          fieldValues: {
            'student_name': 'پرهام رضایی',
            'photo_consent': true,
          },
          signatureHash: 'd41d8cd98f00b204e9800998ecf8427e00000000000000000000000000000000',
        ),
        FormSubmissionModel(
          submissionId: 'sub-102',
          templateId: 'tpl-absence-makeup',
          templateTitle: 'درخواست غیبت موجه و رزرو جلسه جبرانی',
          submitterName: 'سارا امینی',
          submittedAtJalali: '۱۴۰۵/۰۲/۱۱',
          status: 'rejected',
          fieldValues: {
            'absence_reason': 'امتحانات ترم اول مدرسه',
            'session_date': '۱۴۰۵/۰۲/۲۰',
          },
          signatureHash: 'a1b2c3d4e5f60718293a4b5c6d7e8f9000000000000000000000000000000000',
        ),
      ]);
      addTearDown(() => FormsRepository.resetForTesting());

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(
              (ref) => _MockStaffAuthController(),
            ),
          ],
          child: const MaterialApp(
            home: FormsInboxScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('صندوق کارتابل فرم‌ها و رضایت‌نامه‌ها'), findsOneWidget);
      expect(find.text('فرم ثبت‌نام سال ۱۴۰۵ آموزشگاه هنرهای تجسمی سیب'), findsOneWidget);
      expect(find.text('رضایت‌نامه انتشار عکس و ویدیوی هنرجو'), findsOneWidget);
      expect(find.text('درخواست غیبت موجه و رزرو جلسه جبرانی'), findsOneWidget);

      // Approve pending submission
      final approveBtn = find.text('تایید نهایی');
      expect(approveBtn, findsOneWidget);

      await tester.tap(approveBtn);
      await tester.pumpAndSettle();

      expect(find.text('فرم با موفقیت تایید شد و به پرونده ضمیمه گردید.'), findsOneWidget);
    });

    test('FormsController generates valid SHA-256 seal and stores submission', () async {
      final client = ApiClient();
      final repository = FormsRepository(client);
      final controller = FormsController(repository);

      controller.setFieldValue('student_name', 'آوا کاظمی');
      controller.updateSignature([const Offset(10, 10), const Offset(20, 20), null]);

      final result = await controller.submitCurrentForm(submitterName: 'علیرضا کاظمی');

      expect(result.isSuccess, true);
      expect(controller.state.isSubmissionSuccess, true);
      expect(controller.state.lastGeneratedHash, isNotNull);
      expect(controller.state.lastGeneratedHash!.length, 64); // SHA-256 is 64 hex characters
    });
  });
}
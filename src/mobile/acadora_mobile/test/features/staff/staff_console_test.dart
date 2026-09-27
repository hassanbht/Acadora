import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/experiences/shells.dart';
import 'package:acadora_mobile/features/staff/presentation/widgets/omnisearch_dialog.dart';
import 'package:acadora_mobile/features/staff/presentation/widgets/quick_enrollment_wizard_dialog.dart';
import 'package:acadora_mobile/features/staff/application/staff_controller.dart';
import 'package:acadora_mobile/features/staff/data/staff_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

import 'package:acadora_mobile/features/staff/presentation/screens/comprehensive_enrollment_screen.dart';
import 'package:acadora_mobile/features/forms/presentation/widgets/registration_form_details_sheet.dart';
import 'package:acadora_mobile/features/academic/data/academic_repository.dart';
import 'package:acadora_mobile/features/finance/application/academy_payment_settings_controller.dart';
import 'package:acadora_mobile/core/error_mapper.dart';

void main() {
  group(
      'App Phase 9 — Staff Console, Omnisearch & Comprehensive Registration Tests',
      () {
    setUp(() {
      AcademicRepository.instance.resetForTesting();
      AcademicRepository.instance.addClassGroup(
        courseId: 'crs-1',
        title: 'کارگاه انیمیشن دو بعدی و طراحی حرکت',
        code: 'CLS-2D-01',
        teacherId: 'tch-1',
        teacherName: 'استاد مهدی نادری',
        capacity: 12,
        startDateJalali: '۱۴۰۵/۰۱/۱۵',
        durationHours: 36,
        roomName: 'سایت انیمیشن و کامپیوتر',
        syllabus: 'مبانی حرکت و متحرک‌سازی',
        schedulePatterns: [
          ClassSchedulePatternModel(
            id: 'csp-1',
            dayOfWeek: 5,
            dayName: 'پنج‌شنبه',
            startTime: '۱۰:۰۰',
            endTime: '۱۲:۰۰',
            roomName: 'سایت انیمیشن و کامپیوتر',
          ),
        ],
      );

      StaffRepository.seedForTesting(
        profiles: {
          'std-101': Student360ProfileModel(
            studentId: 'std-101',
            fullName: 'آوا کاظمی',
            nationalCode: '۰۰۱۲۳۴۵۶۷۸',
            phoneNumber: '۰۹۱۲۱۱۱۰۰۰۱',
            guardianName: 'علیرضا کاظمی',
            guardianPhone: '۰۹۱۲۲۲۲۳۳۴۴',
            activeCoursesCount: 2,
            attendanceRatePercent: 95,
            financialBalanceTomans: -1200000,
            enrolledCourses: ['کارگاه انیمیشن دو بعدی'],
            recentInvoices: ['INV-1405-01'],
          ),
          'std-102': Student360ProfileModel(
            studentId: 'std-102',
            fullName: 'امیرعلی کاظمی',
            nationalCode: '۰۰۲۳۴۵۶۷۸۹',
            phoneNumber: '۰۹۱۲۱۱۱۰۰۰۲',
            guardianName: 'علیرضا کاظمی',
            guardianPhone: '۰۹۱۲۲۲۲۳۳۴۴',
            activeCoursesCount: 1,
            attendanceRatePercent: 90,
            financialBalanceTomans: 0,
            enrolledCourses: ['طراحی پایه'],
            recentInvoices: [],
          ),
          'std-103': Student360ProfileModel(
            studentId: 'std-103',
            fullName: 'مهندس علیرضا کاظمی',
            nationalCode: '۰۰۱۴۴۵۵۶۶۷',
            phoneNumber: '۰۹۱۲۲۲۲۳۳۴۴',
            guardianName: 'علیرضا کاظمی',
            guardianPhone: '۰۹۱۲۲۲۲۳۳۴۴',
            activeCoursesCount: 0,
            attendanceRatePercent: 100,
            financialBalanceTomans: 0,
            enrolledCourses: [],
            recentInvoices: [],
          ),
        },
      );
    });

    tearDown(() {
      AcademicRepository.instance.resetForTesting();
      StaffRepository.resetForTesting();
    });

    testWidgets(
        'StaffShell renders omnisearch bar and quick action cards on mobile',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: StaffShell(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('کنسول منشی و پذیرش '), findsOneWidget);
      expect(find.text('Ctrl + K'), findsOneWidget);
      expect(find.text('ثبت‌نام جامع (تب‌ویو)'), findsOneWidget);
      expect(find.text('پرونده ۳۶۰ درجه'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('داشبورد عملیاتی امروز'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('داشبورد عملیاتی امروز'), findsOneWidget);
    });

    testWidgets('StaffShell renders responsive sidebar on large screens',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: StaffShell(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.textContaining(''), findsWidgets);
      expect(find.text('میز کار و پذیرش'), findsOneWidget);
      expect(find.text('ثبت‌نام جامع هنرجو'), findsOneWidget);
      expect(find.text('کانبان فروش CRM'), findsWidgets);
      expect(find.text('ماژول‌ها و ابزارها'), findsOneWidget);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('ComprehensiveEnrollmentScreen renders 5 tabs and navigates',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      final sampleRegistration = ComprehensiveRegistrationModel(
        id: 'reg-test-nav',
        trackingCode: 'REG-1405-NAV01',
        studentFullName: 'آوا کاظمی',
        fatherName: 'علیرضا',
        studentNationalCode: '0010345671',
        studentBirthDateJalali: '۱۳۹۲/۰۴/۱۵',
        homeAddress: 'تهران، خیابان ولیعصر',
        landlinePhone: '۰۲۱۸۸۷۷۶۶۵۵',
        mobilePhone: '09123456789',
        referralSources: ['اینستاگرام', 'نزدیکی به منزل'],
        motivation: 'طراحی کاراکتر و انیمیشن',
        healthAndAllergies: 'عدم حساسیت',
        livingSituation: 'پدر و مادر',
        classId: 'cls-1',
        courseTitle: 'کارگاه انیمیشن دو بعدی و طراحی حرکت',
        teacherName: 'استاد مهدی نادری',
        scheduleDays: 'پنج‌شنبه‌ها',
        scheduleHours: '۱۰:۰۰ الی ۱۲:۰۰',
        tuitionFeeTomans: 3200000,
        discountTomans: 200000,
        finalPayableTomans: 3000000,
        paymentMethod: 'pos',
        paymentRefNumber: 'POS-12345',
        parentName: 'علیرضا کاظمی',
        parentNationalCode: '0010345671',
        parentSignatureBase64: 'data:image/png;base64,mock',
        rulesAccepted: true,
        conductAccepted: true,
        sha256IntegrityHash:
            'c4ca4238a0b923820dcc509a6f75849b29e083ee3026e10757a3e7a9b0c1d2e3',
        isSigned: true,
        signedAtJalali: '۱۴۰۵/۰۱/۱۵',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            // Bank-card settings are loaded from the server in the app;
            // seed them locally (no API client) for this widget test.
            academyPaymentSettingsProvider.overrideWith((ref) {
              final notifier = AcademyPaymentSettingsNotifier();
              notifier.updateSettings(
                institutionTitle: 'آموزشگاه هنر',
                bankName: 'بانک ملت',
                cardNumber: '۶۳۹۶۰۷۱۲۳۳۴۳۰۰۰۸',
                accountHolderName: 'ژیلا محمدی',
                shabaNumber: 'IR000000000000000000000000',
              );
              return notifier;
            }),
          ],
          child: MaterialApp(
            home: ComprehensiveEnrollmentScreen(
                existingRegistration: sampleRegistration),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('ویرایش پرونده — آوا کاظمی'), findsOneWidget);
      expect(find.text('۱. فردی و سکونت'), findsOneWidget);
      expect(find.text('۲. انگیزه و سلامت'), findsOneWidget);
      expect(find.text('۳. انتخاب دوره و استاد'), findsOneWidget);
      expect(find.text('۴. قوانین و رضایت‌نامه'), findsOneWidget);
      expect(find.text('۵. پرداخت و ثبت نهایی'), findsOneWidget);

      // Verify personal info inputs
      expect(find.text('۱. اطلاعات فردی هنرجو'), findsOneWidget);
      expect(find.text('۲. اطلاعات تماس و سکونت'), findsOneWidget);

      // Tap Next to Tab 2
      await tester.tap(find.text('مرحله بعد'));
      await tester.pumpAndSettle();

      expect(find.text('۳. نحوه آشنایی با آموزشگاه (پاسخ الزامی)'),
          findsOneWidget);
      expect(
          find.text('۴. انگیزه از فراگیری هنر (پاسخ الزامی)'), findsOneWidget);
      expect(find.text('۵. اطلاعات سلامت هنرجو (ویژه کودکان و نوجوانان)'),
          findsOneWidget);

      // Tap Next to Tab 3
      await tester.tap(find.text('مرحله بعد'));
      await tester.pumpAndSettle();

      expect(find.text('۱۰. اطلاعات کلاس و استاد (انتخاب از دوره‌های فعال)'),
          findsOneWidget);
      expect(find.text('کارگاه انیمیشن دو بعدی و طراحی حرکت'), findsOneWidget);

      // Tap Next to Tab 4
      await tester.tap(find.text('مرحله بعد'));
      await tester.pumpAndSettle();

      expect(find.text('۷. تعهدات و قوانین آموزشگاه'), findsOneWidget);
      expect(find.text('۸. رضایت‌نامه دیجیتال اولیا (ویژه کودکان و نوجوانان)'),
          findsOneWidget);
      expect(find.text('امضای دیجیتال لمسی ولی:'), findsOneWidget);

      // Tap Next to Tab 5
      await tester.tap(find.text('مرحله بعد'));
      await tester.pumpAndSettle();

      expect(find.text('۱۱. پرداخت شهریه و تسویه حساب'), findsOneWidget);
      expect(find.text('۶۳۹۶ - ۰۷۱۲ - ۳۳۴۳ - ۰۰۰۸'), findsOneWidget);
      expect(find.text('بنام: ژیلا محمدی'), findsOneWidget);
      expect(find.text('ذخیره تغییرات پرونده'), findsOneWidget);

      // Submit
      await tester.tap(find.text('ذخیره تغییرات پرونده'));
      await tester.pumpAndSettle();

      // Phase 6 retired the legacy in-place edit (registration.legacy_edit_retired):
      // saving must surface the mapped error instead of a success dialog.
      expect(find.text('ویرایش با موفقیت انجام شد'), findsNothing);
      expect(find.text(ErrorMapper.mapToMessage('registration.legacy_edit_retired')),
          findsOneWidget);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets(
        'RegistrationFormDetailsSheet renders all sections of the 1405 registration form',
        (tester) async {
      final sampleRegistration = ComprehensiveRegistrationModel(
        id: 'reg-test-1',
        trackingCode: 'REG-1405-TEST99',
        studentFullName: 'آوا کاظمی',
        fatherName: 'علیرضا',
        studentNationalCode: '۰۰۱۲۳۴۵۶۷۸',
        studentBirthDateJalali: '۱۳۹۲/۰۴/۱۵',
        homeAddress: 'تهران، خیابان ولیعصر',
        landlinePhone: '۰۲۱۸۸۷۷۶۶۵۵',
        mobilePhone: '۰۹۱۲۱۱۱۰۰۰۱',
        referralSources: ['اینستاگرام', 'نزدیکی به منزل'],
        motivation: 'طراحی کاراکتر و انیمیشن',
        healthAndAllergies: 'عدم حساسیت',
        livingSituation: 'پدر و مادر',
        classId: 'cls-1',
        courseTitle: 'کارگاه انیمیشن دو بعدی',
        teacherName: 'استاد مهدی نادری',
        scheduleDays: 'پنج‌شنبه‌ها',
        scheduleHours: '۱۰:۰۰ الی ۱۲:۰۰',
        tuitionFeeTomans: 3200000,
        discountTomans: 200000,
        finalPayableTomans: 3000000,
        paymentMethod: 'pos',
        paymentRefNumber: 'POS-12345',
        parentName: 'علیرضا کاظمی',
        parentNationalCode: '۰۰۱۴۴۵۵۶۶۷',
        parentSignatureBase64: 'data:image/png;base64,mock',
        rulesAccepted: true,
        conductAccepted: true,
        sha256IntegrityHash:
            'c4ca4238a0b923820dcc509a6f75849b29e083ee3026e10757a3e7a9b0c1d2e3',
        isSigned: true,
        signedAtJalali: '۱۴۰۵/۰۱/۱۵',
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(size: Size(1080, 2400)),
              child: Scaffold(
                body: RegistrationFormDetailsSheet(
                    registration: sampleRegistration),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.textContaining('پرونده و فرم ثبت‌نام — آوا کاظمی'),
          findsOneWidget);
      expect(find.text('۱. اطلاعات فردی هنرجو'), findsOneWidget);
      expect(find.text('۲. اطلاعات تماس و سکونت'), findsOneWidget);

      await tester.scrollUntilVisible(
          find.text('۱۰. کلاس و استاد مربوطه'), 100);
      expect(find.text('۱۰. کلاس و استاد مربوطه'), findsOneWidget);

      await tester.scrollUntilVisible(
          find.text('۷ و ۸. رضایت‌نامه دیجیتال اولیا و قوانین'), 100);
      expect(find.text('۷ و ۸. رضایت‌نامه دیجیتال اولیا و قوانین'),
          findsOneWidget);

      await tester.scrollUntilVisible(
          find.text('۱۱. اطلاعات پرداخت شهریه'), 100);
      expect(find.text('۱۱. اطلاعات پرداخت شهریه'), findsOneWidget);
    });

    testWidgets('OmnisearchDialog searches items and filters by keyword',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: OmnisearchDialog(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('آوا کاظمی'), findsOneWidget);
      expect(find.text('امیرعلی کاظمی'), findsOneWidget);
      expect(find.text('مهندس علیرضا کاظمی'), findsOneWidget);

      // Search for specific student
      await tester.enterText(find.byType(TextField), 'آوا');
      await tester.pumpAndSettle();

      expect(find.text('آوا کاظمی'), findsOneWidget);
    });

    test('StaffController loads 360 profile and executes full registration',
        () async {
      final client = ApiClient();
      final repository = StaffRepository(client);
      final controller = StaffController(repository);

      await controller.loadStudent360('std-101');

      expect(controller.state.selectedStudent360, isNotNull);
      expect(controller.state.selectedStudent360!.fullName, 'آوا کاظمی');
      expect(controller.state.selectedStudent360!.nationalCode, '۰۰۱۲۳۴۵۶۷۸');
      expect(controller.state.selectedStudent360!.financialBalanceTomans,
          -1200000);

      // Execute full registration
      final regModel = ComprehensiveRegistrationModel(
        id: 'reg-new-1',
        trackingCode: 'REG-1405-NEW01',
        studentFullName: 'امیرعلی کاظمی',
        fatherName: 'علیرضا',
        studentNationalCode: '۰۰۲۳۴۵۶۷۸۹',
        studentBirthDateJalali: '۱۳۹۵/۰۶/۲۰',
        homeAddress: 'تهران،',
        landlinePhone: '۰۲۱۸۸۷۷۶۶۵۵',
        mobilePhone: '۰۹۱۲۱۱۱۰۰۰۱',
        referralSources: ['معرفی دوستان'],
        motivation: 'مبانی نقاشی و رنگ‌آمیزی',
        healthAndAllergies: 'سلامت کامل',
        livingSituation: 'پدر و مادر',
        classId: 'cls-3',
        courseTitle: 'کارگاه رنگ، لعاب و مجسمه‌سازی کودکان',
        teacherName: 'استاد نیلوفر حسینی',
        scheduleDays: 'سه‌شنبه‌ها',
        scheduleHours: '۱۶:۰۰ الی ۱۸:۰۰',
        tuitionFeeTomans: 2600000,
        discountTomans: 100000,
        finalPayableTomans: 2500000,
        paymentMethod: 'pos',
        paymentRefNumber: 'POS-445566',
        parentName: 'علیرضا کاظمی',
        parentNationalCode: '۰۰۱۴۴۵۵۶۶۷',
        parentSignatureBase64: 'data:image/png;base64,signature',
        rulesAccepted: true,
        conductAccepted: true,
        sha256IntegrityHash:
            'e7b8a9c0d1e2f3a4b5c6d7e8f9a0b1c2d3e4f5a6b7c8d9e0f1a2b3c4d5e6f7a8',
        isSigned: true,
        signedAtJalali: '۱۴۰۵/۰۱/۱۵',
      );

      // Phase 3: the legacy client-priced full registration is retired. It used to "succeed" by writing only to an
      // in-memory list (and swallowing every server error); it now fails explicitly and records nothing locally.
      // Real registrations go through RegistrationWizardScreen → POST /api/v1/registrations.
      final fullRegResult = await controller.submitFullRegistration(regModel);
      expect(fullRegResult.isFailure, true);
      expect(fullRegResult.error.code, 'registration.use_registrations_api');
      expect(controller.state.registeredForms.any((f) => f.id == 'reg-new-1'),
          false);
    });
  });
}

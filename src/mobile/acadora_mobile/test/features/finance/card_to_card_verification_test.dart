import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/core/jalali_utils.dart';
import 'package:acadora_mobile/features/staff/data/staff_repository.dart';
import 'package:acadora_mobile/features/finance/presentation/card_to_card_verification_screen.dart';

void main() {
  group('JalaliPickerController Tests', () {
    test('nextMonth and previousMonth transition correctly', () {
      final ctrl = JalaliPickerController(
        const JalaliPickerState(year: 1404, month: 12, day: 15),
      );

      expect(ctrl.state.year, 1404);
      expect(ctrl.state.month, 12);

      // Next month -> 1405/01
      ctrl.nextMonth();
      expect(ctrl.state.year, 1405);
      expect(ctrl.state.month, 1);

      // Previous month -> 1404/12
      ctrl.previousMonth();
      expect(ctrl.state.year, 1404);
      expect(ctrl.state.month, 12);

      // Previous month -> 1404/11
      ctrl.previousMonth();
      expect(ctrl.state.year, 1404);
      expect(ctrl.state.month, 11);
    });
  });

  group('CardToCardVerificationScreen Widget Tests', () {
    late ComprehensiveRegistrationModel pendingC2C;
    late ComprehensiveRegistrationModel approvedC2C;
    late ComprehensiveRegistrationModel posPayment;

    setUp(() {
      pendingC2C = ComprehensiveRegistrationModel(
        id: 'reg-c2c-001',
        trackingCode: 'REG-1405-2001',
        studentFullName: 'سارا رادمنش',
        fatherName: 'حمیدرضا',
        studentNationalCode: '0010345671',
        studentBirthDateJalali: '۱۳۹۲/۰۳/۱۲',
        homeAddress: 'تهران، نیاوران',
        landlinePhone: '۰۲۱۲۲۱۱۰۰۹۹',
        mobilePhone: '09121112233',
        referralSources: ['اینستاگرام'],
        motivation: 'انیمیشن و تصویرسازی',
        healthAndAllergies: 'ندارد',
        livingSituation: 'پدر و مادر',
        classId: 'cls-c2c-1',
        courseTitle: 'کارگاه خلاقیت و موشن‌گرافیک',
        teacherName: 'استاد امینی',
        scheduleDays: 'یکشنبه، سه‌شنبه',
        scheduleHours: '۱۶:۰۰ الی ۱۸:۰۰',
        tuitionFeeTomans: 4000000,
        discountTomans: 0,
        finalPayableTomans: 4000000,
        paymentMethod: 'card_to_card',
        paymentRefNumber: 'CARD-TRK-778899',
        isPaymentApproved: false,
        parentName: 'حمیدرضا رادمنش',
        parentNationalCode: '0010345671',
        parentSignatureBase64: 'data:image/png;base64,mock',
        rulesAccepted: true,
        conductAccepted: true,
        sha256IntegrityHash: 'hash-c2c-01',
        isSigned: true,
        signedAtJalali: '۱۴۰۵/۰۱/۱۰',
      );

      approvedC2C = ComprehensiveRegistrationModel(
        id: 'reg-c2c-002',
        trackingCode: 'REG-1405-2002',
        studentFullName: 'امیرعلی صبوری',
        fatherName: 'محمد',
        studentNationalCode: '0010345671',
        studentBirthDateJalali: '۱۳۹۰/۰۸/۲۲',
        homeAddress: 'تهران، پاسداران',
        landlinePhone: '۰۲۱۲۲۸۸۷۷۶۶',
        mobilePhone: '09124445566',
        referralSources: ['توصیه دوستان'],
        motivation: 'طراحی کمیک',
        healthAndAllergies: 'ندارد',
        livingSituation: 'پدر و مادر',
        classId: 'cls-c2c-2',
        courseTitle: 'طراحی کاراکتر پیشرفته',
        teacherName: 'استاد محمدی',
        scheduleDays: 'دوشنبه، چهارشنبه',
        scheduleHours: '۱۴:۰۰ الی ۱۶:۰۰',
        tuitionFeeTomans: 3500000,
        discountTomans: 500000,
        finalPayableTomans: 3000000,
        paymentMethod: 'card_to_card',
        paymentRefNumber: 'CARD-TRK-112233',
        isPaymentApproved: true,
        paymentApprovedAtJalali: '۱۴۰۵/۰۱/۱۱',
        paymentApprovedBy: 'مدیر مالی شعبه مرکزی',
        parentName: 'محمد صبوری',
        parentNationalCode: '0010345671',
        parentSignatureBase64: 'data:image/png;base64,mock',
        rulesAccepted: true,
        conductAccepted: true,
        sha256IntegrityHash: 'hash-c2c-02',
        isSigned: true,
        signedAtJalali: '۱۴۰۵/۰۱/۱۱',
      );

      posPayment = ComprehensiveRegistrationModel(
        id: 'reg-pos-003',
        trackingCode: 'REG-1405-3001',
        studentFullName: 'مهدی احمدی',
        fatherName: 'اکبر',
        studentNationalCode: '0010345671',
        studentBirthDateJalali: '۱۳۹۱/۰۵/۰۵',
        homeAddress: 'تهران، فرمانیه',
        landlinePhone: '۰۲۱۲۲۵۵۴۴۳۳',
        mobilePhone: '09127778899',
        referralSources: ['سایت'],
        motivation: 'کارتون و طراحی',
        healthAndAllergies: 'ندارد',
        livingSituation: 'پدر و مادر',
        classId: 'cls-pos-1',
        courseTitle: 'مبانی هنر تجسمی',
        teacherName: 'استاد حسینی',
        scheduleDays: 'شنبه، دوشنبه',
        scheduleHours: '۱۰:۰۰ الی ۱۲:۰۰',
        tuitionFeeTomans: 2800000,
        discountTomans: 0,
        finalPayableTomans: 2800000,
        paymentMethod: 'pos',
        paymentRefNumber: 'POS-554433',
        isPaymentApproved: true,
        parentName: 'اکبر احمدی',
        parentNationalCode: '0010345671',
        parentSignatureBase64: 'data:image/png;base64,mock',
        rulesAccepted: true,
        conductAccepted: true,
        sha256IntegrityHash: 'hash-pos-01',
        isSigned: true,
        signedAtJalali: '۱۴۰۵/۰۱/۰۹',
      );

      StaffRepository.seedForTesting(forms: [pendingC2C, approvedC2C, posPayment]);
    });

    Widget createTestWidget() {
      return const ProviderScope(
        child: MaterialApp(
          home: CardToCardVerificationScreen(),
        ),
      );
    }

    testWidgets('Displays only card-to-card registrations and shows pending status',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      // Should find pending card-to-card registration
      expect(find.text('سارا رادمنش'), findsOneWidget);
      expect(find.text('CARD-TRK-778899'), findsOneWidget);
      expect(find.text('نیازمند بررسی مالی'), findsAtLeastNWidgets(1));

      // POS payment should NOT appear in this screen
      expect(find.text('مهدی احمدی'), findsNothing);
    });

    testWidgets('Approving a card-to-card payment updates status and badge',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      expect(find.text('سارا رادمنش'), findsOneWidget);

      // Find approve button "تایید و تسویه مالی"
      final approveBtn = find.text('تایید و تسویه مالی');
      expect(approveBtn, findsOneWidget);

      await tester.tap(approveBtn);
      await tester.pumpAndSettle();

      // Confirmation dialog should appear
      expect(find.text('تایید و تسویه واریزی کارت‌به‌کارت'), findsOneWidget);
      final confirmBtn = find.widgetWithText(ElevatedButton, 'تایید و ثبت تسویه');
      expect(confirmBtn, findsOneWidget);

      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();

      // Switch filter to 'approved'
      final approvedTab = find.text('تایید و تسویه شده (۲)'); // approvedC2C + newly approved pendingC2C
      expect(approvedTab, findsOneWidget);
      await tester.tap(approvedTab);
      await tester.pumpAndSettle();

      expect(find.text('سارا رادمنش'), findsOneWidget);
      expect(find.text('تسویه شده (تایید مالی)'), findsAtLeastNWidgets(1));
    });

    testWidgets('Rejecting a card-to-card payment requires reason and marks rejected',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(createTestWidget());
      await tester.pumpAndSettle();

      // Find reject button "رد فیش"
      final rejectBtn = find.text('رد فیش');
      expect(rejectBtn, findsOneWidget);

      await tester.tap(rejectBtn);
      await tester.pumpAndSettle();

      // Reject dialog with reason input
      expect(find.text('رد فیش واریزی کارت‌به‌کارت'), findsOneWidget);

      // Enter reject reason
      final reasonField = find.byType(TextField).last;
      await tester.enterText(reasonField, 'مبلغ واریزی کسری دارد');
      await tester.pumpAndSettle();

      final confirmRejectBtn = find.widgetWithText(ElevatedButton, 'ثبت رد فیش');
      await tester.tap(confirmRejectBtn);
      await tester.pumpAndSettle();

      // Switch to rejected tab
      final rejectedTab = find.text('رد شده (۱)');
      expect(rejectedTab, findsOneWidget);
      await tester.tap(rejectedTab);
      await tester.pumpAndSettle();

      expect(find.text('سارا رادمنش'), findsOneWidget);
      expect(find.textContaining('کسری دارد'), findsAtLeastNWidgets(1));
    });

    testWidgets('showJalaliDatePicker opens and renders year/month dropdowns without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () {
                      JalaliUtils.showJalaliDatePicker(context, initialDate: '۱۴۰۴/۱۲/۱۵');
                    },
                    child: const Text('Open Date Picker'),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Date Picker'));
      await tester.pumpAndSettle();

      expect(find.text('انتخاب تاریخ شمسی'), findsOneWidget);
      expect(find.text('سال'), findsOneWidget);
      expect(find.text('ماه'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

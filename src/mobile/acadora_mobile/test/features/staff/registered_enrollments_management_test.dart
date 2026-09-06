import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/staff/data/staff_repository.dart';
import 'package:acadora_mobile/features/staff/application/staff_controller.dart';
import 'package:acadora_mobile/features/staff/presentation/screens/registered_enrollments_screen.dart';
import 'package:acadora_mobile/features/staff/presentation/screens/comprehensive_enrollment_screen.dart';

void main() {
  group('RegisteredEnrollmentsScreen Management Tests (View, Edit, Delete)', () {
    late ComprehensiveRegistrationModel sample1;
    late ComprehensiveRegistrationModel sample2;

    setUp(() {
      sample1 = ComprehensiveRegistrationModel(
        id: 'reg-001',
        trackingCode: 'REG-1405-1001',
        studentFullName: 'آوا کاظمی',
        fatherName: 'علیرضا',
        studentNationalCode: '0010345671',
        studentBirthDateJalali: '۱۳۹۲/۰۴/۱۵',
        homeAddress: 'تهران، خیابان ولیعصر',
        landlinePhone: '۰۲۱۸۸۷۷۶۶۵۵',
        mobilePhone: '09123456789',
        referralSources: ['اینستاگرام'],
        motivation: 'طراحی کاراکتر و نقاشی دیجیتال',
        healthAndAllergies: 'ندارد',
        livingSituation: 'پدر و مادر',
        classId: 'cls-1',
        courseTitle: 'کارگاه تصویرسازی و هنر دیجیتال',
        teacherName: 'استاد نادری',
        scheduleDays: 'روزهای زوج',
        scheduleHours: '۱۶:۰۰ الی ۱۸:۰۰',
        tuitionFeeTomans: 3200000,
        discountTomans: 200000,
        finalPayableTomans: 3000000,
        paymentMethod: 'pos',
        paymentRefNumber: 'POS-889900',
        parentName: 'علیرضا کاظمی',
        parentNationalCode: '0010345671',
        parentSignatureBase64: 'data:image/png;base64,mock',
        rulesAccepted: true,
        conductAccepted: true,
        sha256IntegrityHash: 'hash-001',
        isSigned: true,
        signedAtJalali: '۱۴۰۵/۰۱/۱۵',
      );

      sample2 = ComprehensiveRegistrationModel(
        id: 'reg-002',
        trackingCode: 'REG-1405-1002',
        studentFullName: 'سامان محمدی',
        fatherName: 'بهرام',
        studentNationalCode: '0010345671',
        studentBirthDateJalali: '۱۳۹۰/۰۲/۱۰',
        homeAddress: 'تهران، تجریش',
        landlinePhone: '۰۲۱۲۲۳۳۴۴۵۵',
        mobilePhone: '09129876543',
        referralSources: ['معرفی دوستان'],
        motivation: 'علاقه‌مندی به انیمیشن',
        healthAndAllergies: 'ندارد',
        livingSituation: 'پدر و مادر',
        classId: 'cls-2',
        courseTitle: 'کارگاه انیمیشن دو بعدی',
        teacherName: 'استاد کریمی',
        scheduleDays: 'پنج‌شنبه‌ها',
        scheduleHours: '۱۰:۰۰ الی ۱۲:۰۰',
        tuitionFeeTomans: 3500000,
        discountTomans: 0,
        finalPayableTomans: 3500000,
        paymentMethod: 'cash',
        paymentRefNumber: 'CASH-101',
        parentName: 'بهرام محمدی',
        parentNationalCode: '0010345671',
        parentSignatureBase64: 'data:image/png;base64,mock',
        rulesAccepted: true,
        conductAccepted: true,
        sha256IntegrityHash: 'hash-002',
        isSigned: true,
        signedAtJalali: '۱۴۰۵/۰۱/۲۰',
      );

      StaffRepository.seedForTesting(forms: [sample1, sample2]);
    });

    testWidgets('Renders list of registered forms and searches by student name', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: RegisteredEnrollmentsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify Header & Both items
      expect(find.text('پرونده‌ها و فرم‌های ثبت‌نام'), findsOneWidget);
      expect(find.text('آوا کاظمی'), findsOneWidget);
      expect(find.text('سامان محمدی'), findsOneWidget);
      expect(find.text('کد پیگیری: REG-1405-1001 • ۱۴۰۵/۰۱/۱۵'), findsOneWidget);
      expect(find.text('کد پیگیری: REG-1405-1002 • ۱۴۰۵/۰۱/۲۰'), findsOneWidget);

      // Search for 'سامان'
      final searchField = find.byType(TextField);
      await tester.enterText(searchField, 'سامان');
      await tester.pumpAndSettle();

      // Only سامان محمدی should be visible
      expect(find.text('سامان محمدی'), findsOneWidget);
      expect(find.text('آوا کاظمی'), findsNothing);

      // Clear search
      await tester.enterText(searchField, '');
      await tester.pumpAndSettle();
      expect(find.text('آوا کاظمی'), findsOneWidget);
      expect(find.text('سامان محمدی'), findsOneWidget);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('Views full registration details sheet from registration card', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: RegisteredEnrollmentsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap 'مشاهده کامل' on first item
      final viewButtons = find.text('مشاهده کامل');
      await tester.tap(viewButtons.first);
      await tester.pumpAndSettle();

      // Verify modal bottom sheet opens with full student record
      expect(find.text('پرونده و فرم ثبت‌نام — آوا کاظمی'), findsOneWidget);
      expect(find.text('کد پیگیری: REG-1405-1001 • آموزشگاه هنرهای تجسمی سیب'), findsOneWidget);
      expect(find.text('طراحی کاراکتر و نقاشی دیجیتال'), findsOneWidget);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('Deletes a registration with confirmation dialog', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: RegisteredEnrollmentsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('آوا کاظمی'), findsOneWidget);
      expect(find.text('سامان محمدی'), findsOneWidget);

      // Tap delete on first card (آوا کاظمی)
      final deleteButtons = find.byIcon(Icons.delete_outline);
      await tester.tap(deleteButtons.first);
      await tester.pumpAndSettle();

      // Verify confirmation dialog
      expect(find.text('تایید حذف پرونده ثبت‌نام'), findsOneWidget);
      expect(find.text('بله، حذف شود'), findsOneWidget);

      // Confirm deletion
      await tester.tap(find.text('بله، حذف شود'));
      await tester.pumpAndSettle();

      // آوا کاظمی should be deleted, سامان محمدی remains
      expect(find.text('آوا کاظمی'), findsNothing);
      expect(find.text('سامان محمدی'), findsOneWidget);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('Tapping edit opens ComprehensiveEnrollmentScreen with existing data and updates registration', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: RegisteredEnrollmentsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap 'ویرایش' on first card (آوا کاظمی)
      final editButtons = find.text('ویرایش');
      await tester.tap(editButtons.first);
      await tester.pumpAndSettle();

      // ComprehensiveEnrollmentScreen should be in edit mode
      expect(find.text('ویرایش پرونده — آوا کاظمی'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'نام خانوادگی هنرجو *'), findsOneWidget);

      // Modify the last name to 'کاظمی‌اصل'
      final lastNameField = find.widgetWithText(TextFormField, 'نام خانوادگی هنرجو *');
      await tester.enterText(lastNameField, 'کاظمی‌اصل');

      // Scroll and jump directly to Tab 5 (پرداخت و ثبت نهایی)
      final tab5 = find.text('۵. پرداخت و ثبت نهایی');
      await tester.ensureVisible(tab5);
      await tester.pumpAndSettle();
      await tester.tap(tab5);
      await tester.pumpAndSettle();

      expect(find.text('ذخیره تغییرات پرونده'), findsOneWidget);

      // Tap Save
      await tester.tap(find.text('ذخیره تغییرات پرونده'));
      await tester.pumpAndSettle();

      expect(find.text('ویرایش با موفقیت انجام شد'), findsOneWidget);

      // Tap Confirm in Dialog to return to list
      await tester.tap(find.text('تایید و بازگشت'));
      await tester.pumpAndSettle();

      // Back on RegisteredEnrollmentsScreen, updated name should be visible
      expect(find.text('آوا کاظمی‌اصل'), findsOneWidget);

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}

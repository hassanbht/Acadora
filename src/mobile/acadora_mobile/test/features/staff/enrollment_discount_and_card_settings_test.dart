import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/staff/presentation/screens/comprehensive_enrollment_screen.dart';
import 'package:acadora_mobile/features/finance/application/academy_payment_settings_controller.dart';
import 'package:acadora_mobile/features/finance/presentation/academy_payment_settings_screen.dart';
import 'package:acadora_mobile/features/finance/data/discounts_repository.dart';

void main() {
  group('Comprehensive Enrollment — Dynamic Discount & Academy Bank Card Settings Tests', () {
    setUp(() {
      DiscountsRepository.seedForTesting([
        const DiscountCouponModel(
          id: 'cpn-01',
          code: 'SIBAVA',
          title: 'تخفیف جشنواره سیب',
          discountType: 'percentage',
          value: 15,
          maxDiscountTomans: 500000,
          isActive: true,
        ),
      ]);
    });

    tearDown(() {
      DiscountsRepository.resetForTesting();
    });

    testWidgets('AcademyPaymentSettingsController updates settings reactively', (tester) async {
      final container = ProviderContainer();

      final initial = container.read(academyPaymentSettingsProvider);
      expect(initial.bankName, '');
      expect(initial.accountHolderName, '');

      container.read(academyPaymentSettingsProvider.notifier).updateSettings(
            institutionTitle: 'آکادمی هنر نوین',
            bankName: 'بانک پاسارگاد',
            cardNumber: '۵۰۲۲-۲۹۱۰-۸۸۸۸-۱۱۰۱',
            accountHolderName: 'مهندس حسینی',
            shabaNumber: 'IR550570000000012345678901',
            academicYear: '۱۴۰۵ - ۱۴۰۶',
          );

      final updated = container.read(academyPaymentSettingsProvider);
      expect(updated.institutionTitle, 'آکادمی هنر نوین');
      expect(updated.bankName, 'بانک پاسارگاد');
      expect(updated.accountHolderName, 'مهندس حسینی');
      expect(updated.academicYear, '۱۴۰۵ - ۱۴۰۶');
    });

    testWidgets('AcademyPaymentSettingsScreen renders inputs and saves updated card', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AcademyPaymentSettingsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('تنظیمات کارت و حساب بانکی آموزشگاه'), findsOneWidget);
      expect(find.text('مشخصات حساب و درگاه واریزی'), findsOneWidget);
      expect(find.text('بانک ملت'), findsWidgets);
      expect(find.text('بانک پاسارگاد'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('ذخیره و اعمال در فرم‌های ثبت‌نام'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('ذخیره و اعمال در فرم‌های ثبت‌نام'), findsOneWidget);

      // Select bank passargad chip
      await tester.tap(find.text('بانک پاسارگاد'));
      await tester.pumpAndSettle();

      // Fill required fields
      await tester.enterText(find.widgetWithText(TextFormField, 'نام یا برند آموزشگاه *'), 'آموزشگاه آزمایشی');
      await tester.enterText(find.widgetWithText(TextFormField, 'شماره کارت ۱۶ رقمی واریز *'), '5022291088881101');
      await tester.enterText(find.widgetWithText(TextFormField, 'نام و نام خانوادگی صاحب حساب *'), 'صاحب حساب آزمایشی');
      await tester.enterText(find.widgetWithText(TextFormField, 'شماره شبا (IBAN) با پیشوند IR *'), 'IR550570000000012345678901');

      // Tap Save
      await tester.tap(find.text('ذخیره و اعمال در فرم‌های ثبت‌نام'));
      await tester.pumpAndSettle();

      expect(find.text('اطلاعات کارت واریز آموزشگاه با موفقیت ذخیره شد'), findsOneWidget);

      tester.view.resetPhysicalSize();
    });

    testWidgets('ComprehensiveEnrollmentScreen renders Tab 5 with dynamic card and discount options', (tester) async {
      tester.view.physicalSize = const Size(1800, 2400);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ComprehensiveEnrollmentScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Scroll to Tab 5 if needed, then tap
      final tab5 = find.text('۵. پرداخت و ثبت نهایی');
      await tester.ensureVisible(tab5);
      await tester.pumpAndSettle();
      await tester.tap(tab5);
      await tester.pumpAndSettle();

      // Check Section headers
      expect(find.text('۱۱. پرداخت شهریه و تسویه حساب'), findsOneWidget);
      expect(find.text('۱۲. تخفیف ثبت‌نام و معرف (پویا و اختیاری)'), findsOneWidget);

      // Check dynamic card presence and copy buttons
      expect(find.text('کپی شماره کارت'), findsOneWidget);
      expect(find.text('کپی شبا'), findsOneWidget);

      // Check discount modes
      expect(find.text('بدون تخفیف'), findsOneWidget);
      expect(find.text('کد تخفیف / کوپن'), findsOneWidget);
      expect(find.text('معرف هنرجو'), findsOneWidget);
      expect(find.text('تخفیف دستی مدیریت'), findsOneWidget);

      // Initial discount is 0 (NOT hardcoded 200,000)
      expect(find.text('۰ تومان (بدون تخفیف)'), findsOneWidget);

      // Switch to coupon mode
      await tester.tap(find.text('کد تخفیف / کوپن'));
      await tester.pumpAndSettle();

      expect(find.text('اعمال کد'), findsOneWidget);

      // Enter coupon code SIBAVA
      await tester.enterText(find.widgetWithText(TextFormField, 'کد تخفیف'), 'SIBAVA');
      await tester.tap(find.text('اعمال کد'));
      await tester.pumpAndSettle();

      // Verify discount applied dynamically
      expect(find.textContaining('تخفیف جشنواره سیب'), findsWidgets);
      expect(find.text('حذف تخفیف'), findsOneWidget);

      // Remove discount
      await tester.tap(find.text('حذف تخفیف'));
      await tester.pumpAndSettle();

      expect(find.text('۰ تومان (بدون تخفیف)'), findsOneWidget);

      tester.view.resetPhysicalSize();
    });
  });
}

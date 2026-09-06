import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/finance/data/discounts_repository.dart';
import 'package:acadora_mobile/features/finance/application/discounts_controller.dart';
import 'package:acadora_mobile/features/finance/presentation/discount_management_screen.dart';
import 'package:acadora_mobile/features/branding/data/branding_repository.dart';
import 'package:acadora_mobile/features/branding/application/branding_controller.dart';
import 'package:acadora_mobile/features/branding/presentation/academy_branding_screen.dart';

void main() {
  group('Discount Management & Dynamic Student Label Tests', () {
    test('DiscountsRepository supports full CRUD and calculation rules', () {
      final repo = DiscountsRepository.instance;

      // 1. Add new coupon
      const newCoupon = DiscountCouponModel(
        id: 'test-discount-1',
        code: 'SUMMER50',
        title: 'جشنواره تابستانه',
        discountType: 'percentage',
        value: 50,
        maxDiscountTomans: 500000,
        minTuitionTomans: 1000000,
      );
      repo.addDiscount(newCoupon);

      var found = repo.findActiveCoupon('summer50');
      expect(found, isNotNull);
      expect(found!.code, 'SUMMER50');
      expect(found.calculateDiscount(2000000), 500000); // capped at maxDiscount
      expect(found.calculateDiscount(500000), 0); // below minTuition

      // 2. Update coupon
      final updated = found.copyWith(title: 'جشنواره تابستانه ویژه', value: 30);
      repo.updateDiscount(updated);
      found = repo.findActiveCoupon('SUMMER50');
      expect(found!.title, 'جشنواره تابستانه ویژه');
      expect(found.value, 30);

      // 3. Toggle status
      repo.toggleStatus(found.id);
      expect(repo.findActiveCoupon('SUMMER50'), isNull); // inactive

      // 4. Delete coupon
      repo.deleteDiscount(found.id);
      expect(repo.discounts.any((d) => d.id == 'test-discount-1'), isFalse);
    });

    testWidgets('DiscountManagementScreen renders search, stats banner and discount list', (tester) async {
      DiscountsRepository.seedForTesting([
        const DiscountCouponModel(
          id: 'coupon-sibava',
          code: 'SIBAVA',
          title: 'تخفیف ثبت‌نام آوا',
          discountType: 'percentage',
          value: 20,
        ),
      ]);
      addTearDown(() => DiscountsRepository.resetForTesting());

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: DiscountManagementScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('مدیریت کدهای تخفیف و جشنواره‌ها'), findsOneWidget);
      expect(find.text('تعریف کد تخفیف جدید'), findsOneWidget);
      expect(find.byType(TextField), findsWidgets); // search bar
      expect(find.textContaining('SIBAVA'), findsWidgets);
    });

    testWidgets('AcademyBrandingScreen allows configuring student label', (tester) async {
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AcademyBrandingScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('عنوان و اصطلاح مخاطبان سامانه'), findsOneWidget);
      expect(find.text('هنرجو'), findsWidgets);
      expect(find.text('زبان‌آموز'), findsOneWidget);
      expect(find.text('دانش‌آموز'), findsOneWidget);
      expect(find.text('کارآموز'), findsOneWidget);

      // Tap on 'دانش‌آموز' choice chip
      await tester.tap(find.text('دانش‌آموز'));
      await tester.pumpAndSettle();

      // Verify the text field now contains 'دانش‌آموز'
      expect(find.widgetWithText(TextFormField, 'دانش‌آموز'), findsOneWidget);
    });
  });
}

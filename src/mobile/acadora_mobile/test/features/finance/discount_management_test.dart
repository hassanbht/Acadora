import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/core/network/api_endpoints.dart';
import 'package:acadora_mobile/features/finance/data/discounts_repository.dart';
import 'fake_api_client.dart';
import 'package:acadora_mobile/features/finance/application/discounts_controller.dart';
import 'package:acadora_mobile/features/finance/presentation/discount_management_screen.dart';
import 'package:acadora_mobile/features/branding/data/branding_repository.dart';
import 'package:acadora_mobile/features/branding/application/branding_controller.dart';
import 'package:acadora_mobile/features/branding/presentation/academy_branding_screen.dart';

void main() {
  group('Discount Management & Dynamic Student Label Tests', () {
    setUp(DiscountsRepository.resetForTesting);
    // Phase 6: the repository is server-authoritative — coupons enter/leave the list only after the
    // server accepted the command, carry the server id, and a rejection leaves the list untouched.
    test('DiscountsRepository create/toggle/delete are server-authoritative', () async {
      var toggledActive = false;
      final api = FakeApiClient((method, path, data) {
        if (method == 'GET' && path == ApiEndpoints.coupons) return <dynamic>[];
        if (method == 'POST' && path == ApiEndpoints.coupons) {
          return {
            'id': 'srv-coupon-1',
            'code': data['code'],
            'title': data['title'],
            'discountType': 'Percentage',
            'value': 50,
            'maxDiscountTomans': 500000,
            'minInvoiceAmountTomans': 1000000,
            'isActive': true,
          };
        }
        if (method == 'PUT' && path == ApiEndpoints.toggleCouponActive('srv-coupon-1')) {
          return {'id': 'srv-coupon-1', 'isActive': toggledActive};
        }
        if (method == 'DELETE') return {'message': 'ok'};
        return fakeServerRejection;
      });
      final repo = DiscountsRepository(api);
      await repo.fetchDiscounts();

      const newCoupon = DiscountCouponModel(
        id: '',
        code: 'SUMMER50',
        title: 'جشنواره تابستانه',
        discountType: 'percentage',
        value: 50,
        maxDiscountTomans: 500000,
        minTuitionTomans: 1000000,
      );
      final created = await repo.addDiscount(newCoupon);
      expect(created.isSuccess, isTrue);

      var found = repo.findActiveCoupon('summer50');
      expect(found, isNotNull);
      expect(found!.id, 'srv-coupon-1'); // server id, never a client-made one
      expect(found.calculateDiscount(2000000), 500000); // capped at maxDiscount
      expect(found.calculateDiscount(500000), 0); // below minTuition

      // Edit has no backend endpoint → failure, nothing changes locally.
      final edit = await repo.updateDiscount(found.copyWith(title: 'x', value: 30));
      expect(edit.isFailure, isTrue);
      expect(edit.error.code, 'feature.unavailable');
      expect(repo.findActiveCoupon('SUMMER50')!.value, 50);

      final toggled = await repo.toggleStatus(found.id);
      expect(toggled.isSuccess, isTrue);
      expect(repo.findActiveCoupon('SUMMER50'), isNull); // inactive per server

      final deleted = await repo.deleteDiscount(found.id);
      expect(deleted.isSuccess, isTrue);
      expect(repo.discounts.any((d) => d.id == 'srv-coupon-1'), isFalse);
    });

    test('DiscountsRepository keeps the list unchanged when the server rejects', () async {
      final api = FakeApiClient((method, path, data) {
        if (method == 'GET') {
          return [
            {'id': 'srv-1', 'code': 'KEEP', 'title': 't', 'discountType': 'Fixed', 'value': 1000, 'isActive': true},
          ];
        }
        return fakeServerRejection;
      });
      final repo = DiscountsRepository(api);
      await repo.fetchDiscounts();

      final add = await repo.addDiscount(const DiscountCouponModel(
          id: '', code: 'NEW', title: 'n', discountType: 'fixed', value: 1));
      expect(add.isFailure, isTrue);
      expect(repo.findByCode('NEW'), isNull);

      final toggle = await repo.toggleStatus('srv-1');
      expect(toggle.isFailure, isTrue);
      expect(repo.findActiveCoupon('KEEP'), isNotNull);

      final del = await repo.deleteDiscount('srv-1');
      expect(del.isFailure, isTrue);
      expect(repo.findByCode('KEEP'), isNotNull);

      final validate = await repo.validateCouponOnline('KEEP', 100000);
      expect(validate.isFailure, isTrue); // no local fallback calculation
    });

    test('DiscountsRepository surfaces a failed read instead of faking a list', () async {
      final api = FakeApiClient((method, path, data) => fakeServerRejection);
      final repo = DiscountsRepository(api);
      final res = await repo.fetchDiscounts();
      expect(res.isFailure, isTrue);
      expect(repo.loadError, isNotNull);
      expect(repo.discounts, isEmpty);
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

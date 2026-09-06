import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/manager/presentation/manager_dashboard_screen.dart';
import 'package:acadora_mobile/features/manager/presentation/expense_logger_screen.dart';
import 'package:acadora_mobile/features/manager/presentation/pos_cash_reconciliation_screen.dart';
import 'package:acadora_mobile/features/manager/application/manager_controller.dart';
import 'package:acadora_mobile/features/manager/data/manager_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/core/database/local_database.dart';

class _MockManagerAuthController extends AuthController {
  _MockManagerAuthController()
      : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = const AuthState(activeExperience: 'manager');
  }
}

class _MockStaffAuthController extends AuthController {
  _MockStaffAuthController()
      : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = const AuthState(activeExperience: 'staff');
  }
}

void main() {
  group(
      'App Phase 13 — Operational Manager Dashboard & Financial Reports Tests',
      () {
    testWidgets(
        'ManagerDashboardScreen renders financial revenue for manager/admin',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider
                .overrideWith((ref) => _MockManagerAuthController()),
          ],
          child: const MaterialApp(
            home: ManagerDashboardScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('داشبورد عملیاتی و مالی مدیریت'), findsOneWidget);
      expect(find.text('وصولی امروز آموزشگاه'), findsOneWidget);
      expect(find.text('درآمد ماه جاری (شهریه)'), findsOneWidget);
      expect(find.text('کلاس‌های فعال امروز'), findsOneWidget);
      expect(find.text('غیبت‌های پیگیری‌نشده'), findsOneWidget);
      expect(find.text('ضریب اشغال اتاق‌ها و صندلی‌ها'), findsOneWidget);
    });

    testWidgets(
        'ManagerDashboardScreen hides collection and revenue from staff/secretary profile',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider
                .overrideWith((ref) => _MockStaffAuthController()),
          ],
          child: const MaterialApp(
            home: ManagerDashboardScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Secretary / Staff must NOT see revenue or collection figures
      expect(find.text('وصولی امروز آموزشگاه'), findsNothing);
      expect(find.text('درآمد ماه جاری (شهریه)'), findsNothing);
      expect(find.text('کلاس‌های فعال نوبت امروز'), findsOneWidget);
      expect(find.text('اساتید حاضر در شیفت'), findsOneWidget);
      expect(
          find.textContaining(
              'گزارشات وصولی و درآمد مالی کل آموزشگاه در دسترسی مدیریت قرار دارد'),
          findsOneWidget);
    });

    testWidgets('ExpenseLoggerScreen validates and registers expense document',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ExpenseLoggerScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('ثبت هزینه‌های آموزشگاه و فاکتورها'), findsOneWidget);
      expect(find.text('ثبت سند هزینه جدید'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), '۷۵۰۰۰۰');
      await tester.enterText(
          find.byType(TextFormField).at(1), 'خرید بوم نقاشی ۵۰x۷۰ برای کارگاه');
      await tester.pumpAndSettle();

      await tester.tap(find.text('ضمیمه عکس فاکتور / رسید خرید'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ثبت و تایید سند هزینه'));
      await tester.pumpAndSettle();

      expect(find.text('خرید بوم نقاشی ۵۰x۷۰ برای کارگاه'), findsOneWidget);
    });

    testWidgets(
        'PosCashReconciliationScreen settles daily card reader and cash shift',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: PosCashReconciliationScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('مغایرت‌گیری و تسویه روزانه کارت‌خوان و صندوق'),
          findsOneWidget);
      expect(find.textContaining('POS-01'), findsOneWidget);
      expect(find.text('تراکنش‌های کارت‌خوان (POS)'), findsOneWidget);

      await tester.tap(find.text('بستن شیفت و چاپ گزارش تسویه'));
      await tester.pumpAndSettle();

      expect(find.text('تسویه شده و شیفت بسته شد'), findsOneWidget);
    });
  });
}

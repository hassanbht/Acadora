import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/manager/presentation/manager_dashboard_screen.dart';
import 'package:acadora_mobile/features/manager/presentation/expense_logger_screen.dart';
import 'package:acadora_mobile/features/manager/presentation/pos_cash_reconciliation_screen.dart';
import 'package:acadora_mobile/features/manager/application/manager_controller.dart';
import 'package:acadora_mobile/features/manager/data/manager_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  group('App Phase 13 — Operational Manager Dashboard & Financial Reports Tests', () {
    testWidgets('ManagerDashboardScreen renders operational KPI metrics and alerts', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ManagerDashboardScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('داشبورد عملیاتی و مالی مدیریت'), findsOneWidget);
      expect(find.text('وصولی امروز آموزشگاه'), findsOneWidget);
      expect(find.text('کلاس‌های امروز'), findsOneWidget);
      expect(find.text('غیبت‌های پیگیری‌نشده'), findsOneWidget);
      expect(find.text('ضریب اشغال آتلیه‌ها و سیستم‌ها'), findsOneWidget);
    });

    testWidgets('ExpenseLoggerScreen validates and registers expense document', (tester) async {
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
      await tester.enterText(find.byType(TextFormField).at(1), 'خرید بوم نقاشی ۵۰x۷۰ برای کارگاه');
      await tester.pumpAndSettle();

      await tester.tap(find.text('ضمیمه عکس فاکتور / رسید خرید'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ثبت و تایید سند هزینه'));
      await tester.pumpAndSettle();

      expect(find.text('خرید بوم نقاشی ۵۰x۷۰ برای کارگاه'), findsOneWidget);
    });

    testWidgets('PosCashReconciliationScreen settles daily card reader and cash shift', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: PosCashReconciliationScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('مغایرت‌گیری و تسویه روزانه کارت‌خوان و صندوق'), findsOneWidget);
      expect(find.textContaining('POS-TEP-8841'), findsOneWidget);
      expect(find.text('تراکنش‌های کارت‌خوان (POS)'), findsOneWidget);

      await tester.tap(find.text('بستن شیفت و چاپ گزارش تسویه'));
      await tester.pumpAndSettle();

      expect(find.text('تسویه شده و شیفت بسته شد'), findsOneWidget);
    });
  });
}

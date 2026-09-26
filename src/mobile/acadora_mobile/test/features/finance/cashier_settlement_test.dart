import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/finance/data/cashier_settlement_repository.dart';
import 'package:acadora_mobile/features/finance/presentation/cashier_settlement_report_screen.dart';
import 'fake_api_client.dart';

void main() {
  group('CashierSettlementModel & Repository Tests', () {
    test('CashierSettlementModel serialization & deserialization', () {
      final json = {
        'id': 'set-001',
        'cashierName': 'فاطمه احمدی',
        'branchId': 'br-01',
        'branchName': 'شعبه ونک',
        'jalaliDate': '۱۴۰۵/۰۶/۲۹',
        'cashAmountRials': 10000000,
        'posAmountRials': 50000000,
        'cardToCardAmountRials': 20000000,
        'expectedTotalRials': 80000000,
        'actualSubmittedRials': 80000000,
        'discrepancyRials': 0,
        'status': 'approved',
        'managerNote': 'تایید شد',
      };

      final model = CashierSettlementModel.fromJson(json);
      expect(model.id, equals('set-001'));
      expect(model.cashierName, equals('فاطمه احمدی'));
      expect(model.status, equals(SettlementStatus.approved));
      expect(model.expectedTotalRials, equals(80000000));
      expect(model.discrepancyRials, equals(0));

      final outputJson = model.toJson();
      expect(outputJson['cashierName'], equals('فاطمه احمدی'));
      expect(outputJson['cashAmountRials'], equals(10000000));
    });

    test('CashierSettlementRepository operations are server-authoritative', () async {
      CashierSettlementModel? current;
      final api = FakeApiClient((method, path, data) {
        if (method == 'GET') return <dynamic>[];
        if (method == 'POST') {
          final map = Map<String, dynamic>.from(data as Map);
          map['id'] = 'srv-set-1';
          current = CashierSettlementModel.fromJson(map);
          return {'id': 'srv-set-1', ...current!.toJson(), 'status': 'pending'};
        }
        if (method == 'PUT') {
          final note = data is Map ? data['managerNote']?.toString() : null;
          current = current?.copyWith(status: SettlementStatus.approved, managerNote: note);
          return {'id': current?.id ?? 'srv-set-1', ...(current?.toJson() ?? {}), 'status': 'approved', 'managerNote': note};
        }
        return fakeServerRejection;
      });
      final repo = CashierSettlementRepository(api);

      expect(repo.settlements, isEmpty);

      const newSettlement = CashierSettlementModel(
        id: '',
        cashierName: 'رضا کریمی',
        branchId: 'br-01',
        branchName: 'شعبه مرکزی',
        jalaliDate: '۱۴۰۵/۰۶/۲۹',
        cashAmountRials: 5000000,
        posAmountRials: 15000000,
        cardToCardAmountRials: 0,
        expectedTotalRials: 20000000,
        actualSubmittedRials: 20000000,
        discrepancyRials: 0,
        status: SettlementStatus.pending,
      );

      final addResult = await repo.addSettlement(newSettlement);
      expect(addResult.isSuccess, isTrue);
      expect(repo.settlements.length, equals(1));
      expect(repo.settlements.first.cashierName, equals('رضا کریمی'));

      final approveResult = await repo.approveSettlement('srv-set-1', 'تایید نهایی مدیریت');
      expect(approveResult.isSuccess, isTrue);
      expect(repo.settlements.first.status, equals(SettlementStatus.approved));
      expect(repo.settlements.first.managerNote, equals('تایید نهایی مدیریت'));
    });

    testWidgets('CashierSettlementReportScreen renders settlements and dialog', (tester) async {
      const existing = CashierSettlementModel(
        id: 'test-set-1',
        cashierName: 'مریم حسینی',
        branchId: 'br-01',
        branchName: 'شعبه مرکزی',
        jalaliDate: '۱۴۰۵/۰۶/۲۹',
        cashAmountRials: 10000000,
        posAmountRials: 40000000,
        cardToCardAmountRials: 0,
        expectedTotalRials: 50000000,
        actualSubmittedRials: 50000000,
        discrepancyRials: 0,
        status: SettlementStatus.pending,
      );
      final api = FakeApiClient((method, path, data) {
        if (method == 'GET') return <dynamic>[];
        if (method == 'POST') {
          final map = Map<String, dynamic>.from(data as Map);
          map['id'] = 'test-set-1';
          return map;
        }
        return fakeServerRejection;
      });
      final repo = CashierSettlementRepository(api);
      await repo.addSettlement(const CashierSettlementModel(
        id: 'test-set-1',
        cashierName: 'مریم حسینی',
        branchId: 'br-01',
        branchName: 'شعبه مرکزی',
        jalaliDate: '۱۴۰۵/۰۶/۲۹',
        cashAmountRials: 10000000,
        posAmountRials: 40000000,
        cardToCardAmountRials: 0,
        expectedTotalRials: 50000000,
        actualSubmittedRials: 50000000,
        discrepancyRials: 0,
        status: SettlementStatus.pending,
      ));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cashierSettlementRepositoryProvider.overrideWith((ref) => repo),
          ],
          child: const MaterialApp(
            home: CashierSettlementReportScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('گزارش و تسویه حساب صندوقداران'), findsOneWidget);
      expect(find.text('مریم حسینی'), findsOneWidget);
      expect(find.text('ثبت بستن صندوق'), findsOneWidget);

      // Open new settlement dialog
      await tester.tap(find.text('ثبت بستن صندوق'));
      await tester.pumpAndSettle();

      expect(find.text('ثبت بستن صندوق روزانه'), findsOneWidget);
      expect(find.text('نام صندوقدار / مسئول شیفت *'), findsOneWidget);
    });
  });
}

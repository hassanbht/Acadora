import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/features/manager/data/manager_repository.dart';

void main() {
  group('PosReconciliationModel & Shift Tracking Tests', () {
    test('Calculates system total and discrepancy correctly for active shift', () {
      final model = PosReconciliationModel(
        terminalId: 'POS-01',
        totalPosTransactionsCount: 2,
        totalPosAmountTomans: 3500000,
        totalCashAmountTomans: 500000,
        actualPosSlipAmountTomans: 3500000,
        actualCashCountTomans: 400000, // 100,000 Tomans shortage
        discrepancyTomans: -100000,
        settlementStatusJalali: 'شیفت فعال در حال کار',
        isSettled: false,
        lastSettlementAmountTomans: 12000000,
        lastSettlementJalali: '۱۴۰۵/۰۷/۱۵ ساعت ۱۰:۰۰',
        lastSettlementCashier: 'علی رضایی',
        shiftItems: [
          const ShiftTransactionItem(
            id: 'inv-1',
            invoiceNumber: 'INV-2026-0001',
            studentName: 'سارا محمدی',
            amountTomans: 2000000,
            paymentMethod: 'pos',
            timeJalali: '۱۴۰۵/۰۷/۱۵ ساعت ۱۱:۲۰',
          ),
          const ShiftTransactionItem(
            id: 'inv-2',
            invoiceNumber: 'INV-2026-0002',
            studentName: 'امیر حسینی',
            amountTomans: 1500000,
            paymentMethod: 'pos',
            timeJalali: '۱۴۰۵/۰۷/۱۵ ساعت ۱۲:۱۰',
          ),
          const ShiftTransactionItem(
            id: 'inv-3',
            invoiceNumber: 'INV-2026-0003',
            studentName: 'نگین کریمی',
            amountTomans: 500000,
            paymentMethod: 'cash',
            timeJalali: '۱۴۰۵/۰۷/۱۵ ساعت ۱۲:۴۰',
          ),
        ],
      );

      expect(model.systemTotalAmountTomans, 4000000);
      expect(model.actualTotalAmountTomans, 3900000);
      expect(model.discrepancyTomans, -100000);
      expect(model.shiftItems.length, 3);
      expect(model.lastSettlementAmountTomans, 12000000);
      expect(model.lastSettlementJalali, '۱۴۰۵/۰۷/۱۵ ساعت ۱۰:۰۰');
      expect(model.lastSettlementCashier, 'علی رضایی');
    });

    test('Zero shift expected amounts when no transactions after settlement', () {
      final cleanModel = PosReconciliationModel(
        terminalId: 'POS-01',
        totalPosTransactionsCount: 0,
        totalPosAmountTomans: 0,
        totalCashAmountTomans: 0,
        actualPosSlipAmountTomans: 0,
        actualCashCountTomans: 0,
        discrepancyTomans: 0,
        settlementStatusJalali: 'شیفت جاری فعال (بدون تراکنش جدید پس از تسویه)',
        isSettled: false,
        lastSettlementAmountTomans: 8500000,
        lastSettlementJalali: '۱۴۰۵/۰۷/۱۵ ساعت ۱۴:۳۰',
        lastSettlementCashier: 'مدیر شیفت',
        shiftItems: const [],
      );

      expect(cleanModel.systemTotalAmountTomans, 0);
      expect(cleanModel.actualTotalAmountTomans, 0);
      expect(cleanModel.discrepancyTomans, 0);
      expect(cleanModel.shiftItems, isEmpty);
    });
  });
}

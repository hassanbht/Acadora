import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/core/network/api_endpoints.dart';
import 'package:acadora_mobile/features/finance/data/payment_repository.dart';
import 'package:acadora_mobile/features/finance/presentation/invoices_and_wallet_screen.dart';
import 'fake_api_client.dart';

void main() {
  group('Invoice Receipt Upload and Manual Payment Tests', () {
    test('PaymentRepository.submitManualReceipt sends correct payload to API',
        () async {
      late FakeApiClient fakeApi;
      fakeApi = FakeApiClient((method, path, data) {
        if (path == ApiEndpoints.manualReceipts && method == 'POST') {
          return {
            'id': 'receipt-123',
            'status': 'PendingApproval',
            'trackingNumber': data['trackingNumber'],
          };
        }
        throw UnimplementedError('Unhandled $method $path');
      });

      final repo = PaymentRepository(fakeApi);
      final result = await repo.submitManualReceipt(
        invoiceId: 'inv-456',
        billingAccountId: 'bill-789',
        studentPersonId: 'std-101',
        amountRials: 5000000,
        trackingNumber: 'TRK-998877',
        receiptAttachmentPath: 'https://storage.acadora.ir/receipts/pos_slip.jpg',
        cardLast4Digits: '6037',
        notes: 'پرداخت بابت شهریه دوره انیمیشن',
      );

      expect(result.isSuccess, isTrue);
      expect(fakeApi.calls.length, equals(1));
      final call = fakeApi.calls.first;
      expect(call.method, equals('POST'));
      expect(call.path, equals(ApiEndpoints.manualReceipts));
      expect(call.data['invoiceId'], equals('inv-456'));
      expect(call.data['billingAccountId'], equals('bill-789'));
      expect(call.data['studentPersonId'], equals('std-101'));
      expect(call.data['amountRials'], equals(5000000));
      expect(call.data['trackingNumber'], equals('TRK-998877'));
      expect(call.data['receiptAttachmentPath'],
          equals('https://storage.acadora.ir/receipts/pos_slip.jpg'));
      expect(call.data['cardLast4Digits'], equals('6037'));
      expect(call.data['notes'], equals('پرداخت بابت شهریه دوره انیمیشن'));
    });

    test('InvoiceModel supports billingAccountId and copyWith', () {
      final invoice = InvoiceModel(
        id: 'inv-1',
        invoiceNumber: 'INV-100',
        studentPersonId: 'std-1',
        billingAccountId: 'bill-1',
        totalAmountTomans: 250000,
        paidAmountTomans: 0,
        remainingAmountTomans: 250000,
        status: 'Issued',
        dueDate: '1405-07-01',
      );

      expect(invoice.billingAccountId, equals('bill-1'));

      final updated = invoice.copyWith(
        receiptFileName: 'receipt_pos.jpg',
        receiptImageUrl: 'https://storage.acadora.ir/receipts/receipt_pos.jpg',
        receiptTrackingNumber: 'TRK-1234',
      );

      expect(updated.billingAccountId, equals('bill-1'));
      expect(updated.receiptFileName, equals('receipt_pos.jpg'));
      expect(updated.receiptTrackingNumber, equals('TRK-1234'));
      expect(updated.receiptImageUrl,
          equals('https://storage.acadora.ir/receipts/receipt_pos.jpg'));
    });

    testWidgets('InvoicesAndWalletScreen renders attach receipt button and opens dialog',
        (tester) async {
      final testInvoice = InvoiceModel(
        id: 'inv-test-1',
        title: 'شهریه دوره نقاشی دیجیتال',
        invoiceNumber: 'INV-2026-01',
        studentPersonId: 'std-test-1',
        billingAccountId: 'bill-test-1',
        totalAmountTomans: 500000,
        paidAmountTomans: 0,
        remainingAmountTomans: 500000,
        status: 'Issued',
        dueDate: '1405/07/15',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            invoicesListProvider.overrideWith((ref) => [testInvoice]),
            walletBalanceProvider.overrideWith((ref) => 100000),
          ],
          child: const MaterialApp(
            home: InvoicesAndWalletScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Ensure invoice is rendered
      expect(find.text('شهریه دوره نقاشی دیجیتال'), findsOneWidget);
      expect(find.text('الصاق عکس فیش / رسید واریز'), findsOneWidget);

      // Tap on attach receipt button to open dialog
      await tester.tap(find.text('الصاق عکس فیش / رسید واریز'));
      await tester.pumpAndSettle();

      // Verify the new Upload Receipt dialog is displayed
      expect(find.text('الصاق فیش واریز / رسید بانکی'), findsOneWidget);
      expect(find.text('انتخاب عکس یا فایل رسید پرداخت'), findsOneWidget);
      expect(find.text('انتخاب فایل از دستگاه'), findsOneWidget);
      expect(find.text('شماره پیگیری / کد ارجاع رسید *'), findsOneWidget);
      expect(find.text('۴ رقم آخر کارت پرداخت‌کننده (اختیاری)'), findsOneWidget);
      expect(find.text('یادداشت یا توضیحات پرداخت (اختیاری)'), findsOneWidget);
      expect(find.text('ثبت و ارسال فیش'), findsOneWidget);
      expect(find.text('انصراف'), findsOneWidget);

      // Tap Cancel to close dialog
      await tester.tap(find.text('انصراف'));
      await tester.pumpAndSettle();

      expect(find.text('الصاق فیش واریز / رسید بانکی'), findsNothing);
    });
  });
}

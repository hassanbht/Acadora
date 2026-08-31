import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/features/finance/application/payment_controller.dart';
import 'package:acadora_mobile/features/finance/data/payment_repository.dart';
import 'package:acadora_mobile/features/finance/presentation/widgets/payping_payment_sheet.dart';

class MockPaymentRepository extends PaymentRepository {
  MockPaymentRepository() : super(ApiClient());

  @override
  Future<Result<PaymentInitiationModel>> initiateOnlinePayment({
    required int amountTomans,
    String? invoiceId,
    String? payerMobile,
    String? description,
    String gateway = 'PayPing',
    String? callbackUrl,
    String? apiKey,
    String? idempotencyKey,
  }) async {
    return Result.success(PaymentInitiationModel(
      paymentCode: '01K2YQYESEQGNMCVFPQ9VC96YF',
      authority: '01K2YQYESEQGNMCVFPQ9VC96YF',
      redirectUrl: 'https://api.payping.ir/v3/pay/start/01K2YQYESEQGNMCVFPQ9VC96YF',
      amountTomans: amountTomans,
      amountRials: amountTomans * 10,
      gateway: gateway,
      idempotencyKey: idempotencyKey ?? 'TEST-KEY',
      message: 'موفق',
    ));
  }

  @override
  Future<Result<PaymentVerificationModel>> verifyOnlinePayment({
    required String paymentCode,
    required String refId,
    required int amountTomans,
    String? apiKey,
    String? idempotencyKey,
  }) async {
    return Result.success(PaymentVerificationModel(
      isSuccess: true,
      trackingCode: 'TRK-987654',
      referenceId: paymentCode,
      cardNumberMasked: '۶۰۳۷-۹۹**-****-۱۲۳۴',
      paidAmountTomans: amountTomans,
      status: 'Verified',
      message: 'موفق',
    ));
  }
}

void main() {
  group('PayPing v3 Mobile Feature Tests', () {
    test('PaymentInitiationModel deserializes correctly from PayPing v3 format', () {
      final json = {
        'paymentCode': '01K2YQYESEQGNMCVFPQ9VC96YF',
        'authority': '01K2YQYESEQGNMCVFPQ9VC96YF',
        'url': 'https://api.payping.ir/v3/pay/start/01K2YQYESEQGNMCVFPQ9VC96YF',
        'amountTomans': 250000,
        'amountRials': 2500000,
        'gateway': 'PayPing',
        'idempotencyKey': 'IDEMP-12345',
        'message': 'دستور پرداخت با موفقیت ایجاد شد',
      };

      final model = PaymentInitiationModel.fromJson(json);

      expect(model.paymentCode, '01K2YQYESEQGNMCVFPQ9VC96YF');
      expect(model.authority, '01K2YQYESEQGNMCVFPQ9VC96YF');
      expect(model.amountTomans, 250000);
      expect(model.amountRials, 2500000);
      expect(model.gateway, 'PayPing');
    });

    test('PaymentVerificationModel deserializes correctly from PayPing v3 verify format', () {
      final json = {
        'isSuccess': true,
        'trackingCode': 'TRK-987654',
        'referenceId': 'REF-112233',
        'cardNumberMasked': '۶۰۳۷-۹۹**-****-۱۲۳۴',
        'paidAmountTomans': 250000,
        'status': 'Verified',
        'message': 'تراکنش با موفقیت تأیید شد',
      };

      final model = PaymentVerificationModel.fromJson(json);

      expect(model.isSuccess, true);
      expect(model.trackingCode, 'TRK-987654');
      expect(model.cardNumberMasked, '۶۰۳۷-۹۹**-****-۱۲۳۴');
      expect(model.paidAmountTomans, 250000);
      expect(model.status, 'Verified');
    });

    test('PaymentRepository initiate and verify online payment executes successfully', () async {
      final apiClient = ApiClient();
      final repository = PaymentRepository(apiClient);

      // Initiate
      final initResult = await repository.initiateOnlinePayment(
        amountTomans: 150000,
        invoiceId: 'inv-test-01',
        description: 'شهریه نقاشی پاییز',
      );

      expect(initResult.isSuccess, true);
      expect(initResult.value.amountTomans, 150000);
      expect(initResult.value.paymentCode.isNotEmpty, true);
      expect(initResult.value.redirectUrl.contains(initResult.value.paymentCode), true);

      // Verify
      final verifyResult = await repository.verifyOnlinePayment(
        paymentCode: initResult.value.paymentCode,
        refId: 'TRK-001122',
        amountTomans: 150000,
      );

      expect(verifyResult.isSuccess, true);
      expect(verifyResult.value.isSuccess, true);
      expect(verifyResult.value.trackingCode, 'TRK-001122');
      expect(verifyResult.value.paidAmountTomans, 150000);
    });

    test('PaymentController state transitions correctly during full payment lifecycle', () async {
      final apiClient = ApiClient();
      final repository = PaymentRepository(apiClient);
      final controller = PaymentController(repository);

      expect(controller.state.status, PaymentProcessStatus.idle);

      // 1. Initiate
      final initData = await controller.initiateOnlinePayment(
        amountTomans: 300000,
        description: 'شهریه ترم تابستان',
      );

      expect(initData, isNotNull);
      expect(controller.state.status, PaymentProcessStatus.redirecting);
      expect(controller.state.initiation, isNotNull);

      // 2. Verify
      final verifData = await controller.verifyPayment(
        paymentCode: initData!.paymentCode,
        refId: 'TRK-SIM-8877',
        amountTomans: 300000,
      );

      expect(verifData, isNotNull);
      expect(controller.state.status, PaymentProcessStatus.success);
      expect(controller.state.isSuccess, true);
      expect(controller.state.verification?.trackingCode, 'TRK-SIM-8877');

      // 3. Reset
      controller.reset();
      expect(controller.state.status, PaymentProcessStatus.idle);
      expect(controller.state.initiation, isNull);
    });

    testWidgets('PayPingPaymentSheet renders UI and transitions to success receipt', (tester) async {
      bool successCallbackCalled = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            paymentRepositoryProvider.overrideWithValue(MockPaymentRepository()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    PayPingPaymentSheet.show(
                      context,
                      amountTomans: 500000,
                      title: 'شهریه کلاس انیمیشن سه‌بعدی',
                      studentName: 'کیان محمدی',
                      invoiceId: 'INV-9090',
                      onPaymentSuccess: () {
                        successCallbackCalled = true;
                      },
                    );
                  },
                  child: const Text('پرداخت'),
                ),
              ),
            ),
          ),
        ),
      );

      // Open sheet
      await tester.tap(find.text('پرداخت'));
      await tester.pumpAndSettle();

      // Assert Review Screen contents
      expect(find.text('درگاه پرداخت اینترنتی پی‌پینگ'), findsOneWidget);
      expect(find.text('نسخه پروتکل امن PayPing API v3'), findsOneWidget);
      expect(find.text('شاپرک'), findsOneWidget);
      expect(find.text('شهریه کلاس انیمیشن سه‌بعدی'), findsOneWidget);
      expect(find.text('کیان محمدی'), findsOneWidget);
      expect(find.text('INV-9090'), findsOneWidget);
      expect(find.text('انتقال به درگاه پرداخت پی‌پینگ'), findsOneWidget);

      // Tap pay button
      await tester.tap(find.text('انتقال به درگاه پرداخت پی‌پینگ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      // Assert Success Receipt Screen
      expect(find.text('پرداخت با موفقیت انجام شد'), findsOneWidget);
      expect(find.text('رسید پرداخت الکترونیک از طریق درگاه پی‌پینگ'), findsOneWidget);
      expect(find.text('کد رهگیری پی‌پینگ:'), findsOneWidget);
      expect(find.text('کارت پرداخت‌کننده:'), findsOneWidget);
      expect(find.text('تکمیل فرآیند و بازگشت'), findsOneWidget);
      expect(successCallbackCalled, true);
    });
  });
}

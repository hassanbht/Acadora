import 'package:acadora_mobile/core/jalali_utils.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/features/finance/application/payment_controller.dart';
import 'package:acadora_mobile/features/finance/data/payment_repository.dart';
import 'package:acadora_mobile/features/finance/presentation/widgets/payping_payment_sheet.dart';
import 'package:acadora_mobile/features/registration/application/checkout_controller.dart';
import 'package:acadora_mobile/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Payment server double: initiate returns a real-looking attempt; verify answers pending until the gateway "paid".
class _FakePaymentServer extends ApiClient {
  bool gatewayPaid = false;
  final List<String> paths = [];

  @override
  Future<Result<T>> postWithHeaders<T>(String path, {dynamic data, required Map<String, String> headers, required T Function(dynamic json) fromJson}) async {
    paths.add(path);
    return Result.success(fromJson({
      'transactionId': 't-1', 'paymentCode': 'TK-1', 'redirectUrl': 'https://api.test/api/v1/finance/payments/sizpay/start?token=TK-1',
      'amountRials': 5000000, 'gateway': 'SizPay', 'paymentState': 'PaymentPending',
    }));
  }

  @override
  Future<Result<T>> post<T>(String path, {dynamic data, required T Function(dynamic json) fromJson}) async {
    paths.add(path);
    return Result.success(fromJson({
      'paymentState': gatewayPaid ? 'PaymentSucceeded' : 'PaymentPending', 'amountRials': 5000000,
      'trackingCode': gatewayPaid ? 'TR-TK-1' : null, 'registrationStatus': gatewayPaid ? 'Approved' : 'PendingPayment',
    }));
  }
}

void main() {
  // Phase 4: rewritten. The previous tests asserted the insecure behaviour this phase removes — the repository
  // returned a locally simulated "initiated/verified" payment when the server call failed, and the sheet showed a
  // success receipt ~800 ms after initiation without ever opening the gateway (a fabricated reference was "verified").
  group('Online payment — server is the only source of payment success (Phase 4)', () {
    test('model parsing still works for the server contract', () {
      final model = PaymentInitiationModel.fromJson({
        'paymentCode': 'PC-1', 'authority': 'PC-1', 'url': 'https://gw/start/PC-1', 'amountTomans': 250000, 'amountRials': 2500000,
        'gateway': 'PayPing', 'idempotencyKey': 'IDEMP-1', 'message': 'ok',
      });
      expect(model.paymentCode, 'PC-1');
      expect(model.amountRials, 2500000);
      final verification = PaymentVerificationModel.fromJson({'isSuccess': true, 'trackingCode': 'TRK', 'paidAmountTomans': 250000, 'status': 'Verified'});
      expect(verification.isSuccess, isTrue);
    });

    test('a failed server call is a failure — no simulated initiation or verification', () async {
      final repository = PaymentRepository(ApiClient()); // test_offline: every call fails
      final init = await repository.initiateOnlinePayment(amountTomans: 150000, idempotencyKey: 'IDEMP-PAY-1', invoiceId: 'inv-1');
      expect(init.isFailure, isTrue);
      final verify = await repository.verifyOnlinePayment(paymentCode: 'PC-1', refId: 'TRK-FAKE', amountTomans: 150000, idempotencyKey: 'IDEMP-VERF-1');
      expect(verify.isFailure, isTrue);

      final controller = PaymentController(repository);
      expect(await controller.initiateOnlinePayment(amountTomans: 300000, invoiceId: 'inv-1'), isNull);
      expect(controller.state.isSuccess, isFalse);
    });

    test('rule 8: a retried attempt reuses the same idempotency key (never a clock-derived new one)', () async {
      final repository = PaymentRepository(ApiClient()); // test_offline: every call fails
      final controller = PaymentController(repository);

      await controller.initiateOnlinePayment(amountTomans: 300000, invoiceId: 'inv-1');
      final firstKey = controller.state.idempotencyKey;
      expect(firstKey, isNotNull);
      expect(firstKey, startsWith('IDEMP-PAY-'));
      // Connectivity failure keeps the key: the retry must be the same logical command.
      expect(controller.state.idempotencyKey, firstKey);

      await controller.initiateOnlinePayment(amountTomans: 300000, invoiceId: 'inv-1');
      expect(controller.state.idempotencyKey, firstKey);

      await controller.verifyPayment(paymentCode: 'PC-1', refId: 'TRK', amountTomans: 300000);
      final verifyKey = controller.state.verifyIdempotencyKey;
      expect(verifyKey, isNotNull);
      await controller.verifyPayment(paymentCode: 'PC-1', refId: 'TRK', amountTomans: 300000);
      expect(controller.state.verifyIdempotencyKey, verifyKey);
    });

    testWidgets('the sheet opens the gateway and shows success only after the server verified it', (tester) async {
      final api = _FakePaymentServer();
      final launched = <Uri>[];
      var finished = false;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          paymentUrlLauncherProvider.overrideWithValue((uri) async {
            launched.add(uri);
            return true;
          }),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => PayPingPaymentSheet.show(context, amountTomans: 1, title: 'شهریه', invoiceId: 'inv-1', onPaymentSuccess: () => finished = true),
                child: const Text('pay'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('pay'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('checkout-start')));
      await tester.pumpAndSettle();

      expect(launched.single.toString(), contains('sizpay/start?token=TK-1'));
      expect(find.text('${JalaliUtils.formatNumber(500000)} toman'), findsOneWidget); // server amount (the client asked for 1 toman)
      expect(find.byKey(const Key('checkout-succeeded')), findsNothing);

      // Not paid yet at the gateway → still pending, never "success".
      await tester.tap(find.byKey(const Key('checkout-check')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('checkout-succeeded')), findsNothing);

      api.gatewayPaid = true;
      await tester.tap(find.byKey(const Key('checkout-check')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('checkout-succeeded')), findsOneWidget);
      expect(find.text('Tracking code: TR-TK-1'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(finished, isTrue);
    });
  });
}

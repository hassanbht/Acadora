import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/core/session/user_session_reset.dart';
import 'package:acadora_mobile/features/registration/application/checkout_controller.dart';
import 'package:acadora_mobile/features/registration/application/registration_detail_controller.dart';
import 'package:acadora_mobile/features/registration/application/registration_wizard_controller.dart';
import 'package:acadora_mobile/features/registration/data/registration_repository.dart';
import 'package:acadora_mobile/features/registration/presentation/enrollment_detail_screen.dart';
import 'package:acadora_mobile/features/registration/presentation/registration_detail_screen.dart';
import 'package:acadora_mobile/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Scriptable server double for the Phase 4 registration/payment calls.
class _Server extends ApiClient {
  final List<({String path, dynamic data, Map<String, String>? headers})> calls = [];
  AppError? initiateError;
  AppError? verifyError;
  String verifyState = 'PaymentPending';
  List<String> actions = const ['view', 'pay', 'cancel', 'view_invoice'];
  Map<String, dynamic>? contract;

  Map<String, dynamic> registration() => {
        'id': 'reg-9',
        'registrationNumber': 'REG-1405-0009',
        'status': 'PendingPayment',
        'registeredAtUtc': '2026-09-26T08:00:00Z',
        'student': {'id': 's9', 'fullName': 'فرزند دوم', 'studentNumber': 'S-000042'},
        'class': {'id': 'c9', 'title': 'کلاس نقاشی'},
        'course': {'id': 'k9', 'title': 'نقاشی'},
        'level': {'id': 'l9', 'title': 'مقدماتی'},
        'department': {'id': 'd9', 'name': 'هنرهای تجسمی'},
        'branch': {'id': 'b9', 'name': 'شعبه غرب'},
        'teacher': {'id': 't9', 'fullName': 'استاد رنگ'},
        'schedule': [
          {'dayOfWeek': 'Saturday', 'startTime': '16:00', 'endTime': '18:00'}
        ],
        'pricing': {'basePriceRials': 80000000, 'registrationFeeRials': 5000000, 'materialFeeRials': 3000000, 'subtotalRials': 88000000, 'discountRials': 8000000, 'finalAmountRials': 80000000},
        'discount': {'kind': 'Sibling', 'percent': 10, 'source': 'siblings:s8', 'amountRials': 8000000},
        'paymentPlan': {'plan': 'Full', 'installmentCount': 1},
        'paymentState': 'Issued',
        'invoice': {
          'id': 'inv-9', 'invoiceNumber': 'INV-1405-0009', 'status': 'Issued', 'totalRials': 80000000, 'paidRials': 0, 'refundedRials': 0, 'remainingRials': 80000000,
          'billedTo': {'ownerType': 'Family', 'ownerPersonId': 'g9'}, 'installments': <dynamic>[]
        },
        'payer': {'id': 'g9', 'fullName': 'ولی خانواده', 'kind': 'Guardian'},
        'enrollment': null,
        'contract': contract,
        'allowedActions': actions,
        'history': [
          {'atUtc': '2026-09-26T08:00:00Z', 'to': 'Draft', 'note': 'created'},
          {'atUtc': '2026-09-26T08:00:01Z', 'from': 'Draft', 'to': 'PendingPayment', 'note': 'invoice_issued'},
        ],
      };

  @override
  Future<Result<T>> get<T>(String path, {Map<String, dynamic>? queryParameters, required T Function(dynamic json) fromJson}) async {
    calls.add((path: path, data: queryParameters, headers: null));
    if (path == '/api/v1/registrations/reg-9') return Result.success(fromJson(registration()));
    if (path.startsWith('/api/v1/enrollment-views/')) {
      return Result.success(fromJson({
        'id': 'e1', 'status': 'Confirmed', 'course': {'title': 'نقاشی'}, 'level': {'title': 'مقدماتی'}, 'class': {'title': 'کلاس نقاشی'},
        'branch': {'name': 'شعبه غرب'}, 'teacher': {'fullName': 'استاد رنگ'}, 'schedule': <dynamic>[],
        'attendance': {'recorded': 4, 'present': 3, 'late': 1, 'absent': 0, 'plannedSessions': 12, 'heldSessions': 4},
        'registration': {'id': 'reg-9', 'registrationNumber': 'REG-1405-0009'}, 'financial': null,
      }));
    }
    return Result.failure(const AppError(code: 'http.not_found', message: 'x'));
  }

  @override
  Future<Result<T>> postWithHeaders<T>(String path, {dynamic data, required Map<String, String> headers, required T Function(dynamic json) fromJson}) async {
    calls.add((path: path, data: data, headers: headers));
    if (initiateError != null) return Result.failure(initiateError!);
    return Result.success(fromJson({'transactionId': 'tx-1', 'paymentCode': 'PC-1', 'redirectUrl': 'https://gw.test/start/PC-1', 'amountRials': 80000000}));
  }

  @override
  Future<Result<T>> post<T>(String path, {dynamic data, required T Function(dynamic json) fromJson}) async {
    calls.add((path: path, data: data, headers: null));
    if (path.endsWith('/verify')) {
      if (verifyError != null) return Result.failure(verifyError!);
      return Result.success(fromJson({'paymentState': verifyState, 'amountRials': 80000000, 'registrationStatus': verifyState == 'PaymentSucceeded' ? 'Approved' : 'PendingPayment'}));
    }
    return Result.success(fromJson(registration()));
  }

  List<Map<String, String>> get initiateHeaders => calls.where((c) => c.headers != null).map((c) => c.headers!).toList();
}

Widget _host(ApiClient api, Widget home, {List<Uri>? launched}) => ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        paymentUrlLauncherProvider.overrideWithValue((uri) async {
          launched?.add(uri);
          return true;
        }),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 4 — checkout states follow the server', () {
    late _Server api;
    late ProviderContainer container;
    late List<Uri> launched;

    setUp(() {
      api = _Server();
      launched = [];
      container = ProviderContainer(overrides: [
        apiClientProvider.overrideWithValue(api),
        paymentUrlLauncherProvider.overrideWithValue((uri) async {
          launched.add(uri);
          return true;
        }),
      ]);
      container.listen(checkoutControllerProvider('inv-9'), (_, __) {});
    });
    tearDown(() => container.dispose());

    CheckoutController c() => container.read(checkoutControllerProvider('inv-9').notifier);
    CheckoutState s() => container.read(checkoutControllerProvider('inv-9'));

    test('initiate sends only invoice + key, opens the gateway, pending until the server says succeeded', () async {
      expect(s().status, CheckoutStatus.paymentRequired);
      await c().start();
      expect(s().status, CheckoutStatus.paymentPending);
      expect(launched.single.toString(), 'https://gw.test/start/PC-1');
      final sent = api.calls.firstWhere((x) => x.path.endsWith('/initiate')).data as Map;
      expect(sent.keys.toSet(), {'invoiceId', 'idempotencyKey'}); // never an amount
      await c().checkStatus();
      expect(s().status, CheckoutStatus.paymentPending);
      api.verifyState = 'PaymentSucceeded';
      await c().checkStatus();
      expect(s().status, CheckoutStatus.paymentSucceeded);
      expect(s().enrollmentConfirmed, isTrue);
    });

    test('server failure → PaymentFailed; retry is a new attempt with a new idempotency key', () async {
      await c().start();
      api.verifyError = const AppError(code: 'payment.failed', message: 'x');
      await c().checkStatus();
      expect(s().status, CheckoutStatus.paymentFailed);
      api.verifyError = null;
      await c().retry();
      final keys = api.initiateHeaders.map((h) => h['Idempotency-Key']).toList();
      expect(keys.length, 2);
      expect(keys[0], isNot(keys[1]));
    });

    test('network failure keeps the key (server replays); expired/already-paid/contract map to their states', () async {
      api.initiateError = const AppError(code: 'network.timeout', message: 'x');
      await c().start();
      expect(s().status, CheckoutStatus.paymentRequired);
      api.initiateError = null;
      await c().start();
      final keys = api.initiateHeaders.map((h) => h['Idempotency-Key']).toList();
      expect(keys[0], keys[1]);

      api.verifyState = 'PaymentExpired';
      await c().checkStatus();
      expect(s().status, CheckoutStatus.paymentExpired);

      final other = container.read(checkoutControllerProvider('inv-x').notifier);
      api.initiateError = const AppError(code: 'payment.already_paid_or_not_payable', message: 'x');
      await other.start();
      expect(container.read(checkoutControllerProvider('inv-x')).status, CheckoutStatus.alreadyPaid);
      api.initiateError = const AppError(code: 'contract.signature_required', message: 'x');
      await other.retry();
      expect(container.read(checkoutControllerProvider('inv-x')).status, CheckoutStatus.blocked);
      api.initiateError = const AppError(code: 'payment.pending_exists', message: 'x', details: {'paymentCode': 'PC-OLD'});
      await other.retry();
      expect(container.read(checkoutControllerProvider('inv-x')).status, CheckoutStatus.paymentPending);
      expect(container.read(checkoutControllerProvider('inv-x')).paymentCode, 'PC-OLD');
    });
  });

  group('Phase 4 — registration detail shows server data and only server-offered actions', () {
    testWidgets('guardian: pay + cancel offered; no edit/approve; discount/payer/student number from the server', (tester) async {
      tester.view.physicalSize = const Size(1080, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final api = _Server();
      final launched = <Uri>[];
      await tester.pumpWidget(_host(api, const RegistrationDetailScreen(registrationId: 'reg-9'), launched: launched));
      await tester.pumpAndSettle();

      expect(find.textContaining('S-000042'), findsOneWidget);
      expect(find.textContaining('Sibling discount'), findsOneWidget);
      expect(find.textContaining('ولی خانواده'), findsOneWidget); // billed to the family payer
      expect(find.byKey(const Key('reg-action-pay')), findsOneWidget);
      expect(find.byKey(const Key('reg-action-cancel')), findsOneWidget);
      expect(find.byKey(const Key('reg-action-edit')), findsNothing);
      expect(find.byKey(const Key('reg-action-approve')), findsNothing);
      expect(find.byKey(const Key('reg-action-sign')), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('reg-action-pay')));
      await tester.tap(find.byKey(const Key('reg-action-pay')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('checkout-start')));
      await tester.pumpAndSettle();
      expect(launched, isNotEmpty);
    });

    testWidgets('unsigned contract: sign offered, pay not offered by the server', (tester) async {
      tester.view.physicalSize = const Size(1080, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final api = _Server()
        ..actions = const ['view', 'cancel', 'sign_contract', 'decline_contract', 'view_invoice']
        ..contract = {'id': 'ct-1', 'status': 'PendingSignature', 'templateVersion': 2};
      await tester.pumpWidget(_host(api, const RegistrationDetailScreen(registrationId: 'reg-9')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reg-action-sign')), findsOneWidget);
      expect(find.byKey(const Key('reg-action-pay')), findsNothing);
      expect(find.text('Awaiting signature'), findsOneWidget);
      expect(find.text('Template version: 2'), findsOneWidget);
    });

    testWidgets('enrollment detail: attendance from the server; financial hidden when the server omits it', (tester) async {
      final api = _Server();
      await tester.pumpWidget(_host(api, const EnrollmentDetailScreen(enrollmentId: 'e1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Present 3'), findsOneWidget);
      expect(find.byKey(const Key('enr-financial-hidden')), findsOneWidget);
      expect(find.textContaining('REG-1405-0009'), findsOneWidget);
    });
  });

  group('Phase 4 — user switch and commands', () {
    test('logout / user switch drops registration detail, checkout and enrollment views of the previous user', () async {
      final api = _Server();
      final container = ProviderContainer(overrides: [
        apiClientProvider.overrideWithValue(api),
        paymentUrlLauncherProvider.overrideWithValue((uri) async => true),
        localDatabaseProvider.overrideWithValue(LocalAppDatabase(AppDatabase(NativeDatabase.memory()))),
      ]);
      addTearDown(container.dispose);
      container.listen(registrationDetailControllerProvider('reg-9'), (_, __) {});
      container.listen(checkoutControllerProvider('inv-9'), (_, __) {});
      await Future<void>.delayed(Duration.zero);
      await container.read(checkoutControllerProvider('inv-9').notifier).start();
      expect(container.read(checkoutControllerProvider('inv-9')).paymentCode, 'PC-1');
      expect(container.read(registrationDetailControllerProvider('reg-9')).detail?.invoiceNumber, 'INV-1405-0009');

      final reset = Provider((ref) => () => resetUserScopedState(ref));
      container.read(reset)();

      expect(container.read(checkoutControllerProvider('inv-9')).paymentCode, isNull);
      expect(container.read(checkoutControllerProvider('inv-9')).status, CheckoutStatus.paymentRequired);
      expect(container.read(registrationDetailControllerProvider('reg-9')).detail, isNull); // reloading from the server, nothing cached
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    test('wizard sends the referral code as a selection — never a discount or amount', () async {
      final container = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(_Server())]);
      addTearDown(container.dispose);
      container.listen(registrationWizardControllerProvider, (_, __) {});
      final c = container.read(registrationWizardControllerProvider.notifier);
      c.selectStudent(const RegistrationStudentOption(personId: 's9', fullName: 'x'));
      c.selectClass('c9');
      c.setReferral('REF-FAMILY');
      final command = c.buildCommand();
      expect(command['referralCode'], 'REF-FAMILY');
      expect(command.keys.where((k) => k.toLowerCase().contains('discount') || k.toLowerCase().contains('amount') || k.toLowerCase().contains('percent')), isEmpty);
    });
  });
}

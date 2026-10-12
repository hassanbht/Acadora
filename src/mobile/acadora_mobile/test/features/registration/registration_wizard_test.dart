import 'dart:async';

import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/core/session/user_session_reset.dart';
import 'package:acadora_mobile/features/registration/application/registration_wizard_controller.dart';
import 'package:acadora_mobile/features/registration/presentation/registration_wizard_screen.dart';
import 'package:acadora_mobile/l10n/app_localizations_en.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fake server for the Registration API: records requests, answers with configurable results.
class _FakeRegistrationApi extends ApiClient {
  final List<({String path, dynamic data, Map<String, String>? headers})> requests = [];
  AppError? submitError;
  Completer<void>? holdSubmit;

  static Map<String, dynamic> quoteJson({int finalRials = 88000000, bool full = false}) => {
        'eligible': true,
        'issues': <dynamic>[],
        'capacity': 10,
        'availableSeats': full ? 0 : 4,
        'isFull': full,
        'pricing': {
          'basePriceRials': 80000000,
          'registrationFeeRials': 5000000,
          'materialFeeRials': 3000000,
          'subtotalRials': 88000000,
          'discountRials': 88000000 - finalRials,
          'finalAmountRials': finalRials,
          'amountDueNowRials': finalRials,
          'remainingAfterFirstPaymentRials': 0,
          'plan': 'Full',
          'installments': <dynamic>[],
        },
        'pricingError': null,
      };

  static Map<String, dynamic> detailJson(String status) => {
        'id': 'reg-1',
        'registrationNumber': 'REG-1405-ABCD1234',
        'status': status,
        'student': {'id': 's1', 'fullName': 'هنرجو الف'},
        'class': {'id': 'c1', 'title': 'کلاس الف'},
        'course': {'id': 'k1', 'title': 'عکاسی'},
        'branch': {'id': 'b1', 'name': 'شعبه الف'},
        'pricing': {'finalAmountRials': 88000000, 'discountRials': 0},
        'paymentState': 'Issued',
        'invoice': {'id': 'inv-1', 'invoiceNumber': 'INV-1405-0001', 'remainingRials': 88000000, 'installments': <dynamic>[]},
        'enrollment': null,
        'waitlist': null,
      };

  Map<String, dynamic>? customQuote;

  @override
  Future<Result<T>> get<T>(String path, {Map<String, dynamic>? queryParameters, required T Function(dynamic json) fromJson}) async {
    requests.add((path: path, data: queryParameters, headers: null));
    if (path.endsWith('/catalog/branches')) return Result.success(fromJson([{'id': 'b1', 'name': 'شعبه الف'}]));
    if (path.endsWith('/catalog/classes')) {
      return Result.success(fromJson([
        {
          'id': 'class-1',
          'title': 'کلاس الف',
          'status': 'Open',
          'courseTitle': 'عکاسی',
          'levelTitle': 'مقدماتی',
          'branchName': 'شعبه الف',
          'capacity': 10,
          'availableSeats': 5,
          'isFull': false,
          'priceRials': 75000000,
        }
      ]));
    }
    if (path == '/api/v1/me/guardian') {
      return Result.success(fromJson({'children': [{'studentPersonId': 'child-1', 'fullName': 'فرزند یک'}]}));
    }
    return Result.success(fromJson(<dynamic>[]));
  }

  @override
  Future<Result<T>> post<T>(String path, {dynamic data, required T Function(dynamic json) fromJson}) async {
    requests.add((path: path, data: data, headers: null));
    if (path.endsWith('/quote')) return Result.success(fromJson(customQuote ?? quoteJson()));
    return Result.success(fromJson(detailJson('Cancelled')));
  }

  @override
  Future<Result<T>> postWithHeaders<T>(String path, {dynamic data, required Map<String, String> headers, required T Function(dynamic json) fromJson}) async {
    requests.add((path: path, data: data, headers: headers));
    if (holdSubmit != null) await holdSubmit!.future;
    if (submitError != null) return Result.failure(submitError!);
    return Result.success(fromJson(detailJson('PendingPayment')));
  }

  List<Map<String, String>> get submitHeaders => requests.where((r) => r.headers != null).map((r) => r.headers!).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeRegistrationApi api;
  late ProviderContainer container;

  setUp(() {
    api = _FakeRegistrationApi();
    container = ProviderContainer(overrides: [
      apiClientProvider.overrideWithValue(api),
      localDatabaseProvider.overrideWithValue(LocalAppDatabase(AppDatabase(NativeDatabase.memory()))),
    ]);
  });
  tearDown(() => container.dispose());

  RegistrationWizardController controller() => container.read(registrationWizardControllerProvider.notifier);
  RegistrationWizardState state() => container.read(registrationWizardControllerProvider);

  Future<void> prepareStaffSelection() async {
    container.listen(registrationWizardControllerProvider, (_, __) {}); // keep the autoDispose provider alive
    await controller().start(RegistrationMode.staff);
    controller().useNewStudent(true);
    controller().updateNewStudent(firstName: 'نیما', lastName: 'تازه');
    controller().selectClass('class-1');
  }

  group('Phase 3 — registration wizard (server is the authority)', () {
    test('the command carries selections only — never a price, final amount or installment amount', () async {
      await prepareStaffSelection();
      controller().setPaymentPlan('Installments', installments: 3);
      final command = controller().buildCommand();
      expect(command['classGroupId'], 'class-1');
      expect(command.keys.where((k) => k.toLowerCase().contains('price') || k.toLowerCase().contains('amount') || k == 'finalPayableRials'), isEmpty);
      expect(command['installmentCount'], 3);
    });

    test('displayed price comes from the server quote', () async {
      await prepareStaffSelection();
      await controller().requestQuote();
      expect(api.requests.any((r) => r.path == '/api/v1/registrations/quote'), isTrue);
      expect(state().quote!.finalAmountRials, 88000000);
      expect(state().quote!.basePriceRials, 80000000);
      // Changing a selection invalidates the server quote (must be re-requested, never recomputed locally).
      controller().setCoupon('OFF10');
      expect(state().quote, isNull);
    });

    test('server quote with 0 base price falls back to class or course approved tuition', () async {
      await prepareStaffSelection();
      await controller().selectCourse('course-1');
      controller().selectClass('class-1');
      api.customQuote = {
        'eligible': true,
        'issues': <dynamic>[],
        'capacity': 10,
        'availableSeats': 4,
        'isFull': false,
        'pricing': {
          'basePriceRials': 0,
          'registrationFeeRials': 0,
          'materialFeeRials': 0,
          'subtotalRials': 0,
          'discountRials': 0,
          'finalAmountRials': 0,
          'amountDueNowRials': 0,
          'remainingAfterFirstPaymentRials': 0,
          'plan': 'Full',
          'installments': <dynamic>[],
        },
        'pricingError': null,
      };
      await controller().requestQuote();
      expect(state().quote, isNotNull);
      expect(state().quote!.basePriceRials, 75000000);
      expect(state().quote!.finalAmountRials, 75000000);
    });

    test('submit sends an Idempotency-Key, a retry of the same command reuses it, a changed command gets a new one', () async {
      await prepareStaffSelection();
      api.submitError = const AppError(code: 'network.timeout', message: 'timeout');
      await controller().submit();
      await controller().submit();
      api.submitError = null;
      controller().setNotes('ساعت عصر');
      await controller().submit();

      final keys = api.submitHeaders.map((h) => h['Idempotency-Key']).toList();
      expect(keys.length, 3);
      expect(keys[0], isNotNull);
      expect(keys[1], keys[0]);
      expect(keys[2], isNot(keys[0]));
      expect(state().status, RegistrationUiStatus.success);
      expect(state().result!.isPendingPayment, isTrue);
      expect(state().result!.invoiceNumber, 'INV-1405-0001');
    });

    test('a double tap while submitting sends one request', () async {
      await prepareStaffSelection();
      api.holdSubmit = Completer<void>();
      final first = controller().submit();
      final second = controller().submit();
      api.holdSubmit!.complete();
      await Future.wait([first, second]);
      expect(api.submitHeaders.length, 1);
    });

    test('server errors map to the §58 UI states and localized business messages', () async {
      await prepareStaffSelection();
      final l = AppLocalizationsEn();
      final cases = <String, RegistrationUiStatus>{
        'registration.class_full': RegistrationUiStatus.classFull,
        'auth.forbidden': RegistrationUiStatus.forbidden,
        'registration.student_not_found': RegistrationUiStatus.notFound,
        'registration.period_closed': RegistrationUiStatus.businessError,
        'registration.already_submitted': RegistrationUiStatus.businessError,
        'registration.guardian_required': RegistrationUiStatus.validationError,
      };
      for (final entry in cases.entries) {
        api.submitError = AppError(code: entry.key, message: 'server message');
        controller().setNotes(entry.key); // new command → new key, each case is independent
        await controller().submit();
        expect(state().status, entry.value, reason: entry.key);
      }
      expect(registrationErrorText(l, const AppError(code: 'registration.class_full', message: 'x')), l.reg_err_class_full);
      expect(registrationErrorText(l, const AppError(code: 'registration.already_submitted', message: 'x')), l.reg_err_already_submitted);
      expect(registrationErrorText(l, const AppError(code: 'registration.placement_required', message: 'x')), l.reg_err_placement_required);
      // Unknown business code → the server's own useful message, not a generic error.
      expect(registrationErrorText(l, const AppError(code: 'registration.something_new', message: 'پیام سرور')), 'پیام سرور');
    });

    test('client mirrors conditional rules for UX: minor new student needs a guardian before submit', () async {
      await prepareStaffSelection();
      controller().updateNewStudent(birthDateUtc: DateTime.utc(DateTime.now().year - 9, 1, 1));
      await controller().submit();
      expect(state().error?.code, 'registration.guardian_required');
      expect(api.submitHeaders, isEmpty); // nothing sent
      controller().updateGuardian(firstName: 'مادر', lastName: 'تازه', mobile: '09121112233');
      await controller().submit();
      expect(api.submitHeaders.length, 1);
      expect((api.requests.last.data as Map)['guardian'], isNotNull);
    });

    test('guardian mode lists linked children and registers only the chosen child (no new student)', () async {
      container.listen(registrationWizardControllerProvider, (_, __) {});
      await controller().start(RegistrationMode.guardian);
      expect(state().studentResults.single.personId, 'child-1');
      controller().selectStudent(state().studentResults.single);
      controller().selectClass('class-1');
      final command = controller().buildCommand();
      expect(command['studentPersonId'], 'child-1');
      expect(command.containsKey('newStudent'), isFalse);
    });

    test('user switch clears the previous user\'s student, class, price, invoice and payment state', () async {
      await prepareStaffSelection();
      await controller().requestQuote();
      await controller().submit();
      expect(state().result, isNotNull);

      final reset = Provider((ref) => () => resetUserScopedState(ref));
      container.read(reset)();

      final fresh = state();
      expect(fresh.result, isNull);
      expect(fresh.quote, isNull);
      expect(fresh.selectedClassId, isNull);
      expect(fresh.newFirstName, isEmpty);
      expect(fresh.idempotencyKey, isNull);
      // The reset re-creates other session controllers (e.g. the parent controller) that load asynchronously;
      // let that settle before the test container is disposed.
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
  });
}

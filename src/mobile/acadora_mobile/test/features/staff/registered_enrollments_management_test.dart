import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/features/staff/data/staff_repository.dart';
import 'package:acadora_mobile/features/staff/presentation/screens/registered_enrollments_screen.dart';
import 'package:acadora_mobile/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Server double: registrations list, detail with server-computed actions, and the edit endpoint.
class _FakeRegistrationsServer extends ApiClient {
  final List<({String method, String path, dynamic data})> calls = [];
  String notes = 'یادداشت اولیه';

  Map<String, dynamic> detail() => {
        'id': 'reg-1',
        'registrationNumber': 'REG-1405-0001',
        'status': 'PendingPayment',
        'student': {'id': 's1', 'fullName': 'آوا کاظمی', 'studentNumber': 'S-000001'},
        'class': {'id': 'c1', 'title': 'کلاس تصویرسازی'},
        'course': {'id': 'k1', 'title': 'هنر دیجیتال'},
        'branch': {'id': 'b1', 'name': 'شعبه مرکزی'},
        'pricing': {'basePriceRials': 30000000, 'finalAmountRials': 30000000, 'discountRials': 0, 'subtotalRials': 30000000},
        'discount': {'kind': 'None'},
        'paymentPlan': {'plan': 'Full', 'installmentCount': 1},
        'paymentState': 'Issued',
        'invoice': {'id': 'inv-1', 'invoiceNumber': 'INV-1405-0001', 'status': 'Issued', 'totalRials': 30000000, 'paidRials': 0, 'remainingRials': 30000000, 'installments': <dynamic>[]},
        'notes': notes,
        'allowedActions': ['view', 'cancel', 'edit', 'view_invoice'],
        'history': [
          {'atUtc': '2026-09-26T08:00:00Z', 'to': 'Draft', 'note': 'created'},
        ],
      };

  @override
  Future<Result<T>> get<T>(String path, {Map<String, dynamic>? queryParameters, required T Function(dynamic json) fromJson}) async {
    calls.add((method: 'GET', path: path, data: queryParameters));
    if (path == '/api/v1/registrations') {
      return Result.success(fromJson({
        'items': [
          {'id': 'reg-1', 'registrationNumber': 'REG-1405-0001', 'status': 'PendingPayment', 'courseTitle': 'هنر دیجیتال', 'classTitle': 'کلاس تصویرسازی', 'finalAmountRials': 30000000, 'createdAtUtc': '2026-09-26T08:00:00Z'},
        ],
        'nextCursor': null,
      }));
    }
    if (path == '/api/v1/registrations/reg-1') return Result.success(fromJson(detail()));
    return Result.failure(const AppError(code: 'http.not_found', message: 'x'));
  }

  @override
  Future<Result<T>> put<T>(String path, {dynamic data, required T Function(dynamic json) fromJson}) async {
    calls.add((method: 'PUT', path: path, data: data));
    notes = (data as Map)['notes'] as String;
    return Result.success(fromJson(detail()));
  }
}

Widget _app(ApiClient api) => ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(api)],
      child: const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RegisteredEnrollmentsScreen(),
      ),
    );

void main() {
  // Phase 4 (P9): rewritten. The old tests edited the legacy in-memory "registered form" and asserted a local
  // "edited successfully" dialog although nothing reached the server. The screen is now a server-backed list; editing
  // happens in the Registration Detail screen through PUT /api/v1/registrations/{id}.
  group('RegisteredEnrollmentsScreen — server-backed registrations (Phase 4)', () {
    setUp(() {
      StaffRepository.resetForTesting();
    });

    testWidgets('lists registrations from the server and opens the server detail', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final api = _FakeRegistrationsServer();
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();

      expect(find.textContaining('REG-1405-0001'), findsOneWidget);
      expect(api.calls.any((c) => c.method == 'GET' && c.path == '/api/v1/registrations'), isTrue);

      await tester.tap(find.textContaining('کلاس تصویرسازی').first);
      await tester.pumpAndSettle();
      expect(find.text('Registration details'), findsOneWidget);
      expect(find.textContaining('S-000001'), findsOneWidget);
      expect(find.byKey(const Key('reg-action-edit')), findsOneWidget); // server offered "edit"
      expect(find.byKey(const Key('reg-action-approve')), findsNothing); // not offered → not shown
    });

    testWidgets('editing notes goes to the server (PUT) and shows the server state', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final api = _FakeRegistrationsServer();
      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('کلاس تصویرسازی').first);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('reg-action-edit')));
      await tester.tap(find.byKey(const Key('reg-action-edit')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('reg-edit-notes')), 'کلاس عصر ترجیح داده شد');
      await tester.tap(find.byKey(const Key('reg-edit-save')));
      await tester.pumpAndSettle();

      final put = api.calls.singleWhere((c) => c.method == 'PUT');
      expect(put.path, '/api/v1/registrations/reg-1');
      expect(put.data, {'notes': 'کلاس عصر ترجیح داده شد'}); // only the editable field — never price/class/discount
      expect(find.text('Changes saved on the server'), findsOneWidget);
      expect(find.text('کلاس عصر ترجیح داده شد'), findsOneWidget); // re-read from the server
    });

    test('the legacy local-only edit no longer reports a fake save', () async {
      final result = await StaffRepository(ApiClient()).updateRegistration(ComprehensiveRegistrationModel(
        id: 'legacy-1',
        trackingCode: 'REG-1405-1001',
        studentFullName: 'آوا کاظمی',
        fatherName: '',
        studentNationalCode: '0010345671',
        studentBirthDateJalali: '',
        homeAddress: '',
        landlinePhone: '',
        mobilePhone: '09123456789',
        referralSources: const [],
        motivation: '',
        healthAndAllergies: '',
        livingSituation: '',
        classId: 'cls-1',
        courseTitle: 'x',
        teacherName: 'y',
        scheduleDays: '',
        scheduleHours: '',
        tuitionFeeTomans: 1,
        discountTomans: 0,
        finalPayableTomans: 1,
        paymentMethod: 'pos',
        paymentRefNumber: '',
        parentName: '',
        parentNationalCode: '',
        parentSignatureBase64: null,
        rulesAccepted: true,
        conductAccepted: true,
        sha256IntegrityHash: '',
        isSigned: false,
        signedAtJalali: '',
      ));
      expect(result.isFailure, isTrue);
      expect(result.error.code, 'registration.legacy_edit_retired');
    });
  });
}

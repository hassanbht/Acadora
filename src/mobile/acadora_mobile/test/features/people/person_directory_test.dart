import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/features/people/application/person_directory_controller.dart';
import 'package:acadora_mobile/features/people/data/person_repository.dart';
import 'package:acadora_mobile/features/people/presentation/person_directory_screen.dart';
import 'package:acadora_mobile/features/people/presentation/person_edit_dialog.dart';
import 'package:acadora_mobile/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePersonApiClient extends ApiClient {
  final List<({String method, String path, dynamic data})> calls = [];

  Map<String, dynamic> samplePersonDetail = {
    'id': 'person-1',
    'type': 'Student',
    'firstName': 'سارا',
    'lastName': 'احمدی',
    'fullName': 'سارا احمدی',
    'nationalCode': '0010345671',
    'mobile': '09123456789',
    'birthDateUtc': '2015-05-10T00:00:00Z',
    'email': 'sara@example.com',
    'address': 'تهران، خیابان ولیعصر',
    'emergencyContact': '09120000000 (پدر)',
    'studentNumber': 'STU-1001',
    'studentStatus': 'Active',
    'loginUsername': 'sara_ahmadi',
    'canEdit': true,
    'relatives': [
      {
        'id': 'person-2',
        'fullName': 'رضا احمدی',
        'type': 'Guardian',
        'relationship': 'پدر',
      }
    ],
    'registrations': [
      {
        'id': 'reg-1',
        'registrationNumber': 'REG-1405-0010',
        'status': 'Approved',
        'courseTitle': 'نقاشی دیجیتال مقدماتی',
        'classTitle': 'کلاس شنبه‌ها',
        'createdAtUtc': '2026-09-01T10:00:00Z',
      }
    ],
  };

  @override
  Future<Result<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    required T Function(dynamic json) fromJson,
  }) async {
    calls.add((method: 'GET', path: path, data: queryParameters));

    if (path == '/api/v1/persons') {
      final regOnly = queryParameters?['registeredOnly'] == true;
      final type = queryParameters?['type'];
      return Result.success(fromJson({
        'items': [
          {
            'id': 'person-1',
            'type': 'Student',
            'firstName': 'سارا',
            'lastName': 'احمدی',
            'fullName': 'سارا احمدی',
            'nationalCodeLast4': '5678',
            'mobile': '09123456789',
            'studentNumber': 'STU-1001',
            'registrationCount': 1,
            'lastRegisteredAtUtc': '2026-09-01T10:00:00Z',
          },
          if (!regOnly && type != 'Student')
            {
              'id': 'person-2',
              'type': 'Guardian',
              'firstName': 'رضا',
              'lastName': 'احمدی',
              'fullName': 'رضا احمدی',
              'nationalCodeLast4': '1122',
              'mobile': '09120000000',
              'registrationCount': 0,
            },
        ],
        'page': 1,
        'pageSize': 30,
        'total': regOnly ? 1 : 2,
      }));
    }

    if (path == '/api/v1/persons/person-1') {
      return Result.success(fromJson(samplePersonDetail));
    }

    return Result.failure(const AppError(code: 'http.not_found', message: 'یافت نشد'));
  }

  @override
  Future<Result<T>> put<T>(
    String path, {
    dynamic data,
    required T Function(dynamic json) fromJson,
  }) async {
    calls.add((method: 'PUT', path: path, data: data));
    if (path == '/api/v1/persons/person-1') {
      final map = data as Map<String, dynamic>;
      samplePersonDetail = {
        ...samplePersonDetail,
        if (map['firstName'] != null) 'firstName': map['firstName'],
        if (map['lastName'] != null) 'lastName': map['lastName'],
        if (map['firstName'] != null && map['lastName'] != null)
          'fullName': '${map['firstName']} ${map['lastName']}',
        if (map['mobile'] != null) 'mobile': map['mobile'],
        if (map['nationalCode'] != null) 'nationalCode': map['nationalCode'],
        if (map['address'] != null) 'address': map['address'],
      };
      return Result.success(fromJson(samplePersonDetail));
    }
    return Result.failure(const AppError(code: 'http.bad_request', message: 'خطا در ویرایش'));
  }
}

Widget _wrap(Widget child, ApiClient api) => ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
      ],
      child: MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('fa'), Locale('en')],
        home: child,
      ),
    );

void main() {
  group('PersonRepository & Directory Tests', () {
    test('PersonRepository.list parses items and query parameters', () async {
      final fakeApi = _FakePersonApiClient();
      final repo = PersonRepository(fakeApi);

      final res = await repo.list(type: 'Student', registeredOnly: true);
      expect(res.isSuccess, isTrue);
      final page = res.value;
      expect(page.items.length, 1);
      expect(page.items.first.fullName, 'سارا احمدی');
      expect(page.items.first.nationalCodeLast4, '5678');
      expect(page.items.first.studentNumber, 'STU-1001');

      final lastCall = fakeApi.calls.last;
      expect(lastCall.path, '/api/v1/persons');
      expect((lastCall.data as Map)['type'], 'Student');
      expect((lastCall.data as Map)['registeredOnly'], isTrue);
    });

    test('PersonRepository.get parses full person detail and relations', () async {
      final fakeApi = _FakePersonApiClient();
      final repo = PersonRepository(fakeApi);

      final res = await repo.get('person-1');
      expect(res.isSuccess, isTrue);
      final detail = res.value;
      expect(detail.id, 'person-1');
      expect(detail.fullName, 'سارا احمدی');
      expect(detail.canEdit, isTrue);
      expect(detail.relatives.length, 1);
      expect(detail.relatives.first.relationship, 'پدر');
      expect(detail.registrations.length, 1);
      expect(detail.registrations.first.registrationNumber, 'REG-1405-0010');
    });

    test('PersonRepository.update sends PUT payload to server', () async {
      final fakeApi = _FakePersonApiClient();
      final repo = PersonRepository(fakeApi);

      final res = await repo.update(
        'person-1',
        const UpdatePersonCommand(
          firstName: 'سارا',
          lastName: 'کمالی',
          mobile: '09129998877',
        ),
      );
      expect(res.isSuccess, isTrue);
      expect(res.value.fullName, 'سارا کمالی');

      final lastCall = fakeApi.calls.last;
      expect(lastCall.method, 'PUT');
      expect(lastCall.path, '/api/v1/persons/person-1');
      final data = lastCall.data as Map<String, dynamic>;
      expect(data['lastName'], 'کمالی');
      expect(data['mobile'], '09129998877');
    });

    testWidgets('PersonDirectoryScreen renders list, filter chips, and shows details',
        (tester) async {
      final fakeApi = _FakePersonApiClient();

      await tester.pumpWidget(_wrap(const PersonDirectoryScreen(), fakeApi));
      await tester.pumpAndSettle();

      // Check title and items
      expect(find.text('بانک اطلاعات اشخاص (Person)'), findsOneWidget);
      expect(find.text('سارا احمدی'), findsOneWidget);
      expect(find.text('رضا احمدی'), findsOneWidget);

      // Tap on Registered Only chip
      final registeredChip = find.text('ثبت‌نام‌شده‌ها');
      expect(registeredChip, findsOneWidget);
      await tester.tap(registeredChip);
      await tester.pumpAndSettle();

      // Only registered student should be displayed now
      expect(find.text('سارا احمدی'), findsOneWidget);
      expect(find.text('رضا احمدی'), findsNothing);

      // Tap on Sara Ahmadi card to open details
      await tester.tap(find.text('سارا احمدی'));
      await tester.pumpAndSettle();

      // Detail bottom sheet should show full details
      expect(find.text('ویرایش'), findsOneWidget);

      // Scroll down inside bottom sheet to view relatives and registrations
      await tester.drag(find.byType(ListView).last, const Offset(0, -400));
      await tester.pumpAndSettle();

      expect(find.textContaining('نسبت: پدر'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.textContaining('نقاشی دیجیتال مقدماتی'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining('نقاشی دیجیتال مقدماتی'), findsOneWidget);
      expect(find.textContaining('REG-1405-0010'), findsOneWidget);
    });

    testWidgets('PersonEditDialog loads data and submits valid edit to server',
        (tester) async {
      final fakeApi = _FakePersonApiClient();

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => PersonEditDialog.show(ctx, 'person-1'),
                  child: const Text('Open Dialog'),
                ),
              ),
            ),
          ),
          fakeApi,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      // Dialog is open with pre-filled inputs
      expect(find.textContaining('ویرایش مشخصات فردی'), findsOneWidget);
      expect(find.text('سارا'), findsOneWidget);
      expect(find.text('احمدی'), findsOneWidget);

      // Enter new last name
      final lastNameField = find.widgetWithText(TextFormField, 'نام خانوادگی *');
      await tester.enterText(lastNameField, 'نوری');
      await tester.pumpAndSettle();

      // Tap Save button
      final saveBtn = find.text('ذخیره تغییرات');
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Verify PUT call was made to server
      final putCalls = fakeApi.calls.where((c) => c.method == 'PUT').toList();
      expect(putCalls.length, 1);
      expect((putCalls.first.data as Map)['lastName'], 'نوری');
      expect(find.text('اطلاعات هویتی شخص با موفقیت در سرور ذخیره شد'), findsOneWidget);
    });
  });
}

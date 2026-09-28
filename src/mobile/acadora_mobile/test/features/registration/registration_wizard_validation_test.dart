import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/features/registration/application/registration_wizard_controller.dart';
import 'package:acadora_mobile/features/registration/data/registration_repository.dart';
import 'package:acadora_mobile/features/registration/presentation/registration_wizard_screen.dart';
import 'package:acadora_mobile/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApiClient extends ApiClient {
  @override
  Future<Result<T>> get<T>(String path, {Map<String, dynamic>? queryParameters, required T Function(dynamic json) fromJson}) async {
    if (path.endsWith('/catalog/branches')) {
      return Result.success(fromJson([
        {'id': 'b1', 'name': 'شعبه مرکزی', 'code': 'CEN', 'isActive': true}
      ]));
    }
    return Result.success(fromJson([]));
  }

  @override
  Future<Result<T>> post<T>(String path, {dynamic data, required T Function(dynamic json) fromJson}) async {
    return Result.success(fromJson({}));
  }
}

Widget _host(Widget child) => ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(_FakeApiClient()),
      ],
      child: MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );

void main() {
  group('RegistrationWizardScreen National Code & Mobile Validation Tests', () {
    testWidgets('rejects continue when new student names are empty', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_host(const RegistrationWizardScreen(mode: RegistrationMode.staff)));
      await tester.pumpAndSettle();

      // Switch to new student
      await tester.tap(find.byIcon(Icons.person_add));
      await tester.pumpAndSettle();

      // Tap continue ('ادامه')
      await tester.tap(find.byKey(const Key('reg-wizard-continue')).first);
      await tester.pumpAndSettle();

      // Should show warning SnackBar
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('نام'), findsWidgets);
    });

    testWidgets('rejects continue when national code is invalid', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_host(const RegistrationWizardScreen(mode: RegistrationMode.staff)));
      await tester.pumpAndSettle();

      // Switch to new student
      await tester.tap(find.byIcon(Icons.person_add));
      await tester.pumpAndSettle();

      // Enter names
      final textFields = find.byType(TextFormField);
      await tester.enterText(textFields.at(0), 'علی');
      await tester.enterText(textFields.at(1), 'محمدی');

      // Enter invalid national code (e.g. 12345)
      await tester.enterText(textFields.at(3), '12345');
      await tester.pumpAndSettle();

      // Tap continue ('ادامه')
      await tester.tap(find.byKey(const Key('reg-wizard-continue')).first);
      await tester.pumpAndSettle();

      // Should show SnackBar with national code error
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('کد ملی'), findsWidgets);
    });

    testWidgets('rejects continue when mobile is invalid', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_host(const RegistrationWizardScreen(mode: RegistrationMode.staff)));
      await tester.pumpAndSettle();

      // Switch to new student
      await tester.tap(find.byIcon(Icons.person_add));
      await tester.pumpAndSettle();

      // Enter names
      final textFields = find.byType(TextFormField);
      await tester.enterText(textFields.at(0), 'علی');
      await tester.enterText(textFields.at(1), 'محمدی');

      // Enter invalid mobile (e.g. 0912)
      await tester.enterText(textFields.at(2), '0912');
      await tester.pumpAndSettle();

      // Tap continue ('ادامه')
      await tester.tap(find.byKey(const Key('reg-wizard-continue')).first);
      await tester.pumpAndSettle();

      // Should show SnackBar with mobile error
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('شماره همراه'), findsWidgets);
    });
  });
}

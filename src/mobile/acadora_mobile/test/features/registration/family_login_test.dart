import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/features/auth/presentation/change_password_screen.dart';
import 'package:acadora_mobile/features/registration/data/registration_repository.dart';
import 'package:acadora_mobile/features/registration/presentation/registration_wizard_screen.dart';
import 'package:acadora_mobile/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child, {List<Override> overrides = const []}) => ProviderScope(
      overrides: overrides,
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

class _InitialPasswordAuthController extends AuthController {
  _InitialPasswordAuthController() : super(AuthRepository(ApiClient())) {
    state = AuthState(
      activeExperience: 'parent',
      isInitialPassword: true,
      mustChangePassword: true,
      session: AuthSessionResult(
        accessToken: 't',
        refreshToken: 'r',
        user: SessionUserModel.fromJson(const {'userId': 'u1', 'fullName': 'مریم', 'role': 'Guardian'}),
        tenant: TenantContextModel.fromJson(const {'tenantId': 't1'}),
        isInitialPassword: true,
        mustChangePassword: true,
      ),
    );
  }
}

void main() {
  test('registration detail parses the family logins returned for staff', () {
    final detail = RegistrationDetail.fromJson({
      'id': 'r1',
      'familyLogins': [
        {'role': 'Student', 'fullName': 'سارا', 'username': '0012345679', 'isNew': true, 'initialPassword': '123456'},
        {'role': 'Guardian', 'fullName': 'مریم', 'username': '09121112233', 'isNew': false, 'initialPassword': null},
      ],
    });

    expect(detail.familyLogins, hasLength(2));
    expect(detail.familyLogins.first.initialPassword, '123456');
    expect(detail.familyLogins.last.isGuardian, isTrue);
    expect(detail.familyLogins.last.initialPassword, isNull);
  });

  test('login response flags mustChangePassword', () {
    final session = AuthSessionResult.fromJson({'accessToken': 'a', 'isInitialPassword': true, 'mustChangePassword': true});
    expect(session.mustChangePassword, isTrue);
    expect(AuthSessionResult.fromJson({'accessToken': 'a'}).mustChangePassword, isFalse);
  });

  testWidgets('family logins card shows each username, and the initial password only for new accounts', (tester) async {
    await tester.pumpWidget(_app(const Scaffold(
      body: FamilyLoginsCard(logins: [
        FamilyLogin(role: 'Student', fullName: 'سارا', username: '09121112233', isNew: true, initialPassword: '123456'),
        FamilyLogin(role: 'Guardian', fullName: 'مریم', username: '09124445566'),
      ]),
    )));

    expect(find.textContaining('۰۹۱۲۱۱۱۲۲۳۳'), findsOneWidget);
    expect(find.textContaining('۱۲۳۴۵۶'), findsOneWidget);
    expect(find.textContaining('۰۹۱۲۴۴۴۵۵۶۶'), findsOneWidget);
    expect(find.text('حساب از قبل وجود دارد؛ رمز فعلی خودش'), findsOneWidget);
  });

  testWidgets('forced change-password screen has no back button, only sign-out', (tester) async {
    await tester.pumpWidget(_app(
      const ChangePasswordScreen(forced: true),
      overrides: [authControllerProvider.overrideWith((ref) => _InitialPasswordAuthController())],
    ));
    await tester.pumpAndSettle();

    expect(find.byType(BackButton), findsNothing);
    expect(find.byKey(const Key('forced-password-logout')), findsOneWidget);
    expect(find.text('تعیین رمز شخصی'), findsOneWidget);
  });
}

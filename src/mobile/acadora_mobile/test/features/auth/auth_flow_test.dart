import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:acadora_mobile/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/auth/presentation/otp_login_screen.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/data/models/api_response.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:drift/native.dart';

void main() {
  group('App Phase 2 — Auth Flow & Profile Switcher Tests', () {
    testWidgets('OtpLoginScreen renders username/password input and tabs',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            locale: Locale('fa'),
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: [Locale('fa'), Locale('en')],
            home: OtpLoginScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('سامانه یکپارچه'), findsOneWidget);
      expect(find.text('موبایل یا کد ملی (نام کاربری)'), findsOneWidget);
      expect(find.text('Password (کلمه عبور)'), findsOneWidget);
      expect(find.text('ورود به سامانه'), findsOneWidget);
      // Tabs are now "login" and "register" (labels carry padding spaces).
      expect(find.byType(Tab), findsNWidgets(2));
      expect(
          find.descendant(
              of: find.byType(TabBar), matching: find.textContaining('ورود')),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(TabBar), matching: find.textContaining('ثبت نام')),
          findsOneWidget);
    });

    test(
        'AuthController enforces strict role isolation and allows kiosk only for staff/admin',
        () {
      final client = ApiClient();
      final database = LocalAppDatabase(AppDatabase(NativeDatabase.memory()));
      final repository = AuthRepository(client, database);
      final controller = AuthController(repository);

      // Unauthenticated default is parent with only ['parent'] allowed
      expect(controller.state.activeExperience, 'parent');
      expect(controller.state.allowedExperiences, ['parent']);

      // Trying to switch to teacher/student without authorization fails
      final switchedToTeacher = controller.switchExperience('teacher');
      expect(switchedToTeacher, false);
      expect(controller.state.activeExperience, 'parent');

      // Admin / Staff can switch between staff and kiosk
      final adminSession = AuthSessionResult(
        accessToken: 'token',
        refreshToken: 'refresh',
        user: SessionUserModel(
          userId: 'admin-1',
          fullName: 'مدیر ارشد',
          phoneNumber: '09120000000',
          role: 'admin',
          capabilities: ['*'],
        ),
        tenant: TenantContextModel(
          tenantId: 'tenant-1',
          brandName: '',
        ),
      );

      controller.state = controller.state.copyWith(
        session: adminSession,
        activeExperience: 'staff',
      );

      expect(controller.state.allowedExperiences, contains('kiosk'));
      expect(controller.state.allowedExperiences, contains('staff'));
      expect(controller.state.allowedExperiences, isNot(contains('student')));
      expect(controller.state.allowedExperiences, isNot(contains('teacher')));

      final switchedToKiosk = controller.switchExperience('kiosk');
      expect(switchedToKiosk, true);
      expect(controller.state.activeExperience, 'kiosk');

      final switchedBack = controller.switchExperience('staff');
      expect(switchedBack, true);
      expect(controller.state.activeExperience, 'staff');

      controller.logout();
      expect(controller.state.isAuthenticated, false);
    });

    test('AuthSessionResult parses user capabilities correctly', () {
      final session = AuthSessionResult(
        accessToken: 'access-123',
        refreshToken: 'refresh-456',
        user: SessionUserModel(
          userId: 'user-789',
          fullName: 'استاد احمدی',
          phoneNumber: '09121112233',
          capabilities: ['attendance.finalize', 'session.read'],
        ),
        tenant: TenantContextModel(
          tenantId: 'tenant-001',
          brandName: 'آکادمی هنر پویا',
        ),
      );

      expect(session.user.capabilities, contains('attendance.finalize'));
      expect(session.tenant.brandName, 'آکادمی هنر پویا');
    });
  });
}

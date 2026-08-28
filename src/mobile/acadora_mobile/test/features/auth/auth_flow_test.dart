import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
    testWidgets('OtpLoginScreen renders username/password input and tabs', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: OtpLoginScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('سامانه یکپارچه آکادورا'), findsOneWidget);
      expect(find.text('Username (نام کاربری)'), findsOneWidget);
      expect(find.text('Password (کلمه عبور)'), findsOneWidget);
      expect(find.text('ورود به سامانه'), findsOneWidget);
      expect(find.text('نام کاربری و رمز'), findsOneWidget);
      expect(find.text('کد تایید پیامکی'), findsOneWidget);
    });

    test('AuthController updates active experience upon role switch', () {
      final client = ApiClient();
      final database = LocalAppDatabase(AppDatabase(NativeDatabase.memory()));
      final repository = AuthRepository(client, database);
      final controller = AuthController(repository);

      expect(controller.state.activeExperience, 'parent');

      controller.switchExperience('teacher');
      expect(controller.state.activeExperience, 'teacher');

      controller.switchExperience('student');
      expect(controller.state.activeExperience, 'student');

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

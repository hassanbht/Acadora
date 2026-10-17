import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/presentation/change_password_screen.dart';
import 'package:acadora_mobile/features/users/data/users_repository.dart';
import 'package:acadora_mobile/features/users/application/user_management_controller.dart';
import 'package:acadora_mobile/features/users/presentation/user_management_screen.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:drift/native.dart';
import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:acadora_mobile/features/parent/application/parent_controller.dart';
import 'package:acadora_mobile/features/me/data/me_repository.dart';
import 'package:acadora_mobile/features/registration/application/registration_wizard_controller.dart';
import 'package:acadora_mobile/features/staff/application/enrollment_form_controller.dart';
import 'package:acadora_mobile/features/staff/application/staff_controller.dart';
import 'package:acadora_mobile/features/registration/application/checkout_controller.dart';
import 'package:acadora_mobile/features/registration/application/registration_detail_controller.dart';
import 'package:acadora_mobile/features/registration/application/registration_list_controller.dart';
import 'package:acadora_mobile/features/finance/application/payment_controller.dart';

// Phase 6: these tests previously exercised an offline login against a seeded local Drift admin
// (admin/admin), local plaintext passwords and local user CRUD that reported success even when the
// server rejected the call. That behaviour was removed (security + AGENTS.md rule 11). The tests now
// assert the honest, server-authoritative behaviour against a fake server.

const _offline = AppError(code: 'test_offline', message: 'Test offline environment');

class _FakeServer extends ApiClient {
  /// When false every call fails as if the network were down.
  bool online = true;

  /// When set, mutating calls are rejected with this error (server-side validation failure).
  AppError? rejectMutationsWith;

  final Map<String, Map<String, dynamic>> users = {};
  final Map<String, String> passwords = {};
  final List<({String method, String path, dynamic data})> calls = [];
  int _nextId = 1;

  _FakeServer() {
    users['srv-admin'] = {
      'userId': 'srv-admin',
      'username': 'admin',
      'fullName': 'مدیر',
      'phoneNumber': '09120000000',
      'role': 'admin',
      'capabilities': ['*'],
      'isInitialPassword': true,
    };
    passwords['admin'] = 'ServerAdmin#2026';
  }

  Map<String, dynamic> _session(Map<String, dynamic> u) => {
        'accessToken': 'server-access-${u['userId']}',
        'refreshToken': '',
        'isInitialPassword': u['isInitialPassword'],
        'user': u,
        'tenant': {'tenantId': 'server-tenant', 'brandName': ''},
      };

  @override
  Future<Result<T>> get<T>(String path,
      {Map<String, dynamic>? queryParameters, required T Function(dynamic json) fromJson}) async {
    calls.add((method: 'GET', path: path, data: queryParameters));
    if (!online) return Result.failure(_offline);
    if (path == '/api/v1/users') {
      return Result.success(fromJson(users.values.toList()));
    }
    return Result.failure(const AppError(code: 'not_found', message: 'not found'));
  }

  @override
  Future<Result<T>> post<T>(String path, {dynamic data, required T Function(dynamic json) fromJson}) async {
    calls.add((method: 'POST', path: path, data: data));
    if (!online) return Result.failure(_offline);
    final body = (data as Map?)?.cast<String, dynamic>() ?? {};
    if (path == '/api/v1/auth/login') {
      final u = users.values.where((u) => u['username'] == body['username']).firstOrNull;
      if (u == null || passwords[u['username']] != body['password']) {
        return Result.failure(const AppError(code: 'auth.invalid_credentials', message: 'invalid'));
      }
      return Result.success(fromJson(_session(u)));
    }
    if (rejectMutationsWith != null) return Result.failure(rejectMutationsWith!);
    if (path == '/api/v1/users') {
      final id = 'srv-${_nextId++}';
      final u = {
        'userId': id,
        'username': body['username'],
        'fullName': body['fullName'],
        'phoneNumber': body['phoneNumber'],
        'role': (body['role'] as String).toLowerCase(),
        'capabilities': body['capabilities'],
        'isInitialPassword': true,
      };
      users[id] = u;
      passwords[body['username'] as String] = body['initialPassword'] as String;
      return Result.success(fromJson(u));
    }
    if (path.endsWith('/reset-password')) {
      return Result.success(fromJson({'success': true}));
    }
    if (path == '/api/v1/auth/change-password') {
      return Result.success(fromJson({'success': true}));
    }
    return Result.failure(const AppError(code: 'not_found', message: 'not found'));
  }

  @override
  Future<Result<T>> delete<T>(String path, {required T Function(dynamic json) fromJson}) async {
    calls.add((method: 'DELETE', path: path, data: null));
    if (!online) return Result.failure(_offline);
    if (rejectMutationsWith != null) return Result.failure(rejectMutationsWith!);
    users.remove(path.split('/').last);
    return Result.success(fromJson({'success': true}));
  }
}

class _TestAuthRepository extends AuthRepository {
  _TestAuthRepository(super.apiClient);

  @override
  Future<Result<KioskQrModel>> getMyKioskQr() async {
    return Result.success(KioskQrModel(
      qrContent: 'kiosk-qr-test-content',
      secondsRemaining: 300,
      expiresAtUtc: DateTime.now().add(const Duration(minutes: 5)),
    ));
  }
}

void main() {
  group('Admin Authentication & User Management Flow Tests (server-authoritative)', () {
    late _FakeServer server;
    late AuthRepository authRepository;
    late AuthController authController;
    late UsersRepository usersRepository;
    late UserManagementController userManagementController;

    setUp(() async {
      server = _FakeServer();
      authRepository = _TestAuthRepository(server);
      authController = AuthController(authRepository);
      usersRepository = UsersRepository(server);
      userManagementController = UserManagementController(usersRepository);
      await userManagementController.loadUsers();
    });

    test('Phase 6: offline login is rejected — no seeded local admin/admin bypass', () async {
      server.online = false;
      for (final pass in ['admin', 'Admin@123456', '123456']) {
        final result = await authController.loginWithPassword('admin', pass);
        expect(result.isFailure, true);
        expect(result.error.isConnectivityFailure, true);
      }
      expect(authController.state.isAuthenticated, false);
    });

    test('Login succeeds only with credentials accepted by the server', () async {
      final result = await authController.loginWithPassword('admin', 'ServerAdmin#2026');
      expect(result.isSuccess, true);
      expect(authController.state.isAuthenticated, true);
      expect(authController.state.session?.tenant.tenantId, 'server-tenant');
      expect(authController.state.session?.accessToken.startsWith('local-'), false);
      expect(authController.state.isAdmin, true);
    });

    test('Login fails with incorrect password', () async {
      final result = await authController.loginWithPassword('admin', 'wrong_password_123');
      expect(result.isFailure, true);
      expect(authController.state.isAuthenticated, false);
      expect(result.error.code, 'auth.invalid_credentials');
    });

    test('Change password succeeds only when the server accepts it', () async {
      await authController.loginWithPassword('admin', 'ServerAdmin#2026');
      final ok = await authController.changePassword('ServerAdmin#2026', 'newSecretAdmin@2026');
      expect(ok.isSuccess, true);
      expect(authController.state.isInitialPassword, false);

      server.online = false;
      final failed = await authController.changePassword('newSecretAdmin@2026', 'another@2026');
      expect(failed.isFailure, true);
    });

    test('Admin creates users on the server; the list uses the server-assigned id', () async {
      final teacherRes = await userManagementController.createUser(
        username: 'm_rahimi',
        fullName: 'مریم رحیمی',
        phoneNumber: '09129998877',
        role: 'teacher',
        initialPassword: 'teacher@pass1',
      );
      expect(teacherRes.isSuccess, true);
      expect(teacherRes.value.userId, startsWith('srv-'));
      expect(userManagementController.state.users.any((u) => u.userId == teacherRes.value.userId), true);

      final teacherLogin = await authRepository.loginWithPassword('m_rahimi', 'teacher@pass1');
      expect(teacherLogin.isSuccess, true);
      expect(teacherLogin.value.user.role, 'teacher');
    });

    test('Phase 6: create user rejected by the server is NOT added locally', () async {
      server.rejectMutationsWith =
          const AppError(code: 'users.duplicate_username', message: 'duplicate');
      final before = userManagementController.state.users.length;
      final res = await userManagementController.createUser(
        username: 'dup',
        fullName: 'تکراری',
        phoneNumber: '09120001122',
        role: 'student',
        initialPassword: 'origPass123',
      );
      expect(res.isFailure, true);
      expect(res.error.code, 'users.duplicate_username');
      expect(userManagementController.state.users.length, before);
      expect(userManagementController.state.successMessage, isNull);
    });

    test('Phase 6: create user while offline fails instead of saving locally', () async {
      server.online = false;
      final res = await userManagementController.createUser(
        username: 'offline_user',
        fullName: 'آفلاین',
        phoneNumber: '09120001123',
        role: 'student',
        initialPassword: 'origPass123',
      );
      expect(res.isFailure, true);
      expect(userManagementController.state.users.any((u) => u.username == 'offline_user'), false);
    });

    test('Phase 6: reset password reports failure when the server rejects it', () async {
      final createRes = await userManagementController.createUser(
        username: 'test_student',
        fullName: 'دانش‌آموز آزمایشی',
        phoneNumber: '09120001122',
        role: 'student',
        initialPassword: 'origPass123',
      );
      final id = createRes.value.userId;

      final ok = await userManagementController.resetPassword(id, 'newTempPass999');
      expect(ok.isSuccess, true);

      server.rejectMutationsWith = const AppError(code: 'password_too_short', message: 'short');
      final failed = await userManagementController.resetPassword(id, '123');
      expect(failed.isFailure, true);
      expect(userManagementController.state.successMessage, isNull);
    });

    test('Admin user is protected and cannot be deleted', () async {
      final byName = await userManagementController.deleteUser('admin');
      expect(byName.isFailure, true);
      expect(byName.error.code, 'users.admin_protected');
      expect(server.calls.where((c) => c.method == 'DELETE'), isEmpty);
    });

    test('Non-admin user deletion goes to the server; a rejected delete keeps the user', () async {
      final createRes = await userManagementController.createUser(
        username: 'temporary_user',
        fullName: 'کاربر موقت',
        phoneNumber: '09120000099',
        role: 'staff',
        initialPassword: 'Password123',
      );
      final id = createRes.value.userId;

      server.rejectMutationsWith = const AppError(code: 'user.target_privileged', message: 'forbidden');
      final rejected = await userManagementController.deleteUser(id);
      expect(rejected.isFailure, true);
      expect(userManagementController.state.users.any((u) => u.userId == id), true);

      server.rejectMutationsWith = null;
      final deleted = await userManagementController.deleteUser(id);
      expect(deleted.isSuccess, true);
      expect(userManagementController.state.users.any((u) => u.userId == id), false);
      expect(server.users.containsKey(id), false);
    });

    testWidgets('ChangePasswordScreen renders inputs and validation properly', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith((ref) => authController),
            authRepositoryProvider.overrideWith((ref) => authRepository),
          ],
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: ChangePasswordScreen(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('تغییر کلمه عبور'), findsOneWidget);
      expect(find.text('رمز عبور فعلی'), findsOneWidget);
      expect(find.text('رمز عبور جدید'), findsOneWidget);
      expect(find.text('تکرار رمز عبور جدید'), findsOneWidget);
      expect(find.text('ثبت و ذخیره رمز جدید'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('UserManagementScreen renders user listing and filter chips', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userManagementControllerProvider.overrideWith((ref) => userManagementController),
          ],
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: UserManagementScreen(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('مدیریت کاربران و دسترسی‌ها'), findsOneWidget);
      expect(find.text('تعریف کاربر جدید'), findsOneWidget);
      expect(find.text('همه نقش‌ها'), findsOneWidget);
      expect(find.text('کارمندان و پذیرش'), findsOneWidget);
      expect(find.text('اساتید و مربیان'), findsOneWidget);
    });

    test('login through authControllerProvider with parentController active does not throw CircularDependencyError', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final c = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(server),
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(c.dispose);
      c.read(parentControllerProvider);
      c.read(myStudentEnrollmentsProvider);
      c.read(registrationWizardControllerProvider);
      c.read(enrollmentFormControllerProvider);
      c.read(staffControllerProvider);
      c.read(checkoutControllerProvider('inv-1'));
      c.read(registrationDetailControllerProvider('reg-1'));
      c.read(enrollmentViewProvider('enr-1'));
      c.read(studentEnrollmentsProvider('std-1'));
      c.read(registrationListControllerProvider);
      c.read(paymentControllerProvider);
      final result = await c.read(authControllerProvider.notifier).loginWithPassword('admin', 'ServerAdmin#2026');
      expect(result.isSuccess, true);
      c.read(authControllerProvider.notifier).logout();
      expect(c.read(authControllerProvider).isAuthenticated, false);
    });
  });
}


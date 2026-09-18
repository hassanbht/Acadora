import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/presentation/change_password_screen.dart';
import 'package:acadora_mobile/features/users/data/users_repository.dart';
import 'package:acadora_mobile/features/users/application/user_management_controller.dart';
import 'package:acadora_mobile/features/users/presentation/user_management_screen.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;

class _TestAuthRepository extends AuthRepository {
  _TestAuthRepository(super.apiClient, super.database);

  @override
  Future<Result<KioskQrModel>> getMyKioskQr() async {
    return Result.success(KioskQrModel(
      qrContent: 'kiosk-qr-test-content',
      secondsRemaining: 300,
      expiresAtUtc: DateTime.now().add(const Duration(minutes: 5)),
    ));
  }
}

class _TestUsersRepository extends UsersRepository {
  final LocalAppDatabase _localDb;
  // ignore: use_super_parameters
  _TestUsersRepository(ApiClient apiClient, LocalAppDatabase database)
      : _localDb = database,
        super(apiClient, database);

  @override
  Future<Result<List<UserModel>>> getUsers({String? role}) async {
    await _localDb.seedInitialUsersIfNeeded();
    final localRows = await _localDb.getAllUsers(role: role);
    final users = localRows.map((r) => UserModel.fromLocalData(r)).toList();
    return Result.success(users);
  }

  @override
  Future<Result<UserModel>> createUser({
    required String username,
    required String fullName,
    required String phoneNumber,
    required String role,
    required String initialPassword,
    List<String>? capabilities,
  }) async {
    final cleanUsername = username.trim().toLowerCase();
    final cleanFullName = fullName.trim();
    final cleanPhone = phoneNumber.trim();
    final cleanPassword = initialPassword.trim();

    final existingUser = await _localDb.getUserByUsername(cleanUsername);
    if (existingUser != null) {
      return Result.failure(const AppError(
        code: 'users.duplicate_username',
        message: 'این نام کاربری یا شماره همراه قبلاً ثبت شده است',
      ));
    }

    final now = DateTime.now().toUtc();
    final newUserId = 'usr-${DateTime.now().millisecondsSinceEpoch}';
    final resolvedCapabilities = capabilities ?? ['read'];

    await _localDb.upsertUser(
      LocalUsersCompanion.insert(
        userId: newUserId,
        username: cleanUsername,
        password: cleanPassword,
        fullName: cleanFullName,
        phoneNumber: cleanPhone,
        role: Value(role),
        capabilitiesJson: Value(jsonEncode(resolvedCapabilities)),
        isInitialPassword: const Value(true),
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
    );

    return Result.success(UserModel(
      userId: newUserId,
      username: cleanUsername,
      fullName: cleanFullName,
      phoneNumber: cleanPhone,
      role: role,
      capabilities: resolvedCapabilities,
      isInitialPassword: true,
      createdAtUtc: now,
      updatedAtUtc: now,
    ));
  }

  @override
  Future<Result<bool>> resetPassword(String userId, String newInitialPassword) async {
    final cleanPassword = newInitialPassword.trim();
    await _localDb.resetUserPassword(userId, cleanPassword);
    return Result.success(true);
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Admin Authentication & User Management Flow Tests', () {
    late AppDatabase appDb;
    late LocalAppDatabase database;
    late ApiClient apiClient;
    late AuthRepository authRepository;
    late AuthController authController;
    late UsersRepository usersRepository;
    late UserManagementController userManagementController;

    setUp(() async {
      appDb = AppDatabase(NativeDatabase.memory());
      database = LocalAppDatabase(appDb);
      await database.seedInitialUsersIfNeeded();

      apiClient = ApiClient();
      authRepository = _TestAuthRepository(apiClient, database);
      authController = AuthController(authRepository);
      usersRepository = _TestUsersRepository(apiClient, database);
      userManagementController = UserManagementController(usersRepository);
    });

    tearDown(() async {
      await appDb.close();
    });

    test('Default admin user can log in with admin/admin credentials and receives admin capabilities', () async {
      final result = await authController.loginWithPassword('admin', 'admin');

      expect(result.isSuccess, true);
      expect(authController.state.isAuthenticated, true);
      expect(authController.state.session?.user.role, 'admin');
      expect(authController.state.session?.user.fullName, 'مدیر کل سامانه (Admin)');
      expect(authController.state.isInitialPassword, true);
      expect(authController.state.isAdmin, true);
      expect(authController.state.allowedExperiences, contains('staff'));
      expect(authController.state.allowedExperiences, contains('manager'));
      expect(authController.state.allowedExperiences, contains('kiosk'));
      expect(authController.state.allowedExperiences, isNot(contains('teacher')));
      expect(authController.state.allowedExperiences, isNot(contains('student')));
    });

    test('Login fails with incorrect password', () async {
      final result = await authController.loginWithPassword('admin', 'wrong_password_123');

      expect(result.isFailure, true);
      expect(authController.state.isAuthenticated, false);
      expect(result.error.code, 'auth.invalid_credentials');
    });

    test('User can change password from initial password to a new password', () async {
      // 1. Login with initial password
      final loginRes = await authController.loginWithPassword('admin', 'admin');
      expect(loginRes.isSuccess, true);
      expect(authController.state.isInitialPassword, true);

      // 2. Change password
      final changeRes = await authController.changePassword('admin', 'newSecretAdmin@2026');
      expect(changeRes.isSuccess, true);
      expect(authController.state.isInitialPassword, false);

      // 3. Old password should now fail
      final oldPassLogin = await authRepository.loginWithPassword('admin', 'admin');
      expect(oldPassLogin.isFailure, true);

      // 4. New password should succeed
      final newPassLogin = await authRepository.loginWithPassword('admin', 'newSecretAdmin@2026');
      expect(newPassLogin.isSuccess, true);
      expect(newPassLogin.value.isInitialPassword, false);
    });

    test('Admin can create new staff, teacher, student, and parent users with initial passwords', () async {
      // 1. Create a new teacher
      final teacherRes = await userManagementController.createUser(
        username: 'm_rahimi',
        fullName: 'مریم رحیمی (مربی انیمیشن)',
        phoneNumber: '09129998877',
        role: 'teacher',
        initialPassword: 'teacher@pass1',
      );
      expect(teacherRes.isSuccess, true);

      // 2. Create a new student
      final studentRes = await userManagementController.createUser(
        username: 'ali_rezaei',
        fullName: 'علی رضایی (هنرجو)',
        phoneNumber: '09124443322',
        role: 'student',
        initialPassword: 'student@pass1',
      );
      expect(studentRes.isSuccess, true);

      // 3. New teacher can log in with initial password
      final teacherLogin = await authRepository.loginWithPassword('m_rahimi', 'teacher@pass1');
      expect(teacherLogin.isSuccess, true);
      expect(teacherLogin.value.user.role, 'teacher');
      expect(teacherLogin.value.isInitialPassword, true);

      // 4. New student can log in with initial password
      final studentLogin = await authRepository.loginWithPassword('ali_rezaei', 'student@pass1');
      expect(studentLogin.isSuccess, true);
      expect(studentLogin.value.user.role, 'student');
    });

    test('Admin can reset a user password to a new temporary initial password', () async {
      // 1. Create student
      final createRes = await userManagementController.createUser(
        username: 'test_student',
        fullName: 'دانش‌آموز آزمایشی',
        phoneNumber: '09120001122',
        role: 'student',
        initialPassword: 'origPass123',
      );
      expect(createRes.isSuccess, true);
      final studentId = createRes.value.userId;

      // 2. Reset password for student
      final resetRes = await userManagementController.resetPassword(studentId, 'newTempPass999');
      expect(resetRes.isSuccess, true);

      // 3. Student logs in with the reset password
      final studentLogin = await authRepository.loginWithPassword('test_student', 'newTempPass999');
      expect(studentLogin.isSuccess, true);
      expect(studentLogin.value.isInitialPassword, true);
    });

    test('Admin user is permanently protected and cannot be deleted', () async {
      // 1. Controller rejects deletion by userId
      final ctrlResultById = await userManagementController.deleteUser('usr-admin-01');
      expect(ctrlResultById.isFailure, true);
      expect(ctrlResultById.error.code, 'users.admin_protected');

      // 2. Controller rejects deletion by username
      final ctrlResultByUname = await userManagementController.deleteUser('admin');
      expect(ctrlResultByUname.isFailure, true);
      expect(ctrlResultByUname.error.code, 'users.admin_protected');

      // 3. Database operation also rejects deletion
      final dbResult = await database.deleteUser('usr-admin-01');
      expect(dbResult, false);

      final dbResultByName = await database.deleteUser('admin');
      expect(dbResultByName, false);

      // Verify admin still exists in database
      final adminUser = await database.getUserByUsername('admin');
      expect(adminUser, isNotNull);
      expect(adminUser?.username, 'admin');
    });

    test('Non-admin user can be deleted and stays deleted upon re-fetch', () async {
      final createRes = await userManagementController.createUser(
        username: 'temporary_user',
        fullName: 'کاربر موقت',
        phoneNumber: '09120000099',
        role: 'staff',
        initialPassword: 'Password123',
      );
      expect(createRes.isSuccess, true);

      expect(userManagementController.state.users.any((u) => u.username == 'temporary_user'), true);

      final deleteRes = await userManagementController.deleteUser(createRes.value.userId);
      expect(deleteRes.isSuccess, true);

      expect(userManagementController.state.users.any((u) => u.username == 'temporary_user'), false);
      final inDb = await database.getUserByUsername('temporary_user');
      expect(inDb, isNull);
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
  });
}


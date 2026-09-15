import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/local_database.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final usersRepositoryProvider = Provider<UsersRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final database = ref.watch(localDatabaseProvider);
  return UsersRepository(apiClient, database);
});

class UserModel {
  final String userId;
  final String username;
  final String fullName;
  final String phoneNumber;
  final String role;
  final List<String> capabilities;
  final bool isInitialPassword;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  UserModel({
    required this.userId,
    required this.username,
    required this.fullName,
    required this.phoneNumber,
    required this.role,
    required this.capabilities,
    this.isInitialPassword = true,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  factory UserModel.fromLocalData(LocalUserData data) {
    List<String> caps = [];
    try {
      caps = (jsonDecode(data.capabilitiesJson) as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [];
    } catch (_) {}

    return UserModel(
      userId: data.userId,
      username: data.username,
      fullName: data.fullName,
      phoneNumber: data.phoneNumber,
      role: data.role,
      capabilities: caps,
      isInitialPassword: data.isInitialPassword,
      createdAtUtc: data.createdAtUtc,
      updatedAtUtc: data.updatedAtUtc,
    );
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      userId: json['userId'] as String? ?? '',
      username: json['username'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      phoneNumber: json['phoneNumber'] as String? ?? '',
      role: json['role'] as String? ?? 'student',
      capabilities: (json['capabilities'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isInitialPassword: json['isInitialPassword'] as bool? ?? false,
      createdAtUtc: json['createdAtUtc'] != null
          ? DateTime.tryParse(json['createdAtUtc'] as String) ?? DateTime.now().toUtc()
          : DateTime.now().toUtc(),
      updatedAtUtc: json['updatedAtUtc'] != null
          ? DateTime.tryParse(json['updatedAtUtc'] as String) ?? DateTime.now().toUtc()
          : DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'username': username,
        'fullName': fullName,
        'phoneNumber': phoneNumber,
        'role': role,
        'capabilities': capabilities,
        'isInitialPassword': isInitialPassword,
        'createdAtUtc': createdAtUtc.toIso8601String(),
        'updatedAtUtc': updatedAtUtc.toIso8601String(),
      };
}

class UsersRepository {
  final ApiClient _apiClient;
  final LocalAppDatabase _database;

  UsersRepository(this._apiClient, this._database);

  /// دریافت لیست تمام کاربران به تفکیک یا فیلتر نقش
  Future<Result<List<UserModel>>> getUsers({String? role}) async {
    final queryParams = role != null && role != 'all' ? {'role': role} : null;

    // 1. Try online API /api/v1/users
    final result = await _apiClient.get<List<UserModel>>(
      ApiEndpoints.users,
      queryParameters: queryParams,
      fromJson: (json) {
        final list = (json as List<dynamic>?) ?? [];
        return list.map((item) => UserModel.fromJson(item as Map<String, dynamic>)).toList();
      },
    );

    if (result.isSuccess) {
      for (final u in result.value) {
        await _database.upsertUser(LocalUsersCompanion.insert(
          userId: u.userId,
          username: u.username,
          password: '••••••',
          fullName: u.fullName,
          phoneNumber: u.phoneNumber,
          role: Value(u.role),
          capabilitiesJson: Value(jsonEncode(u.capabilities)),
          isInitialPassword: Value(u.isInitialPassword),
          createdAtUtc: u.createdAtUtc,
          updatedAtUtc: u.updatedAtUtc,
        ));
      }
      return result;
    }

    // 2. Try online fallback /api/v1/admin/users
    try {
      final adminResult = await _apiClient.get<List<UserModel>>(
        '/api/v1/admin/users',
        queryParameters: queryParams,
        fromJson: (json) {
          final list = (json as List<dynamic>?) ?? [];
          return list.map((item) => UserModel.fromJson(item as Map<String, dynamic>)).toList();
        },
      );
      if (adminResult.isSuccess) {
        for (final u in adminResult.value) {
          await _database.upsertUser(LocalUsersCompanion.insert(
            userId: u.userId,
            username: u.username,
            password: '••••••',
            fullName: u.fullName,
            phoneNumber: u.phoneNumber,
            role: Value(u.role),
            capabilitiesJson: Value(jsonEncode(u.capabilities)),
            isInitialPassword: Value(u.isInitialPassword),
            createdAtUtc: u.createdAtUtc,
            updatedAtUtc: u.updatedAtUtc,
          ));
        }
        return adminResult;
      }
    } catch (_) {}

    // 3. If users endpoint failed (e.g. 500), synthesize online teachers from people API so they are not lost
    try {
      if (role == null || role == 'all' || role == 'teacher') {
        final tRes = await _apiClient.get<List<dynamic>>(
          '/api/v1/people/teachers',
          fromJson: (j) => j is List ? j : [],
        );
        if (tRes.isSuccess) {
          for (final item in tRes.value) {
            if (item is Map<String, dynamic>) {
              final id = (item['personId'] ?? item['id'])?.toString() ?? '';
              final name = item['fullName'] as String? ?? '';
              final phone = item['mobile'] as String? ?? '';
              if (id.isNotEmpty && name.isNotEmpty) {
                final uname = phone.isNotEmpty ? phone : 'tch_${id.substring(0, id.length >= 4 ? 4 : id.length)}';
                await _database.upsertUser(LocalUsersCompanion.insert(
                  userId: id,
                  username: uname,
                  password: '••••••',
                  fullName: name,
                  phoneNumber: phone,
                  role: const Value('teacher'),
                  capabilitiesJson: Value(jsonEncode(const [
                    'attendance.mark',
                    'attendance.finalize',
                    'course.manage'
                  ])),
                  isInitialPassword: const Value(false),
                  createdAtUtc: DateTime.now().toUtc(),
                  updatedAtUtc: DateTime.now().toUtc(),
                ));
              }
            }
          }
        }
      }
    } catch (_) {}

    // 4. Offline / Local fallback with Drift Database
    await _database.seedInitialUsersIfNeeded();
    final localRows = await _database.getAllUsers(role: role);
    final users = localRows.map((r) => UserModel.fromLocalData(r)).toList();
    return Result.success(users);
  }

  /// تعریف کاربر جدید توسط Admin (کارمند، استاد، اولیا، هنرجو) با رمز اولیه
  Future<Result<UserModel>> createUser({
    required String username,
    required String fullName,
    required String phoneNumber,
    required String role,
    required String initialPassword,
    List<String>? capabilities,
  }) async {
    final cleanUsername = JalaliUtils.toEnglishDigits(username.trim().toLowerCase());
    final cleanFullName = fullName.trim();
    final cleanPhone = JalaliUtils.toEnglishDigits(phoneNumber.trim()).replaceAll(' ', '').replaceAll('-', '');
    final cleanPassword = JalaliUtils.toEnglishDigits(initialPassword.trim());

    // Check duplicate username locally
    final existingUser = await _database.getUserByUsername(cleanUsername);
    if (existingUser != null) {
      return Result.failure(const AppError(
        code: 'users.duplicate_username',
        message: 'این نام کاربری یا شماره همراه قبلاً ثبت شده است',
      ));
    }

    final now = DateTime.now().toUtc();
    final newUserId = 'usr-${DateTime.now().millisecondsSinceEpoch}';
    final resolvedCapabilities = capabilities ?? _getDefaultCapabilitiesForRole(role);

    // 1. Try online API
    final apiResult = await _apiClient.post<UserModel>(
      ApiEndpoints.users,
      data: {
        'userId': newUserId,
        'username': cleanUsername,
        'fullName': cleanFullName,
        'phoneNumber': cleanPhone,
        'role': role,
        'initialPassword': cleanPassword,
        'capabilities': resolvedCapabilities,
      },
      fromJson: (json) => UserModel.fromJson(json as Map<String, dynamic>),
    );

    // 2. Save into Drift local database
    await _database.upsertUser(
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

    if (apiResult.isSuccess) {
      return apiResult;
    }

    final localModel = UserModel(
      userId: newUserId,
      username: cleanUsername,
      fullName: cleanFullName,
      phoneNumber: cleanPhone,
      role: role,
      capabilities: resolvedCapabilities,
      isInitialPassword: true,
      createdAtUtc: now,
      updatedAtUtc: now,
    );

    return Result.success(localModel);
  }

  /// ریست کردن پسورد کاربر توسط مدیر به یک پسورد اولیه جدید
  Future<Result<bool>> resetPassword(String userId, String newInitialPassword) async {
    final cleanPass = newInitialPassword.trim();

    final result = await _apiClient.post<bool>(
      ApiEndpoints.resetPassword(userId),
      data: {'newInitialPassword': cleanPass},
      fromJson: (_) => true,
    );

    await _database.resetUserPassword(userId, cleanPass);

    return Result.success(true);
  }

  /// ویرایش اطلاعات کاربر (نام، نام کاربری، شماره همراه، نقش)
  Future<Result<UserModel>> updateUser({
    required String userId,
    required String username,
    required String fullName,
    required String phoneNumber,
    required String role,
  }) async {
    final cleanUsername = username.trim().toLowerCase();
    final cleanFullName = fullName.trim();
    final cleanPhone = phoneNumber.trim();
    final now = DateTime.now().toUtc();
    final resolvedCapabilities = _getDefaultCapabilitiesForRole(role);

    // 1. Try online API
    final apiResult = await _apiClient.put<UserModel>(
      '${ApiEndpoints.users}/$userId',
      data: {
        'userId': userId,
        'username': cleanUsername,
        'fullName': cleanFullName,
        'phoneNumber': cleanPhone,
        'role': role,
        'capabilities': resolvedCapabilities,
      },
      fromJson: (json) => UserModel.fromJson(json as Map<String, dynamic>),
    );

    // 2. Update local Drift database
    await _database.updateUser(
      userId: userId,
      fullName: cleanFullName,
      phoneNumber: cleanPhone,
      role: role,
      username: cleanUsername,
      capabilitiesJson: jsonEncode(resolvedCapabilities),
      updatedAtUtc: now,
    );

    final updatedModel = UserModel(
      userId: userId,
      username: cleanUsername,
      fullName: cleanFullName,
      phoneNumber: cleanPhone,
      role: role,
      capabilities: resolvedCapabilities,
      isInitialPassword: false,
      createdAtUtc: now,
      updatedAtUtc: now,
    );

    if (apiResult.isSuccess) {
      return apiResult;
    }
    return Result.success(updatedModel);
  }

  /// حذف کاربر با اعتبارسنجی عدم استفاده در سایر جداول سیستم
  Future<Result<bool>> deleteUser(String userId) async {
    // 1. Check if user is in use in other system tables
    final inUse = await _database.isUserInUse(userId);
    if (inUse) {
      return Result.failure(const AppError(
        code: 'users.user_in_use',
        message: 'امکان حذف این کاربر وجود ندارد؛ زیرا در سایر بخش‌های سیستم (نظیر حضور و غیاب، کلاس‌ها یا تراکنش‌ها) دارای سوابق فعال می‌باشد.',
      ));
    }

    // 2. Try online API
    await _apiClient.delete<bool>(
      '${ApiEndpoints.users}/$userId',
      fromJson: (_) => true,
    );

    // 3. Remove from Drift local DB
    await _database.deleteUser(userId);

    return Result.success(true);
  }


  List<String> _getDefaultCapabilitiesForRole(String role) {
    return switch (role.toLowerCase()) {
      'admin' => [
          'academy.manage',
          'report.view',
          'finance.view',
          'finance.collect',
          'student.manage',
          'teacher.manage',
          'course.manage',
          'attendance.mark',
          'attendance.finalize',
          'kiosk.access',
          'kiosk.checkin',
        ],
      'manager' => [
          'academy.manage',
          'report.view',
          'finance.view',
          'student.manage',
          'teacher.manage',
          'course.manage',
        ],
      'staff' => [
          'finance.collect',
          'student.manage',
        ],
      'teacher' => [
          'attendance.mark',
          'attendance.finalize',
          'course.manage',
        ],
      'kiosk' => [
          'kiosk.access',
          'kiosk.checkin',
        ],
      _ => [],
    };
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final usersRepositoryProvider = Provider<UsersRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return UsersRepository(apiClient);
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

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawRole = json['role'] as String? ?? 'student';
    return UserModel(
      userId: json['userId'] as String? ?? json['id'] as String? ?? '',
      username: json['username'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      phoneNumber: json['phoneNumber'] as String? ?? '',
      role: rawRole.toLowerCase() == 'guardian' ? 'parent' : rawRole,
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

/// Phase 6 (AGENTS.md rule 11): user management is server-only. The previous implementation wrote users
/// (including plaintext initial passwords) to the local Drift DB and reported success even when the API
/// rejected the request; that local fallback was removed. Every method now returns the server's Result.
class UsersRepository {
  final ApiClient _apiClient;

  /// The second positional argument is accepted only for source compatibility and is ignored.
  UsersRepository(this._apiClient, [Object? legacyLocalDatabase]);

  /// دریافت لیست تمام کاربران به تفکیک یا فیلتر نقش (فقط از سرور)
  Future<Result<List<UserModel>>> getUsers({String? role}) async {
    if (!_apiClient.isAuthenticated) {
      return Result.success(<UserModel>[]);
    }
    final queryParams = role != null && role != 'all' ? {'role': role} : null;
    return _apiClient.get<List<UserModel>>(
      ApiEndpoints.users,
      queryParameters: queryParams,
      fromJson: (json) {
        final list = (json as List<dynamic>?) ?? [];
        return list.map((item) => UserModel.fromJson(item as Map<String, dynamic>)).toList();
      },
    );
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
    final resolvedCapabilities = capabilities ?? _getDefaultCapabilitiesForRole(role);

    final String serverRole = switch (role.toLowerCase()) {
      'parent' || 'guardian' => 'Guardian',
      'student' => 'Student',
      'teacher' => 'Teacher',
      'staff' => 'Receptionist',
      'manager' => 'AcademyManager',
      'admin' => 'AcademyOwner',
      _ => role,
    };

    // The server assigns the user id (no client-generated ids) and hashes the password; duplicate
    // usernames are rejected server-side.
    return _apiClient.post<UserModel>(
      ApiEndpoints.users,
      data: {
        'username': cleanUsername,
        'fullName': cleanFullName,
        'phoneNumber': cleanPhone,
        'role': serverRole,
        'initialPassword': cleanPassword,
        'capabilities': resolvedCapabilities,
      },
      fromJson: (json) => UserModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// ریست کردن پسورد کاربر توسط مدیر به یک پسورد اولیه جدید
  Future<Result<bool>> resetPassword(String userId, String newInitialPassword) async {
    return _apiClient.post<bool>(
      ApiEndpoints.resetPassword(userId),
      data: {'newInitialPassword': newInitialPassword.trim()},
      fromJson: (_) => true,
    );
  }

  /// ویرایش اطلاعات کاربر (نام، نام کاربری، شماره همراه، نقش)
  Future<Result<UserModel>> updateUser({
    required String userId,
    required String username,
    required String fullName,
    required String phoneNumber,
    required String role,
  }) async {
    return _apiClient.put<UserModel>(
      '${ApiEndpoints.users}/$userId',
      data: {
        'userId': userId,
        'username': username.trim().toLowerCase(),
        'fullName': fullName.trim(),
        'phoneNumber': phoneNumber.trim(),
        'role': role,
        'capabilities': _getDefaultCapabilitiesForRole(role),
      },
      fromJson: (json) => UserModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// حذف (نرم) کاربر؛ حفاظت از حساب مدیر ارشد و بررسی سوابق روی سرور انجام می‌شود.
  Future<Result<bool>> deleteUser(String userId) async {
    final cleanId = userId.trim().toLowerCase();
    if (cleanId == 'admin') {
      return Result.failure(const AppError(
        code: 'users.admin_protected',
        message: 'حساب کاربری مدیر ارشد سیستم (admin) غیرقابل حذف است.',
      ));
    }
    return _apiClient.delete<bool>(
      '${ApiEndpoints.users}/$userId',
      fromJson: (_) => true,
    );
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
      'guardian' || 'parent' => [
          'students.read',
          'attendance.read',
          'finance.read',
          'finance.collect',
          'parent.view_children',
          'parent.view_attendance',
          'parent.view_invoices',
          'parent.pay_online',
          'parent.chat_teacher',
        ],
      'student' => [
          'student.view_courses',
          'student.submit_assignment',
          'student.view_portfolio',
          'student.online_classroom',
          'student.view_invoices',
          'courses.read',
          'classes.read',
          'sessions.read',
          'attendance.read',
          'finance.read',
        ],
      _ => [],
    };
  }
}

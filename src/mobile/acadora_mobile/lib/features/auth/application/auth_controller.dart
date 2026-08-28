import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/auth_repository.dart';
import '../../../core/result.dart';

class AuthState {
  final bool isLoading;
  final String? errorMessage;
  final AuthSessionResult? session;
  final String activeExperience; // 'teacher', 'parent', 'student', 'staff', 'manager', 'kiosk'
  final bool isOtpSent;
  final bool isInitialPassword;

  const AuthState({
    this.isLoading = false,
    this.errorMessage,
    this.session,
    this.activeExperience = 'parent',
    this.isOtpSent = false,
    this.isInitialPassword = false,
  });

  bool get isAuthenticated => session != null;
  bool get isAdmin => session?.user.role == 'admin' || (session?.user.capabilities.contains('academy.manage') ?? false);

  List<String> get allowedExperiences {
    final caps = session?.user.capabilities;
    final role = session?.user.role;
    if (caps == null && role == null) {
      return ['teacher', 'parent', 'student', 'staff', 'manager', 'kiosk'];
    }

    final capList = caps ?? [];
    return [
      if (role == 'admin' || capList.contains('attendance.mark') || capList.contains('attendance.finalize')) 'teacher',
      'parent',
      'student',
      if (role == 'admin' || capList.contains('finance.collect') || capList.contains('student.manage')) 'staff',
      if (role == 'admin' || capList.contains('kiosk.checkin') || capList.contains('kiosk.access')) 'kiosk',
      if (role == 'admin' || capList.contains('report.view') || capList.contains('academy.manage')) 'manager',
    ];
  }

  AuthState copyWith({
    bool? isLoading,
    String? errorMessage,
    AuthSessionResult? session,
    String? activeExperience,
    bool? isOtpSent,
    bool? isInitialPassword,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      session: session ?? this.session,
      activeExperience: activeExperience ?? this.activeExperience,
      isOtpSent: isOtpSent ?? this.isOtpSent,
      isInitialPassword: isInitialPassword ?? this.isInitialPassword,
    );
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return AuthController(repository);
});

class AuthController extends StateNotifier<AuthState> {
  final AuthRepository _repository;

  AuthController(this._repository) : super(const AuthState());

  /// ورود با نام کاربری و کلمه عبور (با پشتیبانی از کاربر اولیه admin/admin)
  Future<Result<AuthSessionResult>> loginWithPassword(String username, String password) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _repository.loginWithPassword(username, password);

    if (result.isSuccess) {
      final session = result.value;
      final initialExp = _resolveInitialExperience(session);

      state = state.copyWith(
        isLoading: false,
        session: session,
        activeExperience: initialExp,
        isInitialPassword: session.isInitialPassword,
      );
      return Result.success(session);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  /// تغییر رمز عبور کاربر جاری
  Future<Result<bool>> changePassword(String oldPassword, String newPassword) async {
    final currentUserId = state.session?.user.userId;
    if (currentUserId == null) {
      return Result.failure(const AppError(
        code: 'auth.not_authenticated',
        message: 'شما وارد سیستم نشده‌اید',
      ));
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _repository.changePassword(
      userId: currentUserId,
      oldPassword: oldPassword,
      newPassword: newPassword,
    );

    if (result.isSuccess) {
      state = state.copyWith(isLoading: false, isInitialPassword: false);
      return Result.success(true);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<bool>> sendOtp(String phoneNumber) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _repository.sendOtp(phoneNumber);

    if (result.isSuccess) {
      state = state.copyWith(isLoading: false, isOtpSent: true);
      return Result.success(true);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<AuthSessionResult>> verifyOtp(String phoneNumber, String otpCode) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _repository.verifyOtp(phoneNumber, otpCode);

    if (result.isSuccess) {
      final session = result.value;
      final initialExp = _resolveInitialExperience(session);

      state = state.copyWith(
        isLoading: false,
        session: session,
        activeExperience: initialExp,
        isInitialPassword: session.isInitialPassword,
      );
      return Result.success(session);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  String _resolveInitialExperience(AuthSessionResult session) {
    final role = session.user.role.toLowerCase();
    final caps = session.user.capabilities;

    if (role == 'admin') return 'staff';
    if (role == 'manager' || caps.contains('academy.manage')) return 'manager';
    if (role == 'staff' || caps.contains('student.manage')) return 'staff';
    if (role == 'teacher' || caps.contains('attendance.finalize')) return 'teacher';
    if (role == 'kiosk' || caps.contains('kiosk.access')) return 'kiosk';
    if (role == 'student') return 'student';
    return 'parent';
  }

  bool switchExperience(String experience) {
    final caps = state.session?.user.capabilities;
    final role = state.session?.user.role;
    final isAllowed = caps == null || _isExperienceAllowed(experience, caps, role);

    if (isAllowed) {
      state = state.copyWith(activeExperience: experience);
      return true;
    }
    return false;
  }

  /// بررسی می‌کند که آیا کاربر مجوز این شل را دارد
  bool _isExperienceAllowed(String experience, List<String> capabilities, String? role) {
    if (role == 'admin') return true;

    return switch (experience) {
      'teacher' => capabilities.contains('attendance.mark') ||
          capabilities.contains('attendance.finalize') ||
          role == 'teacher',
      'parent' => true,
      'student' => true,
      'staff' => capabilities.contains('finance.collect') ||
          capabilities.contains('student.manage') ||
          role == 'staff',
      'kiosk' => capabilities.contains('kiosk.checkin') ||
          capabilities.contains('kiosk.access') ||
          role == 'kiosk',
      'manager' => capabilities.contains('report.view') ||
          capabilities.contains('academy.manage') ||
          role == 'manager',
      _ => false,
    };
  }

  List<String> get allowedExperiences => state.allowedExperiences;

  void logout() {
    state = const AuthState();
  }
}

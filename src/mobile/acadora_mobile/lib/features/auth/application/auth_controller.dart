import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/auth_repository.dart';
import '../../../core/network/api_client.dart';
import '../../../core/result.dart';
import '../../../core/session/user_session_reset.dart';
import '../../../core/sync/sync_ownership.dart';

class AuthState {
  final bool isLoading;
  final String? errorMessage;
  final AuthSessionResult? session;
  final String
      activeExperience; // 'teacher', 'parent', 'student', 'staff', 'manager', 'kiosk'
  final bool isOtpSent;
  final bool isInitialPassword;

  /// Signed in on the academy's initial password: the shell shows only the change-password screen.
  final bool mustChangePassword;

  const AuthState({
    this.isLoading = false,
    this.errorMessage,
    this.session,
    this.activeExperience = 'parent',
    this.isOtpSent = false,
    this.isInitialPassword = false,
    this.mustChangePassword = false,
  });

  bool get isAuthenticated => session != null;
  bool get isAdmin {
    final role = session?.user.role.toLowerCase();
    final caps = session?.user.capabilities ?? [];
    return role == 'admin' ||
        role == 'academyowner' ||
        role == 'owner' ||
        caps.contains('academy.manage') ||
        caps.contains('*');
  }

  List<String> get allowedExperiences {
    if (session == null) {
      return ['parent'];
    }

    final caps = session?.user.capabilities ?? [];
    final role = session?.user.role.toLowerCase() ?? '';
    final isFullAdmin = isAdmin ||
        role == 'admin' ||
        role == 'academyowner' ||
        role == 'owner' ||
        role == 'manager';

    if (isFullAdmin) {
      return ['staff', 'manager', 'kiosk'];
    }

    if (role == 'staff' ||
        caps.contains('student.manage') ||
        caps.contains('finance.collect')) {
      return ['staff', 'kiosk'];
    }

    if (role == 'teacher' ||
        caps.contains('attendance.mark') ||
        caps.contains('attendance.finalize')) {
      return ['teacher'];
    }

    if (role == 'student' || caps.contains('student.view_courses') || caps.contains('courses.read')) {
      return ['student'];
    }

    if (role == 'guardian' || role == 'parent') {
      return ['parent'];
    }

    if (role == 'kiosk' || caps.contains('kiosk.access')) {
      return ['kiosk'];
    }

    // Default: parent role can only access parent shell
    return ['parent'];
  }

  AuthState copyWith({
    bool? isLoading,
    String? errorMessage,
    AuthSessionResult? session,
    String? activeExperience,
    bool? isOtpSent,
    bool? isInitialPassword,
    bool? mustChangePassword,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      session: session ?? this.session,
      activeExperience: activeExperience ?? this.activeExperience,
      isOtpSent: isOtpSent ?? this.isOtpSent,
      isInitialPassword: isInitialPassword ?? this.isInitialPassword,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
    );
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  final controller = AuthController(repository);
  // Phase 1 (§52): هیچ داده‌ای از کاربر قبلی در حافظه/Providerها باقی نمی‌ماند.
  controller.onSessionReset = () => resetUserScopedState(ref);
  // نشست منقضی/حساب غیرفعال (۴۰۱ بدون Refresh موفق) → خروج واقعی از UI، نه ماندن در حالت «واردشده» بدون توکن.
  ApiClient.onSessionExpired = () {
    if (controller.mounted && controller.hasActiveSession) controller.logout();
  };
  return controller;
});

class AuthController extends StateNotifier<AuthState> {
  final AuthRepository _repository;

  AuthController(this._repository, [AuthState? initialState])
      : super(initialState ?? const AuthState());

  /// پاک‌سازی داده‌های وابسته به کاربر (Phase 1 — تعویض کاربر). توسط Provider تنظیم می‌شود.
  void Function()? onSessionReset;

  bool get hasActiveSession => state.session != null;

  /// ورود با نام کاربری و کلمه عبور (با پشتیبانی از کاربر اولیه admin/admin)
  Future<Result<AuthSessionResult>> loginWithPassword(
      String username, String password) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _repository.loginWithPassword(username, password);

    if (result.isSuccess) {
      onSessionReset?.call();
      final session = result.value;
      final initialExp = _resolveInitialExperience(session);

      SyncOwnership.currentUserId = session.user.userId;
      state = state.copyWith(
        isLoading: false,
        session: session,
        activeExperience: initialExp,
        isInitialPassword: session.isInitialPassword,
        mustChangePassword: session.mustChangePassword,
      );
      return Result.success(session);
    } else {
      state =
          state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  /// تغییر رمز عبور کاربر جاری
  Future<Result<bool>> changePassword(
      String oldPassword, String newPassword) async {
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
      state = state.copyWith(isLoading: false, isInitialPassword: false, mustChangePassword: false);
      return Result.success(true);
    } else {
      state =
          state.copyWith(isLoading: false, errorMessage: result.error.message);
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
      state =
          state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<AuthSessionResult>> verifyOtp(
      String phoneNumber, String otpCode) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _repository.verifyOtp(phoneNumber, otpCode);

    if (result.isSuccess) {
      onSessionReset?.call();
      final session = result.value;
      final initialExp = _resolveInitialExperience(session);

      SyncOwnership.currentUserId = session.user.userId;
      state = state.copyWith(
        isLoading: false,
        session: session,
        activeExperience: initialExp,
        isInitialPassword: session.isInitialPassword,
        mustChangePassword: session.mustChangePassword,
      );
      return Result.success(session);
    } else {
      state =
          state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<AuthSessionResult>> register(String phoneNumber,
      String password, String confirmPassword, String? fullName) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _repository.register(
      phoneNumber: phoneNumber,
      password: password,
      confirmPassword: confirmPassword,
      fullName: fullName,
    );

    if (result.isSuccess) {
      onSessionReset?.call();
      final session = result.value;
      final initialExp = _resolveInitialExperience(session);

      SyncOwnership.currentUserId = session.user.userId;
      state = state.copyWith(
        isLoading: false,
        session: session,
        activeExperience: initialExp,
        isInitialPassword: session.isInitialPassword,
        mustChangePassword: session.mustChangePassword,
      );
      return Result.success(session);
    } else {
      state =
          state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  String _resolveInitialExperience(AuthSessionResult session) {
    final role = session.user.role.toLowerCase();
    final caps = session.user.capabilities;

    if (role == 'admin' || role == 'academyowner' || role == 'owner') {
      return 'staff';
    }
    if (role == 'manager' || caps.contains('academy.manage')) return 'manager';
    if (role == 'staff' || caps.contains('student.manage')) return 'staff';
    if (role == 'teacher' || caps.contains('attendance.finalize')) {
      return 'teacher';
    }
    // هنرجو را قبل از اولیا بررسی کن تا به اشتباه به ParentShell نرود
    if (role == 'student' || caps.contains('student.view_courses') || caps.contains('courses.read') || role.contains('student') || role.contains('هنرجو')) {
      return 'student';
    }
    if (role == 'guardian' || role == 'parent' || role.contains('guardian') || role.contains('parent') || role.contains('ولی')) {
      return 'parent';
    }
    if (role == 'kiosk' || caps.contains('kiosk.access')) return 'kiosk';
    return 'student'; // فال‌بک امن‌تر برای جلوگیری از هدایت ناخواسته به پرتال اولیا
  }

  bool switchExperience(String experience) {
    if (!state.allowedExperiences.contains(experience)) {
      return false;
    }

    state = state.copyWith(activeExperience: experience);
    return true;
  }

  List<String> get allowedExperiences => state.allowedExperiences;

  void logout() {
    SyncOwnership.currentUserId = null;
    state = const AuthState();
    onSessionReset?.call();
    _repository.logout().catchError((_) {});
  }
}

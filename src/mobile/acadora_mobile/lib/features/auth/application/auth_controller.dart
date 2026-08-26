import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/auth_repository.dart';
import '../../../core/result.dart';

class AuthState {
  final bool isLoading;
  final String? errorMessage;
  final AuthSessionResult? session;
  final String activeExperience; // 'teacher', 'parent', 'student', 'kiosk'
  final bool isOtpSent;

  const AuthState({
    this.isLoading = false,
    this.errorMessage,
    this.session,
    this.activeExperience = 'parent',
    this.isOtpSent = false,
  });

  bool get isAuthenticated => session != null;

  AuthState copyWith({
    bool? isLoading,
    String? errorMessage,
    AuthSessionResult? session,
    String? activeExperience,
    bool? isOtpSent,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      session: session ?? this.session,
      activeExperience: activeExperience ?? this.activeExperience,
      isOtpSent: isOtpSent ?? this.isOtpSent,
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
      // Resolve initial experience based on capabilities
      String initialExperience = 'parent';
      if (session.user.capabilities.contains('attendance.finalize')) {
        initialExperience = 'teacher';
      } else if (session.user.capabilities.contains('kiosk.access')) {
        initialExperience = 'kiosk';
      }

      state = state.copyWith(
        isLoading: false,
        session: session,
        activeExperience: initialExperience,
      );
      return Result.success(session);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  void switchExperience(String experience) {
    // اصلاح M7: بررسی capability قبل از سوئیچ اگر کاربر لاگین کرده باشد
    final caps = state.session?.user.capabilities;
    final isAllowed = caps == null || _isExperienceAllowed(experience, caps);

    if (isAllowed) {
      state = state.copyWith(activeExperience: experience);
    }
  }

  /// بررسی می‌کند که آیا کاربر مجوز این شل را دارد
  bool _isExperienceAllowed(String experience, List<String> capabilities) {
    return switch (experience) {
      'teacher' => capabilities.contains('attendance.mark') ||
          capabilities.contains('attendance.finalize'),
      'parent' => true, // همه کاربران می‌توانند پوسته والد را ببینند
      'student' => true, // همه کاربران می‌توانند پوسته هنرجو را ببینند
      'staff' => capabilities.contains('finance.collect') ||
          capabilities.contains('student.manage'),
      'kiosk' => capabilities.contains('kiosk.checkin') ||
          capabilities.contains('kiosk.access'),
      _ => false,
    };
  }

  /// لیست شل‌هایی که کاربر به آن‌ها دسترسی دارد
  List<String> get allowedExperiences {
    final caps = state.session?.user.capabilities;
    if (caps == null) {
      return ['teacher', 'parent', 'student', 'staff', 'kiosk'];
    }
    return [
      if (_isExperienceAllowed('teacher', caps)) 'teacher',
      if (_isExperienceAllowed('parent', caps)) 'parent',
      if (_isExperienceAllowed('student', caps)) 'student',
      if (_isExperienceAllowed('staff', caps)) 'staff',
      if (_isExperienceAllowed('kiosk', caps)) 'kiosk',
    ];
  }

  void logout() {
    state = const AuthState();
  }
}

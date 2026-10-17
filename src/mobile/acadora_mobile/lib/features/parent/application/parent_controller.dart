import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/application/auth_controller.dart';
import '../data/parent_repository.dart';
import '../../../core/result.dart';

class ParentState {
  final bool isLoading;
  final String? errorMessage;
  final List<ChildProfileModel> children;
  final int selectedChildIndex;
  final List<ChildCourseScheduleModel> activeChildSchedule;
  final bool makeupBookedSuccess;

  const ParentState({
    this.isLoading = false,
    this.errorMessage,
    this.children = const [],
    this.selectedChildIndex = 0,
    this.activeChildSchedule = const [],
    this.makeupBookedSuccess = false,
  });

  ChildProfileModel? get activeChild =>
      children.isNotEmpty && selectedChildIndex < children.length ? children[selectedChildIndex] : null;

  ParentState copyWith({
    bool? isLoading,
    String? errorMessage,
    List<ChildProfileModel>? children,
    int? selectedChildIndex,
    List<ChildCourseScheduleModel>? activeChildSchedule,
    bool? makeupBookedSuccess,
  }) {
    return ParentState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      children: children ?? this.children,
      selectedChildIndex: selectedChildIndex ?? this.selectedChildIndex,
      activeChildSchedule: activeChildSchedule ?? this.activeChildSchedule,
      makeupBookedSuccess: makeupBookedSuccess ?? this.makeupBookedSuccess,
    );
  }
}

final parentControllerProvider = StateNotifierProvider<ParentController, ParentState>((ref) {
  final repository = ref.watch(parentRepositoryProvider);
  final authState = ref.watch(authControllerProvider);
  return ParentController(repository, authState);
});

class ParentController extends StateNotifier<ParentState> {
  final ParentRepository _repository;
  final AuthState? _authState;

  /// فرزندان هنگام ساخت Controller از سرور خوانده می‌شوند؛ پس از خروج/تعویض کاربر Provider باطل (invalidate)
  /// و Controller تازه برای کاربر جدید ساخته می‌شود.
  ParentController(this._repository, [this._authState]) : super(const ParentState()) {
    final role = _authState?.session?.user.role.toLowerCase() ?? '';
    if (role != 'student') {
      loadChildren();
    }
  }

  /// Phase 1: ولی از روی توکن در سرور شناخته می‌شود؛ هیچ guardianId/نام/تلفن/کد ملی از کلاینت ارسال نمی‌شود.
  Future<void> loadChildren() async {
    final role = _authState?.session?.user.role.toLowerCase() ?? '';
    if (role == 'student') {
      state = state.copyWith(isLoading: false, children: const []);
      return;
    }
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _repository.getFamilyChildren();
    if (!mounted) return; // disposed during logout / user switch
    if (result.isSuccess) {
      final children = result.value;
      state = state.copyWith(
        isLoading: false,
        children: children,
        selectedChildIndex: 0,
        activeChildSchedule: children.isEmpty ? const [] : state.activeChildSchedule,
      );
      if (children.isNotEmpty) {
        await _loadScheduleForChild(children[0].studentId);
      }
    } else {
      if (result.error.code == 'me.not_guardian') {
        state = state.copyWith(isLoading: false, children: const []);
        return;
      }
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
    }
  }

  Future<void> selectChild(int index) async {
    if (index >= 0 && index < state.children.length) {
      state = state.copyWith(selectedChildIndex: index);
      await _loadScheduleForChild(state.children[index].studentId);
    }
  }

  Future<void> _loadScheduleForChild(String studentId) async {
    final scheduleResult = await _repository.getChildSchedule(studentId);
    if (!mounted) return; // disposed during logout / user switch
    if (scheduleResult.isSuccess) {
      state = state.copyWith(activeChildSchedule: scheduleResult.value);
    } else {
      state = state.copyWith(
          activeChildSchedule: const [], errorMessage: scheduleResult.error.message);
    }
  }

  Future<Result<bool>> bookMakeupSession(String courseId, String sessionDate) async {
    state = state.copyWith(makeupBookedSuccess: true);
    return Result.success(true);
  }
}

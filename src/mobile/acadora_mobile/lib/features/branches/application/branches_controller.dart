import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/branches_repository.dart';
import '../../../core/result.dart';

class BranchesState {
  final List<BranchModel> branches;
  final BranchModel? currentBranch;
  final List<RoomScheduleModel> roomSchedules;
  final List<TeacherDispatchModel> teacherDispatches;
  final bool isLoading;
  final bool isSuccess;
  final String? errorMessage;

  const BranchesState({
    this.branches = const [],
    this.currentBranch,
    this.roomSchedules = const [],
    this.teacherDispatches = const [],
    this.isLoading = false,
    this.isSuccess = false,
    this.errorMessage,
  });

  BranchesState copyWith({
    List<BranchModel>? branches,
    BranchModel? currentBranch,
    List<RoomScheduleModel>? roomSchedules,
    List<TeacherDispatchModel>? teacherDispatches,
    bool? isLoading,
    bool? isSuccess,
    String? errorMessage,
  }) {
    return BranchesState(
      branches: branches ?? this.branches,
      currentBranch: currentBranch ?? this.currentBranch,
      roomSchedules: roomSchedules ?? this.roomSchedules,
      teacherDispatches: teacherDispatches ?? this.teacherDispatches,
      isLoading: isLoading ?? this.isLoading,
      isSuccess: isSuccess ?? this.isSuccess,
      errorMessage: errorMessage,
    );
  }
}

final branchesControllerProvider = StateNotifierProvider<BranchesController, BranchesState>((ref) {
  final repository = ref.watch(branchesRepositoryProvider);
  return BranchesController(repository);
});

class BranchesController extends StateNotifier<BranchesState> {
  final BranchesRepository _repository;

  BranchesController(this._repository)
      : super(BranchesState(
          branches: BranchesRepository.sampleBranches,
          currentBranch: BranchesRepository.sampleBranches.firstWhere((b) => b.isCurrent, orElse: () => BranchesRepository.sampleBranches.first),
          roomSchedules: BranchesRepository.sampleRoomSchedules,
        )) {
    loadInitialData();
  }

  Future<void> loadInitialData() async {
    state = state.copyWith(isLoading: true);

    final branchesRes = await _repository.getBranches();
    final dispatchesRes = await _repository.getTeacherDispatches();

    if (branchesRes.isSuccess) {
      final list = branchesRes.value;
      final current = list.firstWhere((b) => b.isCurrent, orElse: () => list.first);

      final roomsRes = await _repository.getRoomSchedules(current.branchId);

      state = state.copyWith(
        isLoading: false,
        branches: list,
        currentBranch: current,
        roomSchedules: roomsRes.isSuccess ? roomsRes.value : [],
        teacherDispatches: dispatchesRes.isSuccess ? dispatchesRes.value : [],
      );
    }
  }

  Future<void> switchBranch(String branchId) async {
    state = state.copyWith(isLoading: true);

    final updatedBranches = state.branches.map((b) {
      return b.copyWith(isCurrent: b.branchId == branchId);
    }).toList();

    final newCurrent = updatedBranches.firstWhere((b) => b.branchId == branchId);
    final roomsRes = await _repository.getRoomSchedules(branchId);

    state = state.copyWith(
      isLoading: false,
      isSuccess: true,
      branches: updatedBranches,
      currentBranch: newCurrent,
      roomSchedules: roomsRes.isSuccess ? roomsRes.value : [],
    );
  }
}

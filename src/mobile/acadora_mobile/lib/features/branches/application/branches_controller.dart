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

  Future<void> createBranch({
    required String name,
    required String address,
    required String phone,
    bool isOnline = false,
  }) async {
    final newBranch = BranchModel(
      branchId: 'br-${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      address: address,
      phone: phone,
      roomsCount: 0,
      activeClassesCount: 0,
      isCurrent: false,
      isOnline: isOnline,
    );
    final updatedList = [...state.branches, newBranch];
    state = state.copyWith(branches: updatedList, isSuccess: true);
  }

  Future<void> updateBranch(BranchModel updated) async {
    final updatedList = state.branches.map((b) => b.branchId == updated.branchId ? updated : b).toList();
    BranchModel? current = state.currentBranch;
    if (current != null && current.branchId == updated.branchId) {
      current = updated;
    }
    state = state.copyWith(
      branches: updatedList,
      currentBranch: current,
      isSuccess: true,
    );
  }

  Future<void> createRoom({
    required String branchId,
    required String roomName,
    required int capacity,
    String roomType = 'art_studio',
    String status = 'available',
    required String timeSlotJalali,
    String? currentClassTitle,
    String? instructorName,
  }) async {
    final newRoom = RoomScheduleModel(
      roomId: 'rm-${DateTime.now().millisecondsSinceEpoch}',
      branchId: branchId,
      roomName: roomName,
      capacity: capacity,
      roomType: roomType,
      status: status,
      timeSlotJalali: timeSlotJalali,
      currentClassTitle: currentClassTitle,
      instructorName: instructorName,
    );
    final updatedRooms = [...state.roomSchedules, newRoom];
    final updatedBranches = state.branches.map((b) {
      if (b.branchId == branchId) {
        return b.copyWith(roomsCount: b.roomsCount + 1);
      }
      return b;
    }).toList();
    BranchModel? current = state.currentBranch;
    if (current != null && current.branchId == branchId) {
      current = current.copyWith(roomsCount: current.roomsCount + 1);
    }
    state = state.copyWith(
      roomSchedules: updatedRooms,
      branches: updatedBranches,
      currentBranch: current,
      isSuccess: true,
    );
  }

  Future<void> updateRoom(RoomScheduleModel updated) async {
    final updatedList = state.roomSchedules.map((r) => r.roomId == updated.roomId ? updated : r).toList();
    state = state.copyWith(
      roomSchedules: updatedList,
      isSuccess: true,
    );
  }

  Future<Result<bool>> deleteBranch(String branchId) async {
    final res = await _repository.deleteBranch(branchId);
    if (res.isSuccess) {
      final updatedList = state.branches.where((b) => b.branchId != branchId).toList();
      BranchModel? current = state.currentBranch;
      if (current != null && current.branchId == branchId) {
        current = updatedList.isNotEmpty ? updatedList.first : null;
      }
      state = state.copyWith(branches: updatedList, currentBranch: current, isSuccess: true);
      return Result.success(true);
    } else {
      state = state.copyWith(errorMessage: res.error.message);
      return res;
    }
  }

  Future<Result<bool>> deleteRoom(String roomId) async {
    final res = await _repository.deleteRoom(roomId);
    if (res.isSuccess) {
      final updatedRooms = state.roomSchedules.where((r) => r.roomId != roomId).toList();
      state = state.copyWith(roomSchedules: updatedRooms, isSuccess: true);
      return Result.success(true);
    } else {
      state = state.copyWith(errorMessage: res.error.message);
      return res;
    }
  }

  Future<Result<TeacherDispatchModel>> addTeacherDispatch({
    required String teacherId,
    required String teacherName,
    required String specialty,
    required List<String> assignedBranches,
    required String weeklyScheduleSummary,
  }) async {
    final res = await _repository.addTeacherDispatch(
      teacherId: teacherId,
      teacherName: teacherName,
      specialty: specialty,
      assignedBranches: assignedBranches,
      weeklyScheduleSummary: weeklyScheduleSummary,
    );
    if (res.isSuccess) {
      state = state.copyWith(
        teacherDispatches: [...state.teacherDispatches, res.value],
        isSuccess: true,
      );
    }
    return res;
  }

  Future<Result<bool>> deleteTeacherDispatch(String teacherId) async {
    final res = await _repository.deleteTeacherDispatch(teacherId);
    if (res.isSuccess) {
      state = state.copyWith(
        teacherDispatches: state.teacherDispatches.where((d) => d.teacherId != teacherId).toList(),
        isSuccess: true,
      );
    }
    return res;
  }
}



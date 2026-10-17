import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/branches_repository.dart';
import '../../../core/result.dart';
import '../../auth/application/auth_controller.dart';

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

  BranchesController(this._repository) : super(const BranchesState()) {
    loadInitialData();
  }

  Future<void>? _initialLoadFuture;

  Future<void> loadInitialData({bool force = false}) {
    if (force) {
      _initialLoadFuture = null;
    }
    _initialLoadFuture ??= _doLoadInitialData();
    return _initialLoadFuture!;
  }

  Future<void> refresh() async {
    _initialLoadFuture = null;
    await _doLoadInitialData();
  }

  Future<void> _doLoadInitialData() async {
    state = state.copyWith(isLoading: true);

    final branchesRes = await _repository.getBranches();
    final dispatchesRes = await _repository.getTeacherDispatches();

    if (branchesRes.isSuccess) {
      final list = branchesRes.value;
      final current = list.where((b) => b.isCurrent).firstOrNull ?? list.firstOrNull;

      final roomsRes = current != null
          ? await _repository.getRoomSchedules(current.branchId)
          : null;

      state = state.copyWith(
        isLoading: false,
        branches: list,
        currentBranch: current,
        roomSchedules: (roomsRes != null && roomsRes.isSuccess) ? roomsRes.value : [],
        teacherDispatches: dispatchesRes.isSuccess ? dispatchesRes.value : [],
      );
    } else {
      state = state.copyWith(isLoading: false, errorMessage: branchesRes.error.message);
    }
  }

  Future<void> switchBranch(String branchId) async {
    state = state.copyWith(isLoading: true);

    final updatedBranches = state.branches.map((b) {
      return b.copyWith(isCurrent: b.branchId == branchId);
    }).toList();

    final newCurrent = updatedBranches.where((b) => b.branchId == branchId).firstOrNull;
    final roomsRes = await _repository.getRoomSchedules(branchId);

    state = state.copyWith(
      isLoading: false,
      isSuccess: true,
      branches: updatedBranches,
      currentBranch: newCurrent,
      roomSchedules: roomsRes.isSuccess ? roomsRes.value : [],
    );
  }

  Future<Result<BranchModel>> createBranch({
    required String name,
    required String address,
    required String phone,
    String? code,
    bool isOnline = false,
  }) async {
    final res = await _repository.addBranch(
      name: name,
      address: address,
      phone: phone,
      code: (code != null && code.isNotEmpty)
          ? code
          : (name.length >= 3 ? name.substring(0, 3).toUpperCase() : 'BR'),
      isOnline: isOnline,
    );
    if (res.isSuccess) {
      final newBranch = res.value.copyWith(isOnline: isOnline);
      final alreadyExists =
          state.branches.any((b) => b.branchId == newBranch.branchId);
      final updatedList = alreadyExists
          ? state.branches
              .map((b) => b.branchId == newBranch.branchId ? newBranch : b)
              .toList()
          : [...state.branches, newBranch];
      state = state.copyWith(
        branches: updatedList,
        currentBranch: state.currentBranch ?? newBranch,
        isSuccess: true,
      );
      return Result.success(newBranch);
    } else {
      state = state.copyWith(errorMessage: res.error.message);
      return res;
    }
  }

  Future<Result<BranchModel>> updateBranch(BranchModel updated) async {
    final res = await _repository.updateBranch(updated);
    if (res.isSuccess) {
      final updatedModel = updated.copyWith(
        name: res.value.name.isNotEmpty ? res.value.name : updated.name,
        code: res.value.code.isNotEmpty ? res.value.code : updated.code,
        address: res.value.address.isNotEmpty ? res.value.address : updated.address,
        phone: res.value.phone.isNotEmpty ? res.value.phone : updated.phone,
      );
      final updatedList = state.branches
          .map((b) => b.branchId == updatedModel.branchId ? updatedModel : b)
          .toList();
      BranchModel? current = state.currentBranch;
      if (current != null && current.branchId == updatedModel.branchId) {
        current = updatedModel;
      }
      state = state.copyWith(
        branches: updatedList,
        currentBranch: current,
        isSuccess: true,
      );
      return Result.success(updatedModel);
    } else {
      state = state.copyWith(errorMessage: res.error.message);
      return res;
    }
  }

  Future<Result<RoomScheduleModel>> createRoom({
    required String branchId,
    required String roomName,
    required int capacity,
    String roomType = 'art_studio',
    String status = 'available',
    required String timeSlotJalali,
    String? currentClassTitle,
    String? instructorName,
  }) async {
    final localRoom = RoomScheduleModel(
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

    final res = await _repository.addRoom(
      branchId: branchId,
      roomName: roomName,
      roomType: roomType,
      capacity: capacity,
    );

    final roomToSave = res.isSuccess
        ? res.value.copyWith(
            timeSlotJalali: timeSlotJalali,
            currentClassTitle: currentClassTitle,
            instructorName: instructorName,
          )
        : localRoom;

    final updatedRooms = [...state.roomSchedules, roomToSave];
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
    return Result.success(roomToSave);
  }

  Future<Result<RoomScheduleModel>> updateRoom(RoomScheduleModel updated) async {
    await _repository.updateRoom(updated);
    final updatedList = state.roomSchedules
        .map((r) => r.roomId == updated.roomId ? updated : r)
        .toList();
    state = state.copyWith(
      roomSchedules: updatedList,
      isSuccess: true,
    );
    return Result.success(updated);
  }

  Future<Result<bool>> deleteBranch(String branchId) async {
    final res = await _repository.deleteBranch(branchId);
    if (res.isSuccess) {
      final updatedList = state.branches.where((b) => b.branchId != branchId).toList();
      BranchModel? current = state.currentBranch;
      List<RoomScheduleModel> updatedRooms = state.roomSchedules;

      if (current != null && current.branchId == branchId) {
        current = updatedList.isNotEmpty ? updatedList.first.copyWith(isCurrent: true) : null;
        if (current != null) {
          final roomsRes = await _repository.getRoomSchedules(current.branchId);
          updatedRooms = roomsRes.isSuccess ? roomsRes.value : [];
        } else {
          updatedRooms = [];
        }
      }

      state = state.copyWith(
        branches: updatedList,
        currentBranch: current,
        roomSchedules: updatedRooms,
        isSuccess: true,
      );
      await refresh();
      return Result.success(true);
    } else {
      state = state.copyWith(errorMessage: res.error.message);
      return res;
    }
  }

  Future<Result<bool>> deleteRoom(String branchId, String roomId) async {
    final res = await _repository.deleteRoom(branchId, roomId);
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



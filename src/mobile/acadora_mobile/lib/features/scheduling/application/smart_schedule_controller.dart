import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/smart_schedule_repository.dart';

class SmartScheduleState {
  final bool isLoading;
  final ScheduleSuggestionResultModel? result;
  final String? errorMessage;

  const SmartScheduleState({
    this.isLoading = false,
    this.result,
    this.errorMessage,
  });

  SmartScheduleState copyWith({
    bool? isLoading,
    ScheduleSuggestionResultModel? result,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SmartScheduleState(
      isLoading: isLoading ?? this.isLoading,
      result: result ?? this.result,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final smartScheduleControllerProvider = StateNotifierProvider<SmartScheduleController, SmartScheduleState>((ref) {
  final repository = ref.watch(smartScheduleRepositoryProvider);
  return SmartScheduleController(repository);
});

class SmartScheduleController extends StateNotifier<SmartScheduleState> {
  final SmartScheduleRepository _repository;

  SmartScheduleController(this._repository) : super(const SmartScheduleState());

  Future<void> suggestSlots({
    required String teacherPersonId,
    required String branchId,
    String? roomId,
    required int desiredDurationMinutes,
    int? maxResults,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    final result = await _repository.suggestSlots(
      teacherPersonId: teacherPersonId,
      branchId: branchId,
      roomId: roomId,
      desiredDurationMinutes: desiredDurationMinutes,
      maxResults: maxResults,
    );

    if (result.isSuccess) {
      state = state.copyWith(isLoading: false, result: result.value);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
    }
  }
}

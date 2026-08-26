import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/online_classroom_repository.dart';
import '../../../core/result.dart';

class OnlineClassroomState {
  final bool isLoading;
  final OnlineLiveSessionModel? liveSession;
  final List<WhiteboardRecordingItem> recordings;
  final List<StudentAssignmentItem> assignments;
  final bool isMicMuted;
  final bool isCameraOff;
  final List<String> chatMessages;
  final bool isAssignmentSubmitted;

  const OnlineClassroomState({
    this.isLoading = false,
    this.liveSession,
    this.recordings = const [],
    this.assignments = const [],
    this.isMicMuted = false,
    this.isCameraOff = false,
    this.chatMessages = const [],
    this.isAssignmentSubmitted = false,
  });

  OnlineClassroomState copyWith({
    bool? isLoading,
    OnlineLiveSessionModel? liveSession,
    List<WhiteboardRecordingItem>? recordings,
    List<StudentAssignmentItem>? assignments,
    bool? isMicMuted,
    bool? isCameraOff,
    List<String>? chatMessages,
    bool? isAssignmentSubmitted,
  }) {
    return OnlineClassroomState(
      isLoading: isLoading ?? this.isLoading,
      liveSession: liveSession ?? this.liveSession,
      recordings: recordings ?? this.recordings,
      assignments: assignments ?? this.assignments,
      isMicMuted: isMicMuted ?? this.isMicMuted,
      isCameraOff: isCameraOff ?? this.isCameraOff,
      chatMessages: chatMessages ?? this.chatMessages,
      isAssignmentSubmitted: isAssignmentSubmitted ?? this.isAssignmentSubmitted,
    );
  }
}

final onlineClassroomControllerProvider =
    StateNotifierProvider<OnlineClassroomController, OnlineClassroomState>((ref) {
  final repository = ref.watch(onlineClassroomRepositoryProvider);
  return OnlineClassroomController(repository);
});

class OnlineClassroomController extends StateNotifier<OnlineClassroomState> {
  final OnlineClassroomRepository _repository;

  OnlineClassroomController(this._repository) : super(const OnlineClassroomState()) {
    loadClassroomData();
  }

  Future<void> loadClassroomData() async {
    state = state.copyWith(isLoading: true);

    final liveResult = await _repository.getActiveLiveSession();
    final recordingsResult = await _repository.getRecordingsArchive();
    final assignmentsResult = await _repository.getAssignments();

    state = state.copyWith(
      isLoading: false,
      liveSession: liveResult.isSuccess ? liveResult.value : null,
      recordings: recordingsResult.isSuccess ? recordingsResult.value : [],
      assignments: assignmentsResult.isSuccess ? assignmentsResult.value : [],
      chatMessages: [
        'استاد: سلام به همگی، به کارگاه خوش آمدید.',
        'آوا: سلام استاد، قلم نوری من متصل شد.',
      ],
    );
  }

  void toggleMic() {
    state = state.copyWith(isMicMuted: !state.isMicMuted);
  }

  void toggleCamera() {
    state = state.copyWith(isCameraOff: !state.isCameraOff);
  }

  void sendLiveChatMessage(String text) {
    if (text.trim().isEmpty) return;
    final updated = List<String>.from(state.chatMessages)..add('شما: ${text.trim()}');
    state = state.copyWith(chatMessages: updated);
  }

  Future<Result<bool>> submitAssignment(String assignmentId, String fileName) async {
    final result = await _repository.submitAssignment(assignmentId, fileName);
    if (result.isSuccess) {
      final updatedAssignments = state.assignments.map((a) {
        if (a.assignmentId == assignmentId) {
          return StudentAssignmentItem(
            assignmentId: a.assignmentId,
            title: a.title,
            dueDate: a.dueDate,
            submittedFileName: fileName,
            isSubmitted: true,
          );
        }
        return a;
      }).toList();

      state = state.copyWith(
        assignments: updatedAssignments,
        isAssignmentSubmitted: true,
      );
    }
    return result;
  }
}

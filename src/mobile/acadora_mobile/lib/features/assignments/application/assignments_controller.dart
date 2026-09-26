import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/assignments_repository.dart';
import '../../../core/result.dart';

class AssignmentsState {
  final List<AssignmentModel> assignments;
  final String? selectedClassId;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;

  const AssignmentsState({
    this.assignments = const [],
    this.selectedClassId,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  AssignmentsState copyWith({
    List<AssignmentModel>? assignments,
    String? selectedClassId,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
  }) {
    return AssignmentsState(
      assignments: assignments ?? this.assignments,
      selectedClassId: selectedClassId ?? this.selectedClassId,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: errorMessage,
    );
  }
}

final assignmentsControllerProvider =
    StateNotifierProvider<AssignmentsController, AssignmentsState>((ref) {
  final repository = ref.watch(assignmentsRepositoryProvider);
  return AssignmentsController(repository);
});

class AssignmentsController extends StateNotifier<AssignmentsState> {
  final AssignmentsRepository _repository;

  AssignmentsController(this._repository)
      : super(AssignmentsState(assignments: _repository.getAssignments())) {
    _repository.addListener(_onRepositoryChanged);
    loadAssignments();
  }

  @override
  void dispose() {
    _repository.removeListener(_onRepositoryChanged);
    super.dispose();
  }

  void _onRepositoryChanged() {
    state = state.copyWith(
      assignments: _repository.getAssignments(classId: state.selectedClassId),
    );
  }

  Future<void> loadAssignments({String? classId, String? teacherName}) async {
    state = state.copyWith(isLoading: true, selectedClassId: classId);
    final res = await _repository.fetchAssignments(classId: classId, teacherName: teacherName);
    if (!mounted) return;
    final list = _repository.getAssignments(classId: classId, teacherName: teacherName);
    // Phase 6: a server failure is surfaced through errorMessage instead of silently showing the cache as fresh.
    state = state.copyWith(
      isLoading: false,
      assignments: list,
      errorMessage: res.isFailure ? res.error.message : null,
    );
  }

  List<AssignmentSubmissionModel> getSubmissions(String assignmentId) {
    return _repository.getSubmissionsForAssignment(assignmentId);
  }

  Future<Result<AssignmentModel>> createAssignment({
    required String classId,
    required String courseTitle,
    required String instructorName,
    required int sessionNumber,
    required String title,
    required String description,
    required String dueDateJalali,
    String dueTime = '۲۳:۵۹',
    DateTime? dueDate,
    int maxScore = 100,
    String? attachmentFileName,
    String? attachmentUrl,
    int? attachmentSizeBytes,
    int totalStudentsCount = 5,
  }) async {
    state = state.copyWith(isSubmitting: true);
    final result = await _repository.createAssignment(
      classId: classId,
      courseTitle: courseTitle,
      instructorName: instructorName,
      sessionNumber: sessionNumber,
      title: title,
      description: description,
      dueDateJalali: dueDateJalali,
      dueTime: dueTime,
      dueDate: dueDate,
      maxScore: maxScore,
      attachmentFileName: attachmentFileName,
      attachmentUrl: attachmentUrl,
      attachmentSizeBytes: attachmentSizeBytes,
      totalStudentsCount: totalStudentsCount,
    );
    state = state.copyWith(isSubmitting: false);
    return result;
  }

  Future<Result<Map<String, dynamic>>> uploadAttachment({
    required String fileName,
    required int sizeBytes,
    List<int>? bytes,
    void Function(int sent, int total)? onProgress,
  }) async {
    return _repository.uploadAssignmentAttachment(
      fileName: fileName,
      fileSizeBytes: sizeBytes,
      bytes: bytes,
      onProgress: onProgress,
    );
  }

  Future<Result<String>> downloadAttachment(String assignmentId) async {
    return _repository.downloadAssignmentAttachment(assignmentId);
  }

  Future<Result<String>> downloadSubmission(String submissionId) async {
    return _repository.downloadSubmissionFile(submissionId);
  }

  Future<Result<AssignmentModel>> updateAssignment(AssignmentModel assignment) async {
    state = state.copyWith(isSubmitting: true);
    final result = await _repository.updateAssignment(assignment);
    state = state.copyWith(isSubmitting: false);
    return result;
  }

  Future<Result<bool>> deleteAssignment(String assignmentId) async {
    state = state.copyWith(isSubmitting: true);
    final result = await _repository.deleteAssignment(assignmentId);
    state = state.copyWith(isSubmitting: false);
    return result;
  }

  Future<Result<AssignmentSubmissionModel>> gradeSubmission({
    required String assignmentId,
    required String submissionId,
    required int score,
    required String teacherFeedback,
  }) async {
    state = state.copyWith(isSubmitting: true);
    final result = await _repository.gradeSubmission(
      assignmentId: assignmentId,
      submissionId: submissionId,
      score: score,
      teacherFeedback: teacherFeedback,
    );
    state = state.copyWith(isSubmitting: false);
    return result;
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/evaluations_repository.dart';
import '../../../core/result.dart';

class EvaluationsState {
  final List<ReportCardModel> reportCards;
  final ReportCardModel? selectedReportCard;
  final bool isLoading;
  final bool isSubmitting;
  final bool isSuccess;
  final String? errorMessage;

  const EvaluationsState({
    this.reportCards = const [],
    this.selectedReportCard,
    this.isLoading = false,
    this.isSubmitting = false,
    this.isSuccess = false,
    this.errorMessage,
  });

  EvaluationsState copyWith({
    List<ReportCardModel>? reportCards,
    ReportCardModel? selectedReportCard,
    bool? isLoading,
    bool? isSubmitting,
    bool? isSuccess,
    String? errorMessage,
  }) {
    return EvaluationsState(
      reportCards: reportCards ?? this.reportCards,
      selectedReportCard: selectedReportCard ?? this.selectedReportCard,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isSuccess: isSuccess ?? this.isSuccess,
      errorMessage: errorMessage,
    );
  }
}

final evaluationsControllerProvider =
    StateNotifierProvider<EvaluationsController, EvaluationsState>((ref) {
  final repository = ref.watch(evaluationsRepositoryProvider);
  return EvaluationsController(repository);
});

class EvaluationsController extends StateNotifier<EvaluationsState> {
  final EvaluationsRepository _repository;

  EvaluationsController(this._repository)
      : super(EvaluationsState(
          reportCards: _repository.getAllReportCards(),
          selectedReportCard: _repository.getAllReportCards().isNotEmpty
              ? _repository.getAllReportCards().first
              : null,
        )) {
    _repository.addListener(_onRepositoryChanged);
    loadAllReportCards();
  }

  @override
  void dispose() {
    _repository.removeListener(_onRepositoryChanged);
    super.dispose();
  }

  void _onRepositoryChanged() {
    final list = _repository.getAllReportCards();
    state = state.copyWith(
      reportCards: list,
      selectedReportCard: list.isNotEmpty ? list.first : null,
    );
  }

  Future<void> loadAllReportCards({String? teacherName, String? classId, String? studentId}) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final res = await _repository.fetchReportCards(teacherName: teacherName, classId: classId, studentId: studentId);
    final list = _repository.getAllReportCards(teacherName: teacherName, classId: classId, studentId: studentId);
    state = state.copyWith(
      isLoading: false,
      reportCards: list,
      selectedReportCard: list.isNotEmpty ? list.first : null,
      errorMessage: res.isFailure ? res.error.message : null,
    );
  }

  Future<void> loadStudentReportCards(String studentId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _repository.getStudentReportCards(studentId);
    if (result.isSuccess) {
      final list = result.value;
      state = state.copyWith(
        isLoading: false,
        reportCards: list,
        selectedReportCard: list.isNotEmpty ? list.first : null,
      );
    } else {
      state = state.copyWith(
        isLoading: false,
        errorMessage: result.error.message,
      );
    }
  }

  void selectReportCard(String reportCardId) {
    final found = state.reportCards.firstWhere(
      (rc) => rc.reportCardId == reportCardId,
      orElse: () => state.reportCards.first,
    );
    state = state.copyWith(selectedReportCard: found);
  }

  Future<Result<ReportCardModel>> submitEvaluation({
    required String studentId,
    required String studentName,
    String classId = 'cls-101',
    required String courseTitle,
    required String instructorName,
    required String termJalali,
    required String overallGrade,
    required List<SkillMetricModel> skills,
    List<String> strengths = const [],
    List<String> areasToImprove = const [],
    required String overallFeedback,
    required bool publishDirectly,
  }) async {
    state = state.copyWith(isSubmitting: true);

    final result = await _repository.submitReportCard(
      studentId: studentId,
      studentName: studentName,
      classId: classId,
      courseTitle: courseTitle,
      instructorName: instructorName,
      termJalali: termJalali,
      overallGrade: overallGrade,
      skills: skills,
      strengths: strengths,
      areasToImprove: areasToImprove,
      overallFeedback: overallFeedback,
      publishDirectly: publishDirectly,
    );

    if (result.isSuccess) {
      final newCard = result.value;
      state = state.copyWith(
        isSubmitting: false,
        isSuccess: true,
        selectedReportCard: newCard,
      );
      return Result.success(newCard);
    } else {
      state = state.copyWith(isSubmitting: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<ReportCardModel>> updateEvaluation(ReportCardModel card) async {
    state = state.copyWith(isSubmitting: true);
    final result = await _repository.updateReportCard(card);
    if (result.isSuccess) {
      state = state.copyWith(
        isSubmitting: false,
        selectedReportCard: result.value,
      );
      return Result.success(result.value);
    } else {
      state = state.copyWith(isSubmitting: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<bool>> deleteEvaluation(String reportCardId) async {
    state = state.copyWith(isSubmitting: true);
    final result = await _repository.deleteReportCard(reportCardId);
    state = state.copyWith(isSubmitting: false);
    return result;
  }
}

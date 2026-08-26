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

final evaluationsControllerProvider = StateNotifierProvider<EvaluationsController, EvaluationsState>((ref) {
  final repository = ref.watch(evaluationsRepositoryProvider);
  return EvaluationsController(repository);
});

class EvaluationsController extends StateNotifier<EvaluationsState> {
  final EvaluationsRepository _repository;

  EvaluationsController(this._repository) : super(const EvaluationsState()) {
    loadStudentReportCards('std-01');
  }

  Future<void> loadStudentReportCards(String studentId) async {
    state = state.copyWith(isLoading: true);
    final result = await _repository.getStudentReportCards(studentId);
    if (result.isSuccess) {
      final list = result.value;
      state = state.copyWith(
        isLoading: false,
        reportCards: list,
        selectedReportCard: list.isNotEmpty ? list.first : null,
      );
    }
  }

  void selectReportCard(String reportCardId) {
    final found = state.reportCards.firstWhere((rc) => rc.reportCardId == reportCardId);
    state = state.copyWith(selectedReportCard: found);
  }

  Future<Result<ReportCardModel>> submitEvaluation({
    required String studentId,
    required String studentName,
    required String courseTitle,
    required String instructorName,
    required String termJalali,
    required String overallGrade,
    required List<SkillMetricModel> skills,
    required String overallFeedback,
    required bool publishDirectly,
  }) async {
    state = state.copyWith(isSubmitting: true);

    final result = await _repository.submitReportCard(
      studentId: studentId,
      studentName: studentName,
      courseTitle: courseTitle,
      instructorName: instructorName,
      termJalali: termJalali,
      overallGrade: overallGrade,
      skills: skills,
      overallFeedback: overallFeedback,
      publishDirectly: publishDirectly,
    );

    if (result.isSuccess) {
      final newCard = result.value;
      state = state.copyWith(
        isSubmitting: false,
        isSuccess: true,
        reportCards: [newCard, ...state.reportCards],
        selectedReportCard: newCard,
      );
      return Result.success(newCard);
    } else {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: result.error.message,
      );
      return result;
    }
  }
}

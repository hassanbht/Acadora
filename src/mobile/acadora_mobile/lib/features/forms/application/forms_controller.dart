import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/forms_repository.dart';
import '../../../core/result.dart';

class FormsState {
  final List<FormTemplateModel> templates;
  final FormTemplateModel? selectedTemplate;
  final Map<String, dynamic> formValues;
  final bool hasSignature;
  final int signaturePointsCount;
  final List<FormSubmissionModel> submissions;
  final bool isSubmitting;
  final String? lastGeneratedHash;
  final bool isSubmissionSuccess;
  final String? errorMessage;

  const FormsState({
    this.templates = const [],
    this.selectedTemplate,
    this.formValues = const {},
    this.hasSignature = false,
    this.signaturePointsCount = 0,
    this.submissions = const [],
    this.isSubmitting = false,
    this.lastGeneratedHash,
    this.isSubmissionSuccess = false,
    this.errorMessage,
  });

  FormsState copyWith({
    List<FormTemplateModel>? templates,
    FormTemplateModel? selectedTemplate,
    Map<String, dynamic>? formValues,
    bool? hasSignature,
    int? signaturePointsCount,
    List<FormSubmissionModel>? submissions,
    bool? isSubmitting,
    String? lastGeneratedHash,
    bool? isSubmissionSuccess,
    String? errorMessage,
  }) {
    return FormsState(
      templates: templates ?? this.templates,
      selectedTemplate: selectedTemplate ?? this.selectedTemplate,
      formValues: formValues ?? this.formValues,
      hasSignature: hasSignature ?? this.hasSignature,
      signaturePointsCount: signaturePointsCount ?? this.signaturePointsCount,
      submissions: submissions ?? this.submissions,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      lastGeneratedHash: lastGeneratedHash ?? this.lastGeneratedHash,
      isSubmissionSuccess: isSubmissionSuccess ?? this.isSubmissionSuccess,
      errorMessage: errorMessage,
    );
  }
}

final formsControllerProvider = StateNotifierProvider<FormsController, FormsState>((ref) {
  final repository = ref.watch(formsRepositoryProvider);
  return FormsController(repository);
});

class FormsController extends StateNotifier<FormsState> {
  final FormsRepository _repository;

  FormsController(this._repository) : super(const FormsState()) {
    loadTemplates();
    loadSubmissions();
  }

  void loadTemplates() {
    final templates = _repository.getTemplates();
    state = state.copyWith(
      templates: templates,
      selectedTemplate: templates.isNotEmpty ? templates.first : null,
      formValues: {},
    );
  }

  Future<void> loadSubmissions() async {
    final result = await _repository.getSubmissions();
    if (result.isSuccess) {
      state = state.copyWith(submissions: result.value);
    }
  }

  void selectTemplate(String templateId) {
    final template = state.templates.firstWhere((t) => t.templateId == templateId);
    state = state.copyWith(
      selectedTemplate: template,
      formValues: {},
      hasSignature: false,
      signaturePointsCount: 0,
      isSubmissionSuccess: false,
      lastGeneratedHash: null,
    );
  }

  void setFieldValue(String fieldId, dynamic value) {
    final updated = Map<String, dynamic>.from(state.formValues);
    updated[fieldId] = value;
    state = state.copyWith(formValues: updated);
  }

  void updateSignature(List<Offset?> points) {
    final validPoints = points.where((p) => p != null).length;
    state = state.copyWith(
      hasSignature: validPoints > 0,
      signaturePointsCount: validPoints,
    );
  }

  void clearSignature() {
    state = state.copyWith(
      hasSignature: false,
      signaturePointsCount: 0,
    );
  }

  Future<Result<String>> submitCurrentForm({required String submitterName}) async {
    final template = state.selectedTemplate;
    if (template == null) {
      return Result.failure(const AppError(code: 'NO_TEMPLATE', message: 'الگوی فرم انتخاب نشده است'));
    }

    state = state.copyWith(isSubmitting: true);

    final rawSigData = 'strokes:${state.signaturePointsCount}:signed';
    final result = await _repository.submitForm(
      templateId: template.templateId,
      submitterName: submitterName,
      fieldValues: state.formValues,
      rawSignatureData: rawSigData,
    );

    if (result.isSuccess) {
      final newHash = result.value;
      final newSubmission = FormSubmissionModel(
        submissionId: 'sub-${DateTime.now().millisecondsSinceEpoch}',
        templateId: template.templateId,
        templateTitle: template.title,
        submitterName: submitterName,
        submittedAtJalali: 'امروز',
        status: 'pending',
        fieldValues: state.formValues,
        signatureHash: newHash,
      );

      final updatedSubmissions = [newSubmission, ...state.submissions];

      state = state.copyWith(
        isSubmitting: false,
        isSubmissionSuccess: true,
        lastGeneratedHash: newHash,
        submissions: updatedSubmissions,
      );
      return Result.success(newHash);
    } else {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: result.error.message,
      );
      return result;
    }
  }

  Future<void> updateStatus(String submissionId, String newStatus) async {
    final result = await _repository.updateSubmissionStatus(
      submissionId: submissionId,
      newStatus: newStatus,
    );

    if (result.isSuccess) {
      final updated = state.submissions.map((s) {
        if (s.submissionId == submissionId) {
          return s.copyWith(status: newStatus);
        }
        return s;
      }).toList();

      state = state.copyWith(submissions: updated);
    }
  }
}

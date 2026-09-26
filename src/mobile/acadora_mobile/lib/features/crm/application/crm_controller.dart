import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/crm_repository.dart';
import '../../../core/result.dart';

class CrmState {
  final List<PipelineStageInfo> stages;
  final List<LeadModel> leads;
  final String? selectedStageFilter;
  final bool isCreating;
  final bool isSuccess;
  final String? errorMessage;

  const CrmState({
    this.stages = const [],
    this.leads = const [],
    this.selectedStageFilter,
    this.isCreating = false,
    this.isSuccess = false,
    this.errorMessage,
  });

  CrmState copyWith({
    List<PipelineStageInfo>? stages,
    List<LeadModel>? leads,
    String? selectedStageFilter,
    bool? isCreating,
    bool? isSuccess,
    String? errorMessage,
  }) {
    return CrmState(
      stages: stages ?? this.stages,
      leads: leads ?? this.leads,
      selectedStageFilter: selectedStageFilter ?? this.selectedStageFilter,
      isCreating: isCreating ?? this.isCreating,
      isSuccess: isSuccess ?? this.isSuccess,
      errorMessage: errorMessage,
    );
  }
}

final crmControllerProvider = StateNotifierProvider<CrmController, CrmState>((ref) {
  final repository = ref.watch(crmRepositoryProvider);
  return CrmController(repository);
});

class CrmController extends StateNotifier<CrmState> {
  final CrmRepository _repository;

  CrmController(this._repository)
      : super(CrmState(
          stages: _repository.getPipelineStages(),
          leads: _repository.getLeadsSync(),
        )) {
    loadPipeline();
  }

  Future<void> loadPipeline() async {
    final result = await _repository.getLeads();
    if (result.isSuccess) {
      state = state.copyWith(leads: result.value);
    } else {
      // Phase 6: خطای سرور به UI گزارش می‌شود؛ لیست کش‌شده به‌عنوان داده تازه جا زده نمی‌شود.
      state = state.copyWith(errorMessage: result.error.message);
    }
  }

  Future<Result<bool>> moveLead({
    required String leadId,
    required String newStage,
    String? lostReason,
  }) async {
    final result = await _repository.updateLeadStage(
      leadId: leadId,
      newStage: newStage,
      lostReason: lostReason,
    );

    if (result.isSuccess) {
      final updated = state.leads.map((l) {
        if (l.leadId == leadId) {
          return l.copyWith(stage: newStage, lostReason: lostReason);
        }
        return l;
      }).toList();

      state = state.copyWith(leads: updated);
    }

    return result;
  }

  Future<Result<LeadModel>> createLead({
    required String fullName,
    required String phoneNumber,
    required LeadSource source,
    required String interestedCourseTitle,
    required String assignedStaffName,
    required String nextFollowupJalali,
    String? teacherName,
    String? notes,
  }) async {
    state = state.copyWith(isCreating: true);

    final result = await _repository.createLead(
      fullName: fullName,
      phoneNumber: phoneNumber,
      source: source,
      interestedCourseTitle: interestedCourseTitle,
      assignedStaffName: assignedStaffName,
      nextFollowupJalali: nextFollowupJalali,
      teacherName: teacherName,
      notes: notes,
    );

    if (result.isSuccess) {
      final newLead = result.value;
      state = state.copyWith(
        isCreating: false,
        isSuccess: true,
        leads: [newLead, ...state.leads],
      );
      return Result.success(newLead);
    } else {
      state = state.copyWith(
        isCreating: false,
        errorMessage: result.error.message,
      );
      return result;
    }
  }

  Future<Result<LeadModel>> updateLead({
    required String leadId,
    required String fullName,
    required String phoneNumber,
    required LeadSource source,
    required String interestedCourseTitle,
    required String assignedStaffName,
    required String nextFollowupJalali,
    String? teacherName,
    String? notes,
  }) async {
    final result = await _repository.updateLead(
      leadId: leadId,
      fullName: fullName,
      phoneNumber: phoneNumber,
      source: source,
      interestedCourseTitle: interestedCourseTitle,
      assignedStaffName: assignedStaffName,
      nextFollowupJalali: nextFollowupJalali,
      teacherName: teacherName,
      notes: notes,
    );

    if (result.isSuccess) {
      final updated = result.value;
      final newLeads = state.leads.map((l) => l.leadId == leadId ? updated : l).toList();
      state = state.copyWith(leads: newLeads);
    }

    return result;
  }

  Future<Result<bool>> deleteLead(String leadId) async {
    final result = await _repository.deleteLead(leadId);

    if (result.isSuccess) {
      final newLeads = state.leads.where((l) => l.leadId != leadId).toList();
      state = state.copyWith(leads: newLeads);
    }

    return result;
  }
}

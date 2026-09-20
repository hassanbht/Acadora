import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final crmRepositoryProvider = Provider<CrmRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return CrmRepository(apiClient);
});

enum LeadSource {
  instagram,
  website,
  referral,
  walkin,
  phoneCall,
}

class LeadModel {
  final String leadId;
  final String fullName;
  final String phoneNumber;
  final LeadSource source;
  final String interestedCourseTitle;
  final String assignedStaffName;
  final String stage; // 'new', 'contacted', 'interested', 'placement', 'offer', 'registered', 'lost'
  final String nextFollowupJalali;
  final String? notes;
  final String? lostReason;
  final String? teacherName;

  LeadModel({
    required this.leadId,
    required this.fullName,
    required this.phoneNumber,
    required this.source,
    required this.interestedCourseTitle,
    required this.assignedStaffName,
    required this.stage,
    required this.nextFollowupJalali,
    this.notes,
    this.lostReason,
    this.teacherName,
  });

  LeadModel copyWith({
    String? stage,
    String? lostReason,
    String? nextFollowupJalali,
    String? notes,
    String? teacherName,
  }) {
    return LeadModel(
      leadId: leadId,
      fullName: fullName,
      phoneNumber: phoneNumber,
      source: source,
      interestedCourseTitle: interestedCourseTitle,
      assignedStaffName: assignedStaffName,
      stage: stage ?? this.stage,
      nextFollowupJalali: nextFollowupJalali ?? this.nextFollowupJalali,
      notes: notes ?? this.notes,
      lostReason: lostReason ?? this.lostReason,
      teacherName: teacherName ?? this.teacherName,
    );
  }
}

class PipelineStageInfo {
  final String stageKey;
  final String title;
  final int badgeColorValue;

  const PipelineStageInfo({
    required this.stageKey,
    required this.title,
    required this.badgeColorValue,
  });
}

class CrmRepository {
  final ApiClient _apiClient;
  final List<LeadModel> _leads = [];

  CrmRepository(this._apiClient, [List<LeadModel>? initialLeads]) {
    if (initialLeads != null) {
      _leads.addAll(initialLeads);
    }
  }

  List<LeadModel> getLeadsSync() => List.unmodifiable(_leads);

  List<PipelineStageInfo> getPipelineStages() {
    return const [
      PipelineStageInfo(stageKey: 'new', title: 'سرنخ جدید', badgeColorValue: 0xFF0D9488),
      PipelineStageInfo(stageKey: 'contacted', title: 'تماس اولیه', badgeColorValue: 0xFF3B82F6),
      PipelineStageInfo(stageKey: 'interested', title: 'علاقه‌مند', badgeColorValue: 0xFF8B5CF6),
      PipelineStageInfo(stageKey: 'placement', title: 'تعیین سطح / مشاوره', badgeColorValue: 0xFFF59E0B),
      PipelineStageInfo(stageKey: 'offer', title: 'پیشنهاد دوره', badgeColorValue: 0xFFEC4899),
      PipelineStageInfo(stageKey: 'registered', title: 'ثبت‌نام قطعی 🎉', badgeColorValue: 0xFF10B981),
      PipelineStageInfo(stageKey: 'lost', title: 'انصراف / از دست رفته', badgeColorValue: 0xFFEF4444),
    ];
  }

  Future<Result<List<LeadModel>>> getLeads() async {
    try {
      final res = await _apiClient.get<List<LeadModel>>(
        ApiEndpoints.crmLeads,
        fromJson: (json) {
          if (json is List) {
            return json.map((e) {
              final map = e as Map<String, dynamic>;
              return LeadModel(
                leadId: map['leadId']?.toString() ?? map['id']?.toString() ?? '',
                fullName: map['fullName'] as String? ?? 'سرنخ جدید',
                phoneNumber: map['phoneNumber'] as String? ?? map['mobile'] as String? ?? '',
                source: LeadSource.values.firstWhere(
                  (s) => s.name.toLowerCase() == (map['source'] as String? ?? '').toLowerCase(),
                  orElse: () => LeadSource.instagram,
                ),
                interestedCourseTitle: map['interestedCourseTitle'] as String? ?? 'دوره تخصصی هنر',
                assignedStaffName: map['assignedStaffName'] as String? ?? 'مسئول ثبت‌نام',
                stage: map['stage'] as String? ?? 'new',
                nextFollowupJalali: map['nextFollowupJalali'] as String? ?? 'امروز',
                notes: map['notes'] as String?,
                lostReason: map['lostReason'] as String?,
                teacherName: map['teacherName'] as String? ?? map['teacher'] as String?,
              );
            }).toList();
          }
          return [];
        },
      );
      if (res.isSuccess) {
        _leads.clear();
        _leads.addAll(res.value);
        return res;
      }
    } catch (_) {
      // حالت آفلاین / تست
    }

    return Result.success(List.unmodifiable(_leads));
  }

  Future<Result<bool>> updateLeadStage({
    required String leadId,
    required String newStage,
    String? lostReason,
    String? lostNotes,
  }) async {
    final idx = _leads.indexWhere((l) => l.leadId == leadId);
    if (idx != -1) {
      _leads[idx] = _leads[idx].copyWith(stage: newStage, lostReason: lostReason);
    }

    try {
      // نگاشت مقادیر به اینام معتبر سرور جهت جلوگیری از خطای ۴۰۰ (Bad Request)
      const validEnums = {'price', 'schedule', 'nocapacity', 'competitor', 'noresponse', 'other'};
      String? mappedReason = lostReason;
      String? effectiveNotes = lostNotes;

      if (lostReason != null && lostReason.isNotEmpty) {
        if (!validEnums.contains(lostReason.toLowerCase())) {
          mappedReason = 'Other';
          effectiveNotes ??= lostReason;
        }
      }

      final res = await _apiClient.put<dynamic>(
        ApiEndpoints.crmLeadStage(leadId),
        data: {
          'stage': newStage,
          if (mappedReason != null) 'lostReason': mappedReason,
          if (effectiveNotes != null) 'lostNotes': effectiveNotes,
        },
        fromJson: (json) => json,
      );
      if (res.isSuccess) return Result.success(true);
    } catch (_) {
      // حالت آفلاین
    }
    return Result.success(true);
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
    final newLead = LeadModel(
      leadId: 'lead-${DateTime.now().millisecondsSinceEpoch}',
      fullName: fullName,
      phoneNumber: phoneNumber,
      source: source,
      interestedCourseTitle: interestedCourseTitle,
      assignedStaffName: assignedStaffName,
      stage: 'new',
      nextFollowupJalali: nextFollowupJalali,
      teacherName: teacherName,
      notes: notes,
    );

    try {
      final effectiveNotes = [
        if (teacherName != null && teacherName.isNotEmpty) '[مدرس مدنظر: $teacherName]',
        if (notes != null && notes.isNotEmpty) notes,
      ].join(' - ');

      final res = await _apiClient.post<dynamic>(
        ApiEndpoints.crmLeads,
        data: {
          'fullName': fullName,
          'mobile': phoneNumber,
          'source': source.index + 1,
          'notes': effectiveNotes.isNotEmpty ? effectiveNotes : null,
          if (teacherName != null && teacherName.isNotEmpty) 'teacherName': teacherName,
          'interestedCourseTitle': interestedCourseTitle,
          'assignedStaffName': assignedStaffName,
          'nextFollowupJalali': nextFollowupJalali,
        },
        fromJson: (json) => json,
      );
      if (res.isSuccess) {
        _leads.insert(0, newLead);
        return Result.success(newLead);
      }
    } catch (_) {
      // حالت آفلاین
    }

    _leads.insert(0, newLead);
    return Result.success(newLead);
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
    final idx = _leads.indexWhere((l) => l.leadId == leadId);
    final existingStage = idx != -1 ? _leads[idx].stage : 'new';
    final existingLostReason = idx != -1 ? _leads[idx].lostReason : null;

    final updatedLead = LeadModel(
      leadId: leadId,
      fullName: fullName,
      phoneNumber: phoneNumber,
      source: source,
      interestedCourseTitle: interestedCourseTitle,
      assignedStaffName: assignedStaffName,
      stage: existingStage,
      nextFollowupJalali: nextFollowupJalali,
      teacherName: teacherName,
      notes: notes,
      lostReason: existingLostReason,
    );

    if (idx != -1) {
      _leads[idx] = updatedLead;
    }

    try {
      final effectiveNotes = [
        if (teacherName != null && teacherName.isNotEmpty) '[مدرس مدنظر: $teacherName]',
        if (notes != null && notes.isNotEmpty) notes,
      ].join(' - ');

      await _apiClient.put<dynamic>(
        ApiEndpoints.crmLeadDetail(leadId),
        data: {
          'fullName': fullName,
          'mobile': phoneNumber,
          'source': source.index + 1,
          'notes': effectiveNotes.isNotEmpty ? effectiveNotes : null,
          if (teacherName != null && teacherName.isNotEmpty) 'teacherName': teacherName,
          'interestedCourseTitle': interestedCourseTitle,
          'assignedStaffName': assignedStaffName,
          'nextFollowupJalali': nextFollowupJalali,
        },
        fromJson: (json) => json,
      );
    } catch (_) {
      // حالت آفلاین
    }

    return Result.success(updatedLead);
  }

  Future<Result<bool>> deleteLead(String leadId) async {
    _leads.removeWhere((l) => l.leadId == leadId);

    try {
      final res = await _apiClient.delete<dynamic>(
        ApiEndpoints.crmLeadDetail(leadId),
        fromJson: (json) => json,
      );
      if (!res.isSuccess) {
        await updateLeadStage(
          leadId: leadId,
          newStage: 'lost',
          lostReason: 'Other',
          lostNotes: 'حذف توسط کاربر',
        );
      }
    } catch (_) {
      await updateLeadStage(
        leadId: leadId,
        newStage: 'lost',
        lostReason: 'Other',
        lostNotes: 'حذف توسط کاربر',
      );
    }

    return Result.success(true);
  }
}

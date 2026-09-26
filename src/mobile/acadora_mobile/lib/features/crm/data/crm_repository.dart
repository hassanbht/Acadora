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

  // Phase 6: نگاشت کلید مراحل کلاینت به enum سرور (LeadPipelineStage) و برعکس.
  // قبلاً 'placement' / 'offer' / 'registered' عیناً ارسال می‌شد و سرور با ۴۰۰ رد می‌کرد
  // ولی خطا بلعیده می‌شد.
  static const Map<String, String> _stageToServer = {
    'new': 'New',
    'contacted': 'Contacted',
    'interested': 'Interested',
    'placement': 'PlacementScheduled',
    'offer': 'OfferMade',
    'registered': 'Converted',
    'lost': 'Lost',
  };

  static String stageFromServer(String? raw) {
    switch ((raw ?? '').toLowerCase()) {
      case 'contacted':
        return 'contacted';
      case 'interested':
        return 'interested';
      case 'consultation':
      case 'placementscheduled':
      case 'placement':
        return 'placement';
      case 'offermade':
      case 'offer':
        return 'offer';
      case 'converted':
      case 'registered':
        return 'registered';
      case 'lost':
        return 'lost';
      default:
        return 'new';
    }
  }

  static LeadSource sourceFromServer(String? raw) {
    final v = (raw ?? '').toLowerCase();
    if (v == 'phone' || v == 'phonecall') return LeadSource.phoneCall;
    return LeadSource.values.firstWhere(
      (s) => s.name.toLowerCase() == v,
      orElse: () => LeadSource.instagram,
    );
  }

  static String _composeNotes(String? teacherName, String? notes) => [
        if (teacherName != null && teacherName.isNotEmpty) '[مدرس مدنظر: $teacherName]',
        if (notes != null && notes.isNotEmpty) notes,
      ].join(' - ');

  /// Phase 6: در صورت خطای سرور، Failure برمی‌گردد (نه لیست کش‌شده به‌عنوان موفقیت).
  Future<Result<List<LeadModel>>> getLeads() async {
    final res = await _apiClient.get<List<LeadModel>>(
      ApiEndpoints.crmLeads,
      fromJson: (json) {
        if (json is List) {
          return json.map((e) {
            final map = e as Map<String, dynamic>;
            return LeadModel(
              leadId: map['leadId']?.toString() ?? map['id']?.toString() ?? '',
              fullName: map['fullName'] as String? ?? '',
              phoneNumber: map['phoneNumber'] as String? ?? map['mobile'] as String? ?? '',
              source: sourceFromServer(map['source']?.toString()),
              interestedCourseTitle: map['interestedCourseTitle'] as String? ?? '',
              assignedStaffName: map['assignedStaffName'] as String? ?? '',
              stage: stageFromServer(map['stage']?.toString()),
              nextFollowupJalali: map['nextFollowupJalali'] as String? ?? '',
              notes: map['notes'] as String?,
              lostReason: map['lostReason'] as String?,
              teacherName: map['teacherName'] as String? ?? map['teacher'] as String?,
            );
          }).toList();
        }
        return <LeadModel>[];
      },
    );
    if (res.isFailure) return Result.failure(res.error);
    _leads
      ..clear()
      ..addAll(res.value);
    return Result.success(List.unmodifiable(_leads));
  }

  /// Phase 6: کش فقط پس از تأیید سرور تغییر می‌کند.
  Future<Result<bool>> updateLeadStage({
    required String leadId,
    required String newStage,
    String? lostReason,
    String? lostNotes,
  }) async {
    final serverStage = _stageToServer[newStage];
    if (serverStage == null) {
      return Result.failure(AppError(code: 'validation.error', message: 'invalid stage: $newStage'));
    }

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
        'stage': serverStage,
        if (mappedReason != null) 'lostReason': mappedReason,
        if (effectiveNotes != null) 'lostNotes': effectiveNotes,
      },
      fromJson: (json) => json,
    );
    if (res.isFailure) return Result.failure(res.error);

    final idx = _leads.indexWhere((l) => l.leadId == leadId);
    if (idx != -1) {
      _leads[idx] = _leads[idx].copyWith(stage: newStage, lostReason: lostReason);
    }
    return Result.success(true);
  }

  /// Phase 6: شناسه سرنخ از پاسخ سرور گرفته می‌شود (نه `lead-ms` سمت کلاینت).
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
    final effectiveNotes = _composeNotes(teacherName, notes);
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
    if (res.isFailure) return Result.failure(res.error);

    final body = res.value;
    final map = body is Map ? Map<String, dynamic>.from(body) : const <String, dynamic>{};
    final serverId = (map['id'] ?? map['leadId'])?.toString() ?? '';
    if (serverId.isEmpty) {
      return Result.failure(
          const AppError(code: 'server_error', message: 'lead id missing in server response'));
    }

    final newLead = LeadModel(
      leadId: serverId,
      fullName: map['fullName'] as String? ?? fullName,
      phoneNumber: map['mobile'] as String? ?? map['phoneNumber'] as String? ?? phoneNumber,
      source: map['source'] != null ? sourceFromServer(map['source'].toString()) : source,
      interestedCourseTitle: interestedCourseTitle,
      assignedStaffName: assignedStaffName,
      stage: stageFromServer(map['stage']?.toString()),
      nextFollowupJalali: nextFollowupJalali,
      teacherName: teacherName,
      notes: notes,
    );
    _leads.insert(0, newLead);
    return Result.success(newLead);
  }

  /// Phase 6: فقط پس از تأیید سرور کش به‌روز می‌شود.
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
    final effectiveNotes = _composeNotes(teacherName, notes);
    final res = await _apiClient.put<dynamic>(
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
    if (res.isFailure) return Result.failure(res.error);

    final body = res.value;
    final map = body is Map ? Map<String, dynamic>.from(body) : const <String, dynamic>{};
    final idx = _leads.indexWhere((l) => l.leadId == leadId);
    final existing = idx != -1 ? _leads[idx] : null;

    final updatedLead = LeadModel(
      leadId: leadId,
      fullName: map['fullName'] as String? ?? fullName,
      phoneNumber: map['phoneNumber'] as String? ?? map['mobile'] as String? ?? phoneNumber,
      source: map['source'] != null ? sourceFromServer(map['source'].toString()) : source,
      interestedCourseTitle: interestedCourseTitle,
      assignedStaffName: assignedStaffName,
      stage: map['stage'] != null
          ? stageFromServer(map['stage'].toString())
          : (existing?.stage ?? 'new'),
      nextFollowupJalali: nextFollowupJalali,
      teacherName: teacherName,
      notes: notes,
      lostReason: existing?.lostReason,
    );
    if (idx != -1) {
      _leads[idx] = updatedLead;
    }
    return Result.success(updatedLead);
  }

  /// Phase 6: حذف نرم فقط روی سرور؛ در صورت شکست، سرنخ در کش باقی می‌ماند و Failure برمی‌گردد.
  /// (قبلاً در صورت شکست، سرنخ از کش حذف و بی‌صدا به 'lost' منتقل می‌شد.)
  Future<Result<bool>> deleteLead(String leadId) async {
    final res = await _apiClient.delete<dynamic>(
      ApiEndpoints.crmLeadDetail(leadId),
      fromJson: (json) => json,
    );
    if (res.isFailure) return Result.failure(res.error);
    _leads.removeWhere((l) => l.leadId == leadId);
    return Result.success(true);
  }
}

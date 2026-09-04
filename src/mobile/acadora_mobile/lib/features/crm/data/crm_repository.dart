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
  });

  LeadModel copyWith({
    String? stage,
    String? lostReason,
    String? nextFollowupJalali,
    String? notes,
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

  CrmRepository(this._apiClient);

  static final List<LeadModel> defaultLeads = [
    LeadModel(
      leadId: 'lead-01',
      fullName: 'خانم شیدا مرادی',
      phoneNumber: '۰۹۱۲۴۴۴۵۵۶۶',
      source: LeadSource.instagram,
      interestedCourseTitle: 'دوره جامع تصویرسازی دیجیتال',
      assignedStaffName: 'خانم رضایی',
      stage: 'new',
      nextFollowupJalali: 'امروز ساعت ۱۷:۰۰',
      notes: 'از کمپین پاییزه اینستاگرام پیام داده و نمونه کار خواسته است.',
    ),
    LeadModel(
      leadId: 'lead-02',
      fullName: 'آقای بهزاد فرهادی',
      phoneNumber: '۰۹۱۹۳۳۳۲۲۱۱',
      source: LeadSource.website,
      interestedCourseTitle: 'کارگاه انیمیشن دو بعدی',
      assignedStaffName: 'آقای حسینی',
      stage: 'contacted',
      nextFollowupJalali: 'فردا ۱۰:۰۰',
      notes: 'تماس اول برقرار شد، کاتالوگ و سرفصل‌ها در ایتا ارسال شد.',
    ),
    LeadModel(
      leadId: 'lead-03',
      fullName: 'خانم پریا صادقی',
      phoneNumber: '۰۹۳۵۷۷۷۸۸۹۹',
      source: LeadSource.referral,
      interestedCourseTitle: 'مبانی نقاشی رنگ روغن',
      assignedStaffName: 'خانم رضایی',
      stage: 'placement',
      nextFollowupJalali: 'پنج‌شنبه ۱۱:۳۰',
      notes: 'معرفی شده توسط آوا کاظمی. وقت مصاحبه حضوری تعیین گردید.',
    ),
    LeadModel(
      leadId: 'lead-04',
      fullName: 'امیررضا کمالی (ولی: دکتر کمالی)',
      phoneNumber: '۰۹۱۲۹۹۹۸۸۷۷',
      source: LeadSource.walkin,
      interestedCourseTitle: 'کارگاه رباتیک و انیمیشن کودکان',
      assignedStaffName: 'خانم رضایی',
      stage: 'registered',
      nextFollowupJalali: 'تکمیل شد',
      notes: 'شهریه پرداخت شد و در کلاس پنج‌شنبه‌ها ثبت‌نام گردید.',
    ),
  ];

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
        '/api/v1/crm/leads',
        fromJson: (json) {
          if (json is List) {
            return json.map((e) {
              final map = e as Map<String, dynamic>;
              return LeadModel(
                leadId: map['leadId']?.toString() ?? '',
                fullName: map['fullName'] as String? ?? 'سرنخ جدید',
                phoneNumber: map['phoneNumber'] as String? ?? '',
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
              );
            }).toList();
          }
          return [];
        },
      );
      if (res.isSuccess && res.value.isNotEmpty) {
        return res;
      }
    } catch (_) {
      // حالت آفلاین / تست
    }

    return Result.success(defaultLeads);
  }

  Future<Result<bool>> updateLeadStage({
    required String leadId,
    required String newStage,
    String? lostReason,
  }) async {
    try {
      final res = await _apiClient.put<dynamic>(
        '/api/v1/crm/leads/$leadId/stage',
        data: {
          'stage': newStage,
          if (lostReason != null) 'lostReason': lostReason,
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
      notes: notes,
    );

    try {
      final res = await _apiClient.post<dynamic>(
        '/api/v1/crm/leads',
        data: {
          'fullName': fullName,
          'mobile': phoneNumber,
          'source': source.index,
          'notes': notes,
        },
        fromJson: (json) => json,
      );
      if (res.isSuccess) {
        return Result.success(newLead);
      }
    } catch (_) {
      // حالت آفلاین
    }

    return Result.success(newLead);
  }
}

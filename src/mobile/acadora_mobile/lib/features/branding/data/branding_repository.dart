import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/flavor_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final brandingRepositoryProvider = Provider<BrandingRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return BrandingRepository(apiClient);
});

class ColorPreset {
  final String name;
  final String primaryHex;
  final String secondaryHex;
  final Color color;

  const ColorPreset({
    required this.name,
    required this.primaryHex,
    required this.secondaryHex,
    required this.color,
  });
}

class AcademyBrandingModel {
  final String tenantId;
  final String academyNamePersian;
  final String academyNameEnglish;
  final String logoUrlOrPlaceholder;
  final String primaryColorHex;
  final String secondaryColorHex;
  final String customSubdomain;
  final String customDomain;
  final bool sslActive;
  final String smsSenderPatternName;
  final String receiptWatermarkText;
  final bool isDarkModeAllowed;
  final String
      studentLabel; // e.g. 'هنرجو', 'زبان‌آموز', 'دانش‌آموز', 'کارآموز'

  AcademyBrandingModel({
    required this.tenantId,
    required this.academyNamePersian,
    required this.academyNameEnglish,
    required this.logoUrlOrPlaceholder,
    required this.primaryColorHex,
    required this.secondaryColorHex,
    required this.customSubdomain,
    required this.customDomain,
    required this.sslActive,
    required this.smsSenderPatternName,
    required this.receiptWatermarkText,
    required this.isDarkModeAllowed,
    this.studentLabel = 'هنرجو',
  });

  AcademyBrandingModel copyWith({
    String? academyNamePersian,
    String? academyNameEnglish,
    String? logoUrlOrPlaceholder,
    String? primaryColorHex,
    String? secondaryColorHex,
    String? customSubdomain,
    String? customDomain,
    bool? sslActive,
    String? smsSenderPatternName,
    String? receiptWatermarkText,
    bool? isDarkModeAllowed,
    String? studentLabel,
  }) {
    return AcademyBrandingModel(
      tenantId: tenantId,
      academyNamePersian: academyNamePersian ?? this.academyNamePersian,
      academyNameEnglish: academyNameEnglish ?? this.academyNameEnglish,
      logoUrlOrPlaceholder: logoUrlOrPlaceholder ?? this.logoUrlOrPlaceholder,
      primaryColorHex: primaryColorHex ?? this.primaryColorHex,
      secondaryColorHex: secondaryColorHex ?? this.secondaryColorHex,
      customSubdomain: customSubdomain ?? this.customSubdomain,
      customDomain: customDomain ?? this.customDomain,
      sslActive: sslActive ?? this.sslActive,
      smsSenderPatternName: smsSenderPatternName ?? this.smsSenderPatternName,
      receiptWatermarkText: receiptWatermarkText ?? this.receiptWatermarkText,
      isDarkModeAllowed: isDarkModeAllowed ?? this.isDarkModeAllowed,
      studentLabel: studentLabel ?? this.studentLabel,
    );
  }
}

class BrandingRepository {
  final ApiClient _apiClient;

  BrandingRepository(this._apiClient);

  static const List<ColorPreset> presets = [
    ColorPreset(
        name: 'قرمز یاقوتی سیب',
        primaryHex: '#E11D48',
        secondaryHex: '#BE123C',
        color: Color(0xFFE11D48)),
    ColorPreset(
        name: 'فیروزه‌ای',
        primaryHex: '#0D9488',
        secondaryHex: '#0F766E',
        color: Color(0xFF0D9488)),
    ColorPreset(
        name: 'لاجوردی سلطنتی',
        primaryHex: '#1E40AF',
        secondaryHex: '#1E3A8A',
        color: Color(0xFF1E40AF)),
    ColorPreset(
        name: 'سبز زمردی',
        primaryHex: '#059669',
        secondaryHex: '#047857',
        color: Color(0xFF059669)),
    ColorPreset(
        name: 'کهربایی طلایی',
        primaryHex: '#D97706',
        secondaryHex: '#B45309',
        color: Color(0xFFD97706)),
    ColorPreset(
        name: 'بنفش خلاقیت',
        primaryHex: '#7C3AED',
        secondaryHex: '#6D28D9',
        color: Color(0xFF7C3AED)),
  ];

  Future<Result<AcademyBrandingModel>> getTenantBranding() async {
    final flavor = FlavorConfig.current;
    return Result.success(
      AcademyBrandingModel(
        tenantId: flavor.defaultTenantId,
        academyNamePersian: flavor.appName,
        academyNameEnglish: flavor.appNameEn,
        logoUrlOrPlaceholder: flavor.logoAssetPath,
        primaryColorHex: flavor.primaryColorHex,
        secondaryColorHex: flavor.secondaryColorHex,
        customSubdomain: flavor.flavor.name,
        customDomain: flavor.defaultDomain,
        sslActive: true,
        smsSenderPatternName: flavor.flavor.name.toUpperCase(),
        receiptWatermarkText: flavor.watermarkText,
        isDarkModeAllowed: true,
      ),
    );
  }

  Future<Result<AcademyBrandingModel>> updateBranding(
      AcademyBrandingModel updated) async {
    return Result.success(updated);
  }

  Future<Result<bool>> verifyCustomDomain(String domain) async {
    return Result.success(true);
  }
}

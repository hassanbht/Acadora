import 'package:flutter/services.dart';

enum AppFlavor {
  acadora,
  seeb,
}

class FlavorConfig {
  final AppFlavor flavor;
  final String appName;
  final String appNameEn;
  final String applicationId;
  final String primaryColorHex;
  final String secondaryColorHex;
  final String defaultTenantId;

  /// Server-side slug of this academy (Tenant.Slug). Sent at login so the account is looked up in this academy only.
  final String tenantSlug;
  final String defaultDomain;
  final String watermarkText;
  final String logoAssetPath;
  final String baseUrl; // Added flavor‑specific API base URL

  const FlavorConfig({
    required this.flavor,
    required this.appName,
    required this.appNameEn,
    required this.applicationId,
    required this.primaryColorHex,
    required this.secondaryColorHex,
    required this.defaultTenantId,
    required this.tenantSlug,
    required this.defaultDomain,
    required this.watermarkText,
    required this.logoAssetPath,
    required this.baseUrl,
  });

  /// طعم مشتری اول: آموزشگاه هنرهای تجسمی سیب
  static const FlavorConfig seeb = FlavorConfig(
    flavor: AppFlavor.seeb,
    appName: 'آموزشگاه هنرهای تجسمی سیب',
    appNameEn: 'Seeb Visual Arts Academy',
    applicationId: 'ir.seebacademy.app',
    primaryColorHex: '#E11D48', // قرمز یاقوتی سیب (Rose Crimson)
    secondaryColorHex: '#BE123C',
    defaultTenantId: 'tenant-seeb-art',
    tenantSlug: 'seeb',
    defaultDomain: 'portal.seebacademy.ir',
    watermarkText:
        'آموزشگاه هنرهای تجسمی سیب — دارای مجوز رسمی از اداره کل فرهنگ و ارشاد اسلامی',
    logoAssetPath: 'assets/flavors/seeb_logo.png',
    baseUrl: 'http://192.168.110.194:8512', // flavor‑specific API endpoint
  );

  /// طعم پایه و مستر:
  // static const FlavorConfig acadora = FlavorConfig(
  //   flavor: AppFlavor.acadora,
  //   appName: '',
  //   appNameEn: 'Acadora Academy',
  //   applicationId: 'com.acadora.app',
  //   primaryColorHex: '#0D9488', // فیروزه‌ای / سبز زمردی
  //   secondaryColorHex: '#0F766E',
  //   defaultTenantId: 'tenant-acadora-main',
  //   defaultDomain: 'portal.acadora.ir',
  //   watermarkText: 'سامانه ابری مدیریت آموزشگاه ',
  //   logoAssetPath: 'assets/logo.png',
  //   baseUrl: 'https://10.217.129.76:8512', // flavor‑specific API endpoint
  // );

  static FlavorConfig _instance = seeb;

  static FlavorConfig get current => _instance;

  static bool get isSeeb => _instance.flavor == AppFlavor.seeb;
  // static bool get isAcadora => _instance.flavor == AppFlavor.acadora;

  static void initialize(FlavorConfig config) {
    _instance = config;
  }

  /// مقداردهی هوشمند از طریق پارامتر --flavor فلاتر در زمان اجرا
  static void initializeFromEnvironment() {
    final flavorName =
        const String.fromEnvironment('FLAVOR', defaultValue: 'seeb')
            .toLowerCase();

    if (flavorName.contains('acadora')) {
      // _instance = acadora;
    } else {
      _instance = seeb;
    }
  }
}

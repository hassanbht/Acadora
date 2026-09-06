import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

/// مدل اطلاعات کارت بانکی و حساب آموزشگاه جهت واریز شهریه
class AcademyBankCardConfig {
  final String institutionTitle;
  final String bankName;
  final String cardNumber;
  final String accountHolderName;
  final String shabaNumber;
  final String accountNumber;
  final String academicYear;
  final String depositNote;
  final bool isEnabled;

  const AcademyBankCardConfig({
    this.institutionTitle = 'آموزشگاه هنرهای تجسمی سیب',
    this.bankName = 'بانک ملت',
    this.cardNumber = '۶۳۹۶۰۷۱۲۳۳۴۳۰۰۰۸',
    this.accountHolderName = 'ژیلا محمدی',
    this.shabaNumber = 'IR880120000000019284729101',
    this.accountNumber = '۱۹۲۸۴۷۲۹۱۰۱',
    this.academicYear = 'سال تحصیلی ۱۴۰۴ - ۱۴۰۵',
    this.depositNote = 'لطفاً پس از واریز کارت به کارت یا ساتنا/پایا، شماره پیگیری یا عکس فیش را ثبت فرمایید.',
    this.isEnabled = true,
  });

  factory AcademyBankCardConfig.fromJson(Map<String, dynamic> json) {
    return AcademyBankCardConfig(
      institutionTitle: json['institutionTitle']?.toString() ?? 'آموزشگاه هنر',
      bankName: json['bankName']?.toString() ?? 'بانک ملت',
      cardNumber: json['cardNumber']?.toString() ?? '',
      accountHolderName: json['accountHolderName']?.toString() ?? '',
      shabaNumber: json['shabaNumber']?.toString() ?? '',
      accountNumber: json['accountNumber']?.toString() ?? '',
      academicYear: json['academicYear']?.toString() ?? 'سال تحصیلی ۱۴۰۴ - ۱۴۰۵',
      depositNote: json['depositNote']?.toString() ?? '',
      isEnabled: json['isEnabled'] == null ? true : json['isEnabled'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'institutionTitle': institutionTitle,
        'bankName': bankName,
        'cardNumber': cardNumber,
        'accountHolderName': accountHolderName,
        'shabaNumber': shabaNumber,
        'accountNumber': accountNumber,
        'academicYear': academicYear,
        'depositNote': depositNote,
        'isEnabled': isEnabled,
      };

  /// شماره کارت فرمت‌بندی شده ۴ رقمی
  String get formattedCardNumber {
    final clean = cardNumber.replaceAll(RegExp(r'[^0-9۰-۹]'), '');
    if (clean.length != 16) return cardNumber;
    return '${clean.substring(0, 4)} - ${clean.substring(4, 8)} - ${clean.substring(8, 12)} - ${clean.substring(12, 16)}';
  }

  /// شماره کارت ماسک‌شده برای حریم خصوصی در صورت نیاز
  String get maskedCardNumber {
    final clean = cardNumber.replaceAll(RegExp(r'[^0-9۰-۹]'), '');
    if (clean.length != 16) return cardNumber;
    return '${clean.substring(0, 4)} - **** - **** - ${clean.substring(12, 16)}';
  }

  AcademyBankCardConfig copyWith({
    String? institutionTitle,
    String? bankName,
    String? cardNumber,
    String? accountHolderName,
    String? shabaNumber,
    String? accountNumber,
    String? academicYear,
    String? depositNote,
    bool? isEnabled,
  }) {
    return AcademyBankCardConfig(
      institutionTitle: institutionTitle ?? this.institutionTitle,
      bankName: bankName ?? this.bankName,
      cardNumber: cardNumber ?? this.cardNumber,
      accountHolderName: accountHolderName ?? this.accountHolderName,
      shabaNumber: shabaNumber ?? this.shabaNumber,
      accountNumber: accountNumber ?? this.accountNumber,
      academicYear: academicYear ?? this.academicYear,
      depositNote: depositNote ?? this.depositNote,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }
}

/// مدیریت وضعیت تنظیمات حساب و کارت آموزشگاه
class AcademyPaymentSettingsNotifier extends StateNotifier<AcademyBankCardConfig> {
  final ApiClient? _apiClient;

  AcademyPaymentSettingsNotifier([this._apiClient]) : super(const AcademyBankCardConfig()) {
    loadFromApi();
  }

  Future<void> loadFromApi() async {
    if (_apiClient == null) return;
    try {
      final res = await _apiClient.get<AcademyBankCardConfig>(
        ApiEndpoints.bankCardSettings,
        fromJson: (json) => AcademyBankCardConfig.fromJson(json as Map<String, dynamic>),
      );
      if (res.isSuccess && res.value.cardNumber.isNotEmpty) {
        state = res.value;
      }
    } catch (_) {}
  }

  Future<void> updateSettings({
    required String institutionTitle,
    required String bankName,
    required String cardNumber,
    required String accountHolderName,
    required String shabaNumber,
    String accountNumber = '',
    String academicYear = 'سال تحصیلی ۱۴۰۴ - ۱۴۰۵',
    String depositNote = '',
    bool isEnabled = true,
  }) async {
    final updated = AcademyBankCardConfig(
      institutionTitle: institutionTitle.trim(),
      bankName: bankName.trim(),
      cardNumber: cardNumber.trim(),
      accountHolderName: accountHolderName.trim(),
      shabaNumber: shabaNumber.trim(),
      accountNumber: accountNumber.trim(),
      academicYear: academicYear.trim(),
      depositNote: depositNote.trim(),
      isEnabled: isEnabled,
    );

    state = updated;

    if (_apiClient != null) {
      try {
        await _apiClient.put<Map<String, dynamic>>(
          ApiEndpoints.bankCardSettings,
          data: updated.toJson(),
          fromJson: (json) => json is Map<String, dynamic> ? json : {},
        );
      } catch (_) {}
    }
  }

  void resetToDefaults() {
    state = const AcademyBankCardConfig();
  }
}

final academyPaymentSettingsProvider =
    StateNotifierProvider<AcademyPaymentSettingsNotifier, AcademyBankCardConfig>(
  (ref) {
    final apiClient = ref.watch(apiClientProvider);
    return AcademyPaymentSettingsNotifier(apiClient);
  },
);

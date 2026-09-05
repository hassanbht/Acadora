import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  AcademyPaymentSettingsNotifier() : super(const AcademyBankCardConfig());

  void updateSettings({
    required String institutionTitle,
    required String bankName,
    required String cardNumber,
    required String accountHolderName,
    required String shabaNumber,
    String accountNumber = '',
    String academicYear = 'سال تحصیلی ۱۴۰۴ - ۱۴۰۵',
    String depositNote = '',
    bool isEnabled = true,
  }) {
    state = AcademyBankCardConfig(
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
  }

  void resetToDefaults() {
    state = const AcademyBankCardConfig();
  }
}

final academyPaymentSettingsProvider =
    StateNotifierProvider<AcademyPaymentSettingsNotifier, AcademyBankCardConfig>(
  (ref) => AcademyPaymentSettingsNotifier(),
);

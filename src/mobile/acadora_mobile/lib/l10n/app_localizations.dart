import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fa.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fa')
  ];

  /// نام اپلیکیشن
  ///
  /// In fa, this message translates to:
  /// **''**
  String get appName;

  /// وضعیت loading
  ///
  /// In fa, this message translates to:
  /// **'در حال بارگذاری...'**
  String get loading;

  /// خطای timeout شبکه
  ///
  /// In fa, this message translates to:
  /// **'اتصال به سرور قطع شد. لطفاً اینترنت خود را بررسی کنید.'**
  String get error_network_timeout;

  /// خطای سرور
  ///
  /// In fa, this message translates to:
  /// **'خطا در ارتباط با سرور'**
  String get error_server;

  /// خطای عمومی
  ///
  /// In fa, this message translates to:
  /// **'خطای ناشناخته رخ داد'**
  String get error_unknown;

  /// Phase 1 — HTTP 403: مجوز یا دامنه دسترسی کافی نیست
  ///
  /// In fa, this message translates to:
  /// **'شما اجازه دسترسی به این اطلاعات را ندارید.'**
  String get error_forbidden;

  /// Phase 1 — HTTP 404: رکورد وجود ندارد یا خارج از دامنه کاربر است
  ///
  /// In fa, this message translates to:
  /// **'اطلاعات مورد نظر یافت نشد یا به آن دسترسی ندارید.'**
  String get error_not_found;

  /// Phase 1 — HTTP 401: توکن نامعتبر یا حساب غیرفعال
  ///
  /// In fa, this message translates to:
  /// **'نشست کاربری شما منقضی شده است. لطفاً دوباره وارد شوید.'**
  String get error_session_expired;

  /// دکمه تلاش مجدد
  ///
  /// In fa, this message translates to:
  /// **'تلاش مجدد'**
  String get retry;

  /// دکمه لغو
  ///
  /// In fa, this message translates to:
  /// **'لغو'**
  String get cancel;

  /// دکمه تأیید
  ///
  /// In fa, this message translates to:
  /// **'تأیید'**
  String get confirm;

  /// دکمه ذخیره
  ///
  /// In fa, this message translates to:
  /// **'ذخیره'**
  String get save;

  /// دکمه خروج
  ///
  /// In fa, this message translates to:
  /// **'خروج از حساب'**
  String get logout;

  /// عنوان صفحه حضور و غیاب
  ///
  /// In fa, this message translates to:
  /// **'حضور و غیاب'**
  String get attendance_title;

  /// وقتی جلسه‌ای وجود ندارد
  ///
  /// In fa, this message translates to:
  /// **'جلسه‌ای برای امروز ثبت نشده است'**
  String get attendance_no_session;

  /// وضعیت حضور
  ///
  /// In fa, this message translates to:
  /// **'حاضر'**
  String get attendance_mark_present;

  /// وضعیت غیاب
  ///
  /// In fa, this message translates to:
  /// **'غایب'**
  String get attendance_mark_absent;

  /// وضعیت تأخیر
  ///
  /// In fa, this message translates to:
  /// **'تأخیر'**
  String get attendance_mark_late;

  /// دکمه حضور همه
  ///
  /// In fa, this message translates to:
  /// **'همه حاضر'**
  String get attendance_mark_all_present;

  /// دکمه ارسال حضور و غیاب
  ///
  /// In fa, this message translates to:
  /// **'ثبت و تأیید جلسه'**
  String get attendance_submit;

  /// پیام موفقیت ارسال
  ///
  /// In fa, this message translates to:
  /// **'جلسه با موفقیت ثبت و تأیید شد'**
  String get attendance_submit_success;

  /// پیام خطای ارسال
  ///
  /// In fa, this message translates to:
  /// **'خطا در ثبت حضور و غیاب'**
  String get attendance_error_submit;

  /// عنوان پوسته استاد
  ///
  /// In fa, this message translates to:
  /// **'پوسته استاد'**
  String get teacher_shell_title;

  /// عنوان پوسته والد
  ///
  /// In fa, this message translates to:
  /// **'پوسته والد'**
  String get parent_shell_title;

  /// عنوان پوسته هنرجو
  ///
  /// In fa, this message translates to:
  /// **'پوسته هنرجو'**
  String get student_shell_title;

  /// عنوان پوسته کیوسک
  ///
  /// In fa, this message translates to:
  /// **'کیوسک حضور'**
  String get kiosk_shell_title;

  /// عنوان منوی تغییر نقش
  ///
  /// In fa, this message translates to:
  /// **'تغییر نقش'**
  String get switch_experience;

  /// عنوان صفحه ورود
  ///
  /// In fa, this message translates to:
  /// **'ورود به '**
  String get login_title;

  /// راهنمای فیلد شماره موبایل
  ///
  /// In fa, this message translates to:
  /// **'شماره موبایل خود را وارد کنید'**
  String get login_phone_hint;

  /// راهنمای فیلد OTP
  ///
  /// In fa, this message translates to:
  /// **'کد ۶ رقمی ارسال‌شده را وارد کنید'**
  String get login_otp_hint;

  /// دکمه ارسال کد OTP
  ///
  /// In fa, this message translates to:
  /// **'ارسال کد'**
  String get login_send_otp;

  /// دکمه تأیید OTP
  ///
  /// In fa, this message translates to:
  /// **'ورود'**
  String get login_verify;

  /// برچسب موجودی
  ///
  /// In fa, this message translates to:
  /// **'موجودی حساب'**
  String get finance_balance;

  /// برچسب بدهی
  ///
  /// In fa, this message translates to:
  /// **'بدهی'**
  String get finance_debt;

  /// دکمه پرداخت
  ///
  /// In fa, this message translates to:
  /// **'پرداخت'**
  String get finance_pay;

  /// شماره جلسه
  ///
  /// In fa, this message translates to:
  /// **'جلسه {number} از {total}'**
  String session_number(int number, int total);

  /// راهنمای فیلد مباحث
  ///
  /// In fa, this message translates to:
  /// **'مباحث تدریس‌شده در این جلسه را وارد کنید'**
  String get topics_covered_hint;

  /// راهنمای فیلد تکلیف
  ///
  /// In fa, this message translates to:
  /// **'تکلیف این جلسه را وارد کنید (اختیاری)'**
  String get homework_hint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fa'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fa':
      return AppLocalizationsFa();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}

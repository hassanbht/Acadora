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

  /// No description provided for @reg_title.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نام در کلاس'**
  String get reg_title;

  /// No description provided for @reg_step_student.
  ///
  /// In fa, this message translates to:
  /// **'هنرجو'**
  String get reg_step_student;

  /// No description provided for @reg_step_course.
  ///
  /// In fa, this message translates to:
  /// **'دوره و ارائه'**
  String get reg_step_course;

  /// No description provided for @reg_step_class.
  ///
  /// In fa, this message translates to:
  /// **'کلاس'**
  String get reg_step_class;

  /// No description provided for @reg_step_details.
  ///
  /// In fa, this message translates to:
  /// **'جزئیات ثبت‌نام'**
  String get reg_step_details;

  /// No description provided for @reg_step_pricing.
  ///
  /// In fa, this message translates to:
  /// **'قیمت و تخفیف'**
  String get reg_step_pricing;

  /// No description provided for @reg_step_plan.
  ///
  /// In fa, this message translates to:
  /// **'روش پرداخت'**
  String get reg_step_plan;

  /// No description provided for @reg_step_review.
  ///
  /// In fa, this message translates to:
  /// **'بازبینی و تأیید'**
  String get reg_step_review;

  /// No description provided for @reg_next.
  ///
  /// In fa, this message translates to:
  /// **'ادامه'**
  String get reg_next;

  /// No description provided for @reg_back.
  ///
  /// In fa, this message translates to:
  /// **'قبلی'**
  String get reg_back;

  /// No description provided for @reg_submit.
  ///
  /// In fa, this message translates to:
  /// **'ثبت نهایی'**
  String get reg_submit;

  /// No description provided for @reg_search_student_hint.
  ///
  /// In fa, this message translates to:
  /// **'جست‌وجو با نام، کد ملی یا موبایل'**
  String get reg_search_student_hint;

  /// No description provided for @reg_existing_student.
  ///
  /// In fa, this message translates to:
  /// **'هنرجوی موجود'**
  String get reg_existing_student;

  /// No description provided for @reg_new_student.
  ///
  /// In fa, this message translates to:
  /// **'هنرجوی جدید'**
  String get reg_new_student;

  /// No description provided for @reg_select_child.
  ///
  /// In fa, this message translates to:
  /// **'فرزند خود را انتخاب کنید'**
  String get reg_select_child;

  /// No description provided for @reg_self_student.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نام برای خودم'**
  String get reg_self_student;

  /// No description provided for @reg_first_name.
  ///
  /// In fa, this message translates to:
  /// **'نام *'**
  String get reg_first_name;

  /// No description provided for @reg_last_name.
  ///
  /// In fa, this message translates to:
  /// **'نام خانوادگی *'**
  String get reg_last_name;

  /// No description provided for @reg_mobile_optional.
  ///
  /// In fa, this message translates to:
  /// **'موبایل (اختیاری)'**
  String get reg_mobile_optional;

  /// No description provided for @reg_birth_date_optional.
  ///
  /// In fa, this message translates to:
  /// **'تاریخ تولد (برای دوره‌های دارای محدودیت سنی لازم است)'**
  String get reg_birth_date_optional;

  /// No description provided for @reg_national_code_optional.
  ///
  /// In fa, this message translates to:
  /// **'کد ملی (اختیاری)'**
  String get reg_national_code_optional;

  /// No description provided for @reg_guardian_section.
  ///
  /// In fa, this message translates to:
  /// **'ولی / سرپرست'**
  String get reg_guardian_section;

  /// No description provided for @reg_guardian_hint.
  ///
  /// In fa, this message translates to:
  /// **'برای هنرجوی زیر ۱۸ سال الزامی است'**
  String get reg_guardian_hint;

  /// No description provided for @reg_guardian_mobile.
  ///
  /// In fa, this message translates to:
  /// **'موبایل ولی *'**
  String get reg_guardian_mobile;

  /// No description provided for @reg_relationship.
  ///
  /// In fa, this message translates to:
  /// **'نسبت'**
  String get reg_relationship;

  /// No description provided for @reg_branch.
  ///
  /// In fa, this message translates to:
  /// **'شعبه'**
  String get reg_branch;

  /// No description provided for @reg_all_branches.
  ///
  /// In fa, this message translates to:
  /// **'همه شعبه‌های مجاز'**
  String get reg_all_branches;

  /// No description provided for @reg_course.
  ///
  /// In fa, this message translates to:
  /// **'دوره'**
  String get reg_course;

  /// No description provided for @reg_level.
  ///
  /// In fa, this message translates to:
  /// **'سطح'**
  String get reg_level;

  /// No description provided for @reg_offering.
  ///
  /// In fa, this message translates to:
  /// **'ارائه (ترم / قیمت)'**
  String get reg_offering;

  /// No description provided for @reg_any.
  ///
  /// In fa, this message translates to:
  /// **'همه'**
  String get reg_any;

  /// No description provided for @reg_empty.
  ///
  /// In fa, this message translates to:
  /// **'موردی یافت نشد'**
  String get reg_empty;

  /// No description provided for @reg_loading.
  ///
  /// In fa, this message translates to:
  /// **'در حال بارگذاری…'**
  String get reg_loading;

  /// No description provided for @reg_teacher.
  ///
  /// In fa, this message translates to:
  /// **'مدرس: {name}'**
  String reg_teacher(String name);

  /// No description provided for @reg_room.
  ///
  /// In fa, this message translates to:
  /// **'کلاس/اتاق: {name}'**
  String reg_room(String name);

  /// No description provided for @reg_seats.
  ///
  /// In fa, this message translates to:
  /// **'ظرفیت {capacity} — خالی {available}'**
  String reg_seats(int capacity, int available);

  /// No description provided for @reg_class_full.
  ///
  /// In fa, this message translates to:
  /// **'ظرفیت تکمیل'**
  String get reg_class_full;

  /// No description provided for @reg_join_waitlist.
  ///
  /// In fa, this message translates to:
  /// **'در صورت تکمیل ظرفیت، به لیست انتظار اضافه شود'**
  String get reg_join_waitlist;

  /// No description provided for @reg_notes.
  ///
  /// In fa, this message translates to:
  /// **'توضیحات (اختیاری)'**
  String get reg_notes;

  /// No description provided for @reg_coupon_code.
  ///
  /// In fa, this message translates to:
  /// **'کد تخفیف'**
  String get reg_coupon_code;

  /// No description provided for @reg_manual_discount.
  ///
  /// In fa, this message translates to:
  /// **'تخفیف دستی (ریال)'**
  String get reg_manual_discount;

  /// No description provided for @reg_manual_discount_reason.
  ///
  /// In fa, this message translates to:
  /// **'دلیل تخفیف دستی *'**
  String get reg_manual_discount_reason;

  /// No description provided for @reg_plan_full.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت کامل'**
  String get reg_plan_full;

  /// No description provided for @reg_plan_installments.
  ///
  /// In fa, this message translates to:
  /// **'اقساطی'**
  String get reg_plan_installments;

  /// No description provided for @reg_plan_pay_later.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت بعدی (مجوز مالی)'**
  String get reg_plan_pay_later;

  /// No description provided for @reg_installment_count.
  ///
  /// In fa, this message translates to:
  /// **'تعداد اقساط'**
  String get reg_installment_count;

  /// No description provided for @reg_get_quote.
  ///
  /// In fa, this message translates to:
  /// **'محاسبه قیمت توسط سرور'**
  String get reg_get_quote;

  /// No description provided for @reg_price_from_server.
  ///
  /// In fa, this message translates to:
  /// **'مبالغ توسط سرور محاسبه شده است'**
  String get reg_price_from_server;

  /// No description provided for @reg_base_price.
  ///
  /// In fa, this message translates to:
  /// **'شهریه پایه'**
  String get reg_base_price;

  /// No description provided for @reg_registration_fee.
  ///
  /// In fa, this message translates to:
  /// **'هزینه ثبت‌نام'**
  String get reg_registration_fee;

  /// No description provided for @reg_material_fee.
  ///
  /// In fa, this message translates to:
  /// **'هزینه مواد'**
  String get reg_material_fee;

  /// No description provided for @reg_discount.
  ///
  /// In fa, this message translates to:
  /// **'تخفیف'**
  String get reg_discount;

  /// No description provided for @reg_final_amount.
  ///
  /// In fa, this message translates to:
  /// **'مبلغ نهایی'**
  String get reg_final_amount;

  /// No description provided for @reg_due_now.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت اولیه'**
  String get reg_due_now;

  /// No description provided for @reg_remaining.
  ///
  /// In fa, this message translates to:
  /// **'باقی‌مانده'**
  String get reg_remaining;

  /// No description provided for @reg_installment_line.
  ///
  /// In fa, this message translates to:
  /// **'قسط {number}: {amount} — سررسید {date}'**
  String reg_installment_line(int number, String amount, String date);

  /// No description provided for @reg_amount_toman.
  ///
  /// In fa, this message translates to:
  /// **'{amount} تومان'**
  String reg_amount_toman(String amount);

  /// No description provided for @reg_summary_student.
  ///
  /// In fa, this message translates to:
  /// **'هنرجو'**
  String get reg_summary_student;

  /// No description provided for @reg_summary_schedule.
  ///
  /// In fa, this message translates to:
  /// **'برنامه'**
  String get reg_summary_schedule;

  /// No description provided for @reg_status_PendingPayment.
  ///
  /// In fa, this message translates to:
  /// **'در انتظار پرداخت'**
  String get reg_status_PendingPayment;

  /// No description provided for @reg_status_PendingApproval.
  ///
  /// In fa, this message translates to:
  /// **'در انتظار تأیید'**
  String get reg_status_PendingApproval;

  /// No description provided for @reg_status_Waitlisted.
  ///
  /// In fa, this message translates to:
  /// **'در لیست انتظار'**
  String get reg_status_Waitlisted;

  /// No description provided for @reg_status_Approved.
  ///
  /// In fa, this message translates to:
  /// **'تأیید شد — ثبت‌نام قطعی'**
  String get reg_status_Approved;

  /// No description provided for @reg_status_Cancelled.
  ///
  /// In fa, this message translates to:
  /// **'لغو شد'**
  String get reg_status_Cancelled;

  /// No description provided for @reg_status_Rejected.
  ///
  /// In fa, this message translates to:
  /// **'رد شد'**
  String get reg_status_Rejected;

  /// No description provided for @reg_status_Draft.
  ///
  /// In fa, this message translates to:
  /// **'پیش‌نویس'**
  String get reg_status_Draft;

  /// No description provided for @reg_success_title.
  ///
  /// In fa, this message translates to:
  /// **'درخواست ثبت‌نام ثبت شد'**
  String get reg_success_title;

  /// No description provided for @reg_number.
  ///
  /// In fa, this message translates to:
  /// **'شماره ثبت‌نام: {number}'**
  String reg_number(String number);

  /// No description provided for @reg_invoice_number.
  ///
  /// In fa, this message translates to:
  /// **'فاکتور: {number}'**
  String reg_invoice_number(String number);

  /// No description provided for @reg_payment_pending_hint.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نام پس از پرداخت (یا پرداخت قسط اول) قطعی می‌شود.'**
  String get reg_payment_pending_hint;

  /// No description provided for @reg_waitlist_hint.
  ///
  /// In fa, this message translates to:
  /// **'در صورت آزاد شدن صندلی به شما اطلاع داده می‌شود و تا مهلت تعیین‌شده فرصت پذیرش دارید.'**
  String get reg_waitlist_hint;

  /// No description provided for @reg_approval_hint.
  ///
  /// In fa, this message translates to:
  /// **'این دوره نیاز به تأیید آموزشگاه دارد؛ فاکتور پس از تأیید صادر می‌شود.'**
  String get reg_approval_hint;

  /// No description provided for @reg_new_registration.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نام جدید'**
  String get reg_new_registration;

  /// No description provided for @reg_cancel_registration.
  ///
  /// In fa, this message translates to:
  /// **'لغو درخواست'**
  String get reg_cancel_registration;

  /// No description provided for @reg_cancel_reason.
  ///
  /// In fa, this message translates to:
  /// **'دلیل لغو'**
  String get reg_cancel_reason;

  /// No description provided for @reg_retry.
  ///
  /// In fa, this message translates to:
  /// **'تلاش دوباره'**
  String get reg_retry;

  /// No description provided for @reg_err_forbidden.
  ///
  /// In fa, this message translates to:
  /// **'شما مجاز به این ثبت‌نام نیستید.'**
  String get reg_err_forbidden;

  /// No description provided for @reg_err_not_found.
  ///
  /// In fa, this message translates to:
  /// **'هنرجو یا کلاس یافت نشد یا به آن دسترسی ندارید.'**
  String get reg_err_not_found;

  /// No description provided for @reg_err_class_full.
  ///
  /// In fa, this message translates to:
  /// **'ظرفیت کلاس تکمیل است.'**
  String get reg_err_class_full;

  /// No description provided for @reg_err_period_closed.
  ///
  /// In fa, this message translates to:
  /// **'مهلت ثبت‌نام بسته است.'**
  String get reg_err_period_closed;

  /// No description provided for @reg_err_not_eligible.
  ///
  /// In fa, this message translates to:
  /// **'هنرجو شرایط این دوره را ندارد.'**
  String get reg_err_not_eligible;

  /// No description provided for @reg_err_age.
  ///
  /// In fa, this message translates to:
  /// **'سن هنرجو در بازه مجاز این دوره نیست.'**
  String get reg_err_age;

  /// No description provided for @reg_err_birth_date_required.
  ///
  /// In fa, this message translates to:
  /// **'این دوره محدودیت سنی دارد؛ تاریخ تولد لازم است.'**
  String get reg_err_birth_date_required;

  /// No description provided for @reg_err_placement_required.
  ///
  /// In fa, this message translates to:
  /// **'تعیین سطح برای این دوره الزامی است.'**
  String get reg_err_placement_required;

  /// No description provided for @reg_err_placement_mismatch.
  ///
  /// In fa, this message translates to:
  /// **'سطح کلاس با نتیجه تعیین سطح یکسان نیست.'**
  String get reg_err_placement_mismatch;

  /// No description provided for @reg_err_prerequisite.
  ///
  /// In fa, this message translates to:
  /// **'پیش‌نیاز این دوره گذرانده نشده است.'**
  String get reg_err_prerequisite;

  /// No description provided for @reg_err_already_enrolled.
  ///
  /// In fa, this message translates to:
  /// **'هنرجو قبلاً در این کلاس ثبت‌نام قطعی دارد.'**
  String get reg_err_already_enrolled;

  /// No description provided for @reg_err_already_submitted.
  ///
  /// In fa, this message translates to:
  /// **'درخواست ثبت‌نام قبلاً ارسال شده است.'**
  String get reg_err_already_submitted;

  /// No description provided for @reg_err_idempotency.
  ///
  /// In fa, this message translates to:
  /// **'این درخواست قبلاً با اطلاعات دیگری ارسال شده است؛ صفحه را تازه کنید.'**
  String get reg_err_idempotency;

  /// No description provided for @reg_err_guardian_required.
  ///
  /// In fa, this message translates to:
  /// **'برای هنرجوی زیر ۱۸ سال ثبت ولی الزامی است.'**
  String get reg_err_guardian_required;

  /// No description provided for @reg_err_inactive.
  ///
  /// In fa, this message translates to:
  /// **'این دوره، ارائه، کلاس یا شعبه فعال نیست.'**
  String get reg_err_inactive;

  /// No description provided for @reg_err_online_not_allowed.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نام آنلاین این دوره فعال نیست؛ با پذیرش تماس بگیرید.'**
  String get reg_err_online_not_allowed;

  /// No description provided for @reg_err_discount.
  ///
  /// In fa, this message translates to:
  /// **'تخفیف قابل اعمال نیست.'**
  String get reg_err_discount;

  /// No description provided for @reg_err_discount_reason.
  ///
  /// In fa, this message translates to:
  /// **'برای تخفیف دستی دلیل لازم است.'**
  String get reg_err_discount_reason;

  /// No description provided for @reg_err_installments.
  ///
  /// In fa, this message translates to:
  /// **'روش اقساطی برای این دوره یا با این تعداد مجاز نیست.'**
  String get reg_err_installments;

  /// No description provided for @reg_err_pay_later.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت بعدی فقط با مجوز مالی ممکن است.'**
  String get reg_err_pay_later;

  /// No description provided for @reg_err_student_required.
  ///
  /// In fa, this message translates to:
  /// **'هنرجو را انتخاب یا ثبت کنید.'**
  String get reg_err_student_required;

  /// No description provided for @reg_err_class_required.
  ///
  /// In fa, this message translates to:
  /// **'یک کلاس انتخاب کنید.'**
  String get reg_err_class_required;

  /// No description provided for @reg_err_student_exists.
  ///
  /// In fa, this message translates to:
  /// **'هنرجویی با این مشخصات وجود دارد؛ از جست‌وجو استفاده کنید.'**
  String get reg_err_student_exists;

  /// No description provided for @reg_err_payment_pending.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت در انتظار است.'**
  String get reg_err_payment_pending;

  /// No description provided for @reg_err_cancel_has_payment.
  ///
  /// In fa, this message translates to:
  /// **'برای این ثبت‌نام پرداخت ثبت شده؛ ابتدا بازپرداخت انجام شود.'**
  String get reg_err_cancel_has_payment;

  /// No description provided for @reg_detail_title.
  ///
  /// In fa, this message translates to:
  /// **'جزئیات ثبت‌نام'**
  String get reg_detail_title;

  /// No description provided for @reg_registered_at.
  ///
  /// In fa, this message translates to:
  /// **'تاریخ ثبت: {date}'**
  String reg_registered_at(String date);

  /// No description provided for @reg_student_number.
  ///
  /// In fa, this message translates to:
  /// **'شماره هنرجو: {number}'**
  String reg_student_number(String number);

  /// No description provided for @reg_section_catalog.
  ///
  /// In fa, this message translates to:
  /// **'دوره و کلاس'**
  String get reg_section_catalog;

  /// No description provided for @reg_department.
  ///
  /// In fa, this message translates to:
  /// **'دپارتمان'**
  String get reg_department;

  /// No description provided for @reg_section_pricing.
  ///
  /// In fa, this message translates to:
  /// **'مبالغ (محاسبه سرور)'**
  String get reg_section_pricing;

  /// No description provided for @reg_discount_kind_None.
  ///
  /// In fa, this message translates to:
  /// **'بدون تخفیف'**
  String get reg_discount_kind_None;

  /// No description provided for @reg_discount_kind_Coupon.
  ///
  /// In fa, this message translates to:
  /// **'کد تخفیف'**
  String get reg_discount_kind_Coupon;

  /// No description provided for @reg_discount_kind_Manual.
  ///
  /// In fa, this message translates to:
  /// **'تخفیف دستی'**
  String get reg_discount_kind_Manual;

  /// No description provided for @reg_discount_kind_Sibling.
  ///
  /// In fa, this message translates to:
  /// **'تخفیف خواهر/برادر'**
  String get reg_discount_kind_Sibling;

  /// No description provided for @reg_discount_kind_Referral.
  ///
  /// In fa, this message translates to:
  /// **'تخفیف معرفی'**
  String get reg_discount_kind_Referral;

  /// No description provided for @reg_discount_percent.
  ///
  /// In fa, this message translates to:
  /// **'{percent}٪'**
  String reg_discount_percent(String percent);

  /// No description provided for @reg_section_payment.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت و فاکتور'**
  String get reg_section_payment;

  /// No description provided for @reg_payment_state_NotRequired.
  ///
  /// In fa, this message translates to:
  /// **'پرداختی لازم نیست'**
  String get reg_payment_state_NotRequired;

  /// No description provided for @reg_payment_state_NotIssued.
  ///
  /// In fa, this message translates to:
  /// **'فاکتور هنوز صادر نشده'**
  String get reg_payment_state_NotIssued;

  /// No description provided for @reg_payment_state_Draft.
  ///
  /// In fa, this message translates to:
  /// **'پیش‌نویس'**
  String get reg_payment_state_Draft;

  /// No description provided for @reg_payment_state_Issued.
  ///
  /// In fa, this message translates to:
  /// **'در انتظار پرداخت'**
  String get reg_payment_state_Issued;

  /// No description provided for @reg_payment_state_PartiallyPaid.
  ///
  /// In fa, this message translates to:
  /// **'بخشی پرداخت شده'**
  String get reg_payment_state_PartiallyPaid;

  /// No description provided for @reg_payment_state_Paid.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت‌شده'**
  String get reg_payment_state_Paid;

  /// No description provided for @reg_payment_state_Overdue.
  ///
  /// In fa, this message translates to:
  /// **'سررسید گذشته'**
  String get reg_payment_state_Overdue;

  /// No description provided for @reg_payment_state_Cancelled.
  ///
  /// In fa, this message translates to:
  /// **'لغوشده'**
  String get reg_payment_state_Cancelled;

  /// No description provided for @reg_payment_state_Refunded.
  ///
  /// In fa, this message translates to:
  /// **'مستردشده'**
  String get reg_payment_state_Refunded;

  /// No description provided for @reg_paid.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت‌شده'**
  String get reg_paid;

  /// No description provided for @reg_refunded.
  ///
  /// In fa, this message translates to:
  /// **'مستردشده'**
  String get reg_refunded;

  /// No description provided for @reg_billed_to_family.
  ///
  /// In fa, this message translates to:
  /// **'صورت‌حساب به نام ولی/خانواده: {name}'**
  String reg_billed_to_family(String name);

  /// No description provided for @reg_billed_to_student.
  ///
  /// In fa, this message translates to:
  /// **'صورت‌حساب به نام خود هنرجو'**
  String get reg_billed_to_student;

  /// No description provided for @reg_section_enrollment.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نام قطعی'**
  String get reg_section_enrollment;

  /// No description provided for @reg_no_enrollment_yet.
  ///
  /// In fa, this message translates to:
  /// **'هنوز ثبت‌نام قطعی ایجاد نشده است.'**
  String get reg_no_enrollment_yet;

  /// No description provided for @reg_view_enrollment.
  ///
  /// In fa, this message translates to:
  /// **'مشاهده ثبت‌نام قطعی'**
  String get reg_view_enrollment;

  /// No description provided for @reg_view_invoice.
  ///
  /// In fa, this message translates to:
  /// **'مشاهده فاکتور'**
  String get reg_view_invoice;

  /// No description provided for @reg_section_contract.
  ///
  /// In fa, this message translates to:
  /// **'قرارداد'**
  String get reg_section_contract;

  /// No description provided for @reg_contract_status_PendingSignature.
  ///
  /// In fa, this message translates to:
  /// **'در انتظار امضا'**
  String get reg_contract_status_PendingSignature;

  /// No description provided for @reg_contract_status_Signed.
  ///
  /// In fa, this message translates to:
  /// **'امضا شد'**
  String get reg_contract_status_Signed;

  /// No description provided for @reg_contract_status_Declined.
  ///
  /// In fa, this message translates to:
  /// **'رد شد'**
  String get reg_contract_status_Declined;

  /// No description provided for @reg_contract_status_Cancelled.
  ///
  /// In fa, this message translates to:
  /// **'لغو شد'**
  String get reg_contract_status_Cancelled;

  /// No description provided for @reg_contract_version.
  ///
  /// In fa, this message translates to:
  /// **'نسخه قالب: {version}'**
  String reg_contract_version(int version);

  /// No description provided for @reg_sign_contract.
  ///
  /// In fa, this message translates to:
  /// **'مطالعه و امضای قرارداد'**
  String get reg_sign_contract;

  /// No description provided for @reg_decline_contract.
  ///
  /// In fa, this message translates to:
  /// **'رد قرارداد'**
  String get reg_decline_contract;

  /// No description provided for @reg_contract_accept.
  ///
  /// In fa, this message translates to:
  /// **'متن قرارداد را خواندم و می‌پذیرم'**
  String get reg_contract_accept;

  /// No description provided for @reg_signature_hint.
  ///
  /// In fa, this message translates to:
  /// **'در کادر زیر امضا کنید'**
  String get reg_signature_hint;

  /// No description provided for @reg_signature_clear.
  ///
  /// In fa, this message translates to:
  /// **'پاک کردن'**
  String get reg_signature_clear;

  /// No description provided for @reg_signature_confirm.
  ///
  /// In fa, this message translates to:
  /// **'ثبت امضا'**
  String get reg_signature_confirm;

  /// No description provided for @reg_signature_required.
  ///
  /// In fa, this message translates to:
  /// **'امضا الزامی است'**
  String get reg_signature_required;

  /// No description provided for @reg_section_history.
  ///
  /// In fa, this message translates to:
  /// **'تاریخچه'**
  String get reg_section_history;

  /// No description provided for @reg_history_line.
  ///
  /// In fa, this message translates to:
  /// **'{note} — {date}'**
  String reg_history_line(String note, String date);

  /// No description provided for @reg_action_pay.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت آنلاین'**
  String get reg_action_pay;

  /// No description provided for @reg_action_pay_remaining.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت مانده'**
  String get reg_action_pay_remaining;

  /// No description provided for @reg_action_approve.
  ///
  /// In fa, this message translates to:
  /// **'تأیید'**
  String get reg_action_approve;

  /// No description provided for @reg_action_reject.
  ///
  /// In fa, this message translates to:
  /// **'رد درخواست'**
  String get reg_action_reject;

  /// No description provided for @reg_action_edit.
  ///
  /// In fa, this message translates to:
  /// **'ویرایش'**
  String get reg_action_edit;

  /// No description provided for @reg_action_accept_offer.
  ///
  /// In fa, this message translates to:
  /// **'پذیرش صندلی پیشنهادی'**
  String get reg_action_accept_offer;

  /// No description provided for @reg_reject_reason.
  ///
  /// In fa, this message translates to:
  /// **'دلیل رد'**
  String get reg_reject_reason;

  /// No description provided for @reg_edit_title.
  ///
  /// In fa, this message translates to:
  /// **'ویرایش ثبت‌نام'**
  String get reg_edit_title;

  /// No description provided for @reg_edit_notes.
  ///
  /// In fa, this message translates to:
  /// **'توضیحات اداری'**
  String get reg_edit_notes;

  /// No description provided for @reg_edit_saved.
  ///
  /// In fa, this message translates to:
  /// **'تغییرات در سرور ذخیره شد'**
  String get reg_edit_saved;

  /// No description provided for @reg_edit_plan_locked.
  ///
  /// In fa, this message translates to:
  /// **'پس از صدور فاکتور، قیمت، تخفیف و روش پرداخت قابل تغییر نیست.'**
  String get reg_edit_plan_locked;

  /// No description provided for @reg_save.
  ///
  /// In fa, this message translates to:
  /// **'ذخیره'**
  String get reg_save;

  /// No description provided for @reg_dialog_cancel.
  ///
  /// In fa, this message translates to:
  /// **'انصراف'**
  String get reg_dialog_cancel;

  /// No description provided for @reg_refresh.
  ///
  /// In fa, this message translates to:
  /// **'به‌روزرسانی'**
  String get reg_refresh;

  /// No description provided for @reg_open_details.
  ///
  /// In fa, this message translates to:
  /// **'مشاهده جزئیات ثبت‌نام'**
  String get reg_open_details;

  /// No description provided for @reg_waitlist_offer_until.
  ///
  /// In fa, this message translates to:
  /// **'مهلت پذیرش تا {date}'**
  String reg_waitlist_offer_until(String date);

  /// No description provided for @reg_referral_code.
  ///
  /// In fa, this message translates to:
  /// **'کد معرف'**
  String get reg_referral_code;

  /// No description provided for @reg_err_referral_invalid.
  ///
  /// In fa, this message translates to:
  /// **'کد معرف معتبر نیست یا سقف استفاده آن تکمیل شده است.'**
  String get reg_err_referral_invalid;

  /// No description provided for @reg_err_referral_used.
  ///
  /// In fa, this message translates to:
  /// **'این هنرجو قبلاً از کد معرف استفاده کرده است.'**
  String get reg_err_referral_used;

  /// No description provided for @reg_err_referral_self.
  ///
  /// In fa, this message translates to:
  /// **'کد معرفِ خانواده خودتان قابل استفاده نیست.'**
  String get reg_err_referral_self;

  /// No description provided for @reg_err_referral_not_new.
  ///
  /// In fa, this message translates to:
  /// **'کد معرف فقط برای هنرجوی جدید است.'**
  String get reg_err_referral_not_new;

  /// No description provided for @reg_err_not_editable.
  ///
  /// In fa, this message translates to:
  /// **'این مورد قابل ویرایش نیست.'**
  String get reg_err_not_editable;

  /// No description provided for @reg_err_contract_required.
  ///
  /// In fa, this message translates to:
  /// **'ابتدا قرارداد ثبت‌نام را امضا کنید.'**
  String get reg_err_contract_required;

  /// No description provided for @reg_err_unauthorized_payer.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت‌کننده انتخاب‌شده مجاز نیست.'**
  String get reg_err_unauthorized_payer;

  /// No description provided for @reg_err_waitlist_expired.
  ///
  /// In fa, this message translates to:
  /// **'مهلت پذیرش صندلی پیشنهادی تمام شده است.'**
  String get reg_err_waitlist_expired;

  /// No description provided for @reg_err_invalid_transition.
  ///
  /// In fa, this message translates to:
  /// **'این عملیات در وضعیت فعلی ثبت‌نام ممکن نیست.'**
  String get reg_err_invalid_transition;

  /// No description provided for @pay_title.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت آنلاین'**
  String get pay_title;

  /// No description provided for @pay_amount_from_server.
  ///
  /// In fa, this message translates to:
  /// **'مبلغ قابل پرداخت (تعیین‌شده توسط سرور)'**
  String get pay_amount_from_server;

  /// No description provided for @pay_start.
  ///
  /// In fa, this message translates to:
  /// **'انتقال به درگاه پرداخت'**
  String get pay_start;

  /// No description provided for @pay_initiating.
  ///
  /// In fa, this message translates to:
  /// **'در حال آماده‌سازی پرداخت…'**
  String get pay_initiating;

  /// No description provided for @pay_pending.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت در درگاه در جریان است. پس از پایان پرداخت به برنامه بازگردید؛ نتیجه را سرور تأیید می‌کند.'**
  String get pay_pending;

  /// No description provided for @pay_check_status.
  ///
  /// In fa, this message translates to:
  /// **'بررسی نتیجه پرداخت'**
  String get pay_check_status;

  /// No description provided for @pay_reopen.
  ///
  /// In fa, this message translates to:
  /// **'بازکردن دوباره درگاه'**
  String get pay_reopen;

  /// No description provided for @pay_succeeded.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت توسط سرور تأیید شد.'**
  String get pay_succeeded;

  /// No description provided for @pay_enrolled.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نام قطعی شد.'**
  String get pay_enrolled;

  /// No description provided for @pay_failed.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت ناموفق بود یا تأیید نشد.'**
  String get pay_failed;

  /// No description provided for @pay_expired.
  ///
  /// In fa, this message translates to:
  /// **'مهلت این تلاش پرداخت تمام شد.'**
  String get pay_expired;

  /// No description provided for @pay_already_paid.
  ///
  /// In fa, this message translates to:
  /// **'این فاکتور قبلاً پرداخت شده است.'**
  String get pay_already_paid;

  /// No description provided for @pay_retry.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت دوباره'**
  String get pay_retry;

  /// No description provided for @pay_tracking.
  ///
  /// In fa, this message translates to:
  /// **'کد رهگیری: {code}'**
  String pay_tracking(String code);

  /// No description provided for @pay_close.
  ///
  /// In fa, this message translates to:
  /// **'بستن'**
  String get pay_close;

  /// No description provided for @pay_error.
  ///
  /// In fa, this message translates to:
  /// **'پرداخت آغاز نشد: {message}'**
  String pay_error(String message);

  /// No description provided for @enr_title.
  ///
  /// In fa, this message translates to:
  /// **'جزئیات ثبت‌نام قطعی'**
  String get enr_title;

  /// No description provided for @enr_start.
  ///
  /// In fa, this message translates to:
  /// **'شروع: {date}'**
  String enr_start(String date);

  /// No description provided for @enr_attendance.
  ///
  /// In fa, this message translates to:
  /// **'حضور و غیاب'**
  String get enr_attendance;

  /// No description provided for @enr_attendance_summary.
  ///
  /// In fa, this message translates to:
  /// **'حاضر {present} • تأخیر {late} • غایب {absent} (از {recorded} جلسه ثبت‌شده)'**
  String enr_attendance_summary(
      int present, int late, int absent, int recorded);

  /// No description provided for @enr_sessions.
  ///
  /// In fa, this message translates to:
  /// **'جلسات برگزارشده: {held} از {planned}'**
  String enr_sessions(int held, int planned);

  /// No description provided for @enr_financial.
  ///
  /// In fa, this message translates to:
  /// **'وضعیت مالی'**
  String get enr_financial;

  /// No description provided for @enr_financial_hidden.
  ///
  /// In fa, this message translates to:
  /// **'اطلاعات مالی برای شما قابل مشاهده نیست.'**
  String get enr_financial_hidden;

  /// No description provided for @enr_registration_ref.
  ///
  /// In fa, this message translates to:
  /// **'شماره ثبت‌نام: {number}'**
  String enr_registration_ref(String number);

  /// No description provided for @enr_current.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نام‌های فعلی'**
  String get enr_current;

  /// No description provided for @enr_none.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نام فعالی وجود ندارد.'**
  String get enr_none;

  /// No description provided for @enr_status_PendingPayment.
  ///
  /// In fa, this message translates to:
  /// **'در انتظار پرداخت'**
  String get enr_status_PendingPayment;

  /// No description provided for @enr_status_Confirmed.
  ///
  /// In fa, this message translates to:
  /// **'قطعی'**
  String get enr_status_Confirmed;

  /// No description provided for @enr_status_Waitlisted.
  ///
  /// In fa, this message translates to:
  /// **'لیست انتظار'**
  String get enr_status_Waitlisted;

  /// No description provided for @enr_status_Cancelled.
  ///
  /// In fa, this message translates to:
  /// **'لغوشده'**
  String get enr_status_Cancelled;

  /// No description provided for @enr_status_Transferred.
  ///
  /// In fa, this message translates to:
  /// **'منتقل‌شده'**
  String get enr_status_Transferred;

  /// No description provided for @enr_status_Dropped.
  ///
  /// In fa, this message translates to:
  /// **'انصراف'**
  String get enr_status_Dropped;

  /// No description provided for @enr_status_Completed.
  ///
  /// In fa, this message translates to:
  /// **'پایان‌یافته'**
  String get enr_status_Completed;

  /// No description provided for @reglist_title.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نام‌ها'**
  String get reglist_title;

  /// No description provided for @reglist_all.
  ///
  /// In fa, this message translates to:
  /// **'همه'**
  String get reglist_all;

  /// No description provided for @reglist_load_more.
  ///
  /// In fa, this message translates to:
  /// **'نمایش بیشتر'**
  String get reglist_load_more;

  /// No description provided for @reglist_empty.
  ///
  /// In fa, this message translates to:
  /// **'ثبت‌نامی یافت نشد.'**
  String get reglist_empty;

  /// No description provided for @reg_confirm_action.
  ///
  /// In fa, this message translates to:
  /// **'تأیید'**
  String get reg_confirm_action;

  /// Phase 6 — honest server-save feedback
  ///
  /// In fa, this message translates to:
  /// **'تغییر روی سرور ثبت نشد؛ لطفاً دوباره تلاش کنید.'**
  String get common_not_saved_server;

  /// Phase 6 — honest server-save feedback
  ///
  /// In fa, this message translates to:
  /// **'این عملیات هنوز به سرور متصل نیست و غیرفعال است.'**
  String get common_feature_unavailable;

  /// Phase 6 — honest server-save feedback
  ///
  /// In fa, this message translates to:
  /// **'روی سرور ثبت شد.'**
  String get common_saved_server;

  /// Phase 6 — honest server-save feedback
  ///
  /// In fa, this message translates to:
  /// **'روی دستگاه ذخیره شد؛ پس از برقراری اتصال ارسال می‌شود.'**
  String get attendance_queued_offline;

  /// Phase 6 — honest server-save feedback
  ///
  /// In fa, this message translates to:
  /// **'سرور برای این جلسه نتیجه دیگری ثبت کرده است؛ پیش از اصلاح آن را بررسی کنید.'**
  String get attendance_sync_conflict;

  /// No description provided for @reg_guardian_national_code_optional.
  ///
  /// In fa, this message translates to:
  /// **'کد ملی ولی (اختیاری)'**
  String get reg_guardian_national_code_optional;

  /// No description provided for @reg_family_login_hint.
  ///
  /// In fa, this message translates to:
  /// **'هنرجو و ولی با موبایل خود (یا کد ملی) و رمز اولیه وارد اپ آموزشگاه می‌شوند.'**
  String get reg_family_login_hint;

  /// No description provided for @reg_family_logins_title.
  ///
  /// In fa, this message translates to:
  /// **'ورود به اپلیکیشن (به خانواده اطلاع دهید)'**
  String get reg_family_logins_title;

  /// No description provided for @reg_family_login_student.
  ///
  /// In fa, this message translates to:
  /// **'هنرجو'**
  String get reg_family_login_student;

  /// No description provided for @reg_family_login_guardian.
  ///
  /// In fa, this message translates to:
  /// **'ولی'**
  String get reg_family_login_guardian;

  /// No description provided for @reg_family_login_username.
  ///
  /// In fa, this message translates to:
  /// **'نام کاربری: {username}'**
  String reg_family_login_username(String username);

  /// No description provided for @reg_family_login_password.
  ///
  /// In fa, this message translates to:
  /// **'رمز اولیه: {password}'**
  String reg_family_login_password(String password);

  /// No description provided for @reg_family_login_existing.
  ///
  /// In fa, this message translates to:
  /// **'حساب از قبل وجود دارد؛ رمز فعلی خودش'**
  String get reg_family_login_existing;

  /// No description provided for @reg_family_login_change_hint.
  ///
  /// In fa, this message translates to:
  /// **'در اولین ورود، اپ از کاربر می‌خواهد رمز شخصی تعیین کند.'**
  String get reg_family_login_change_hint;

  /// No description provided for @auth_username_label.
  ///
  /// In fa, this message translates to:
  /// **'موبایل یا کد ملی (نام کاربری)'**
  String get auth_username_label;

  /// No description provided for @auth_username_hint.
  ///
  /// In fa, this message translates to:
  /// **'۰۹۱۲۳۴۵۶۷۸۹'**
  String get auth_username_hint;

  /// No description provided for @auth_set_personal_password_title.
  ///
  /// In fa, this message translates to:
  /// **'تعیین رمز شخصی'**
  String get auth_set_personal_password_title;

  /// No description provided for @auth_logout.
  ///
  /// In fa, this message translates to:
  /// **'خروج'**
  String get auth_logout;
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

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Persian (`fa`).
class AppLocalizationsFa extends AppLocalizations {
  AppLocalizationsFa([String locale = 'fa']) : super(locale);

  @override
  String get appName => '';

  @override
  String get loading => 'در حال بارگذاری...';

  @override
  String get error_network_timeout =>
      'اتصال به سرور قطع شد. لطفاً اینترنت خود را بررسی کنید.';

  @override
  String get error_server => 'خطا در ارتباط با سرور';

  @override
  String get error_unknown => 'خطای ناشناخته رخ داد';

  @override
  String get error_forbidden => 'شما اجازه دسترسی به این اطلاعات را ندارید.';

  @override
  String get error_not_found =>
      'اطلاعات مورد نظر یافت نشد یا به آن دسترسی ندارید.';

  @override
  String get error_session_expired =>
      'نشست کاربری شما منقضی شده است. لطفاً دوباره وارد شوید.';

  @override
  String get retry => 'تلاش مجدد';

  @override
  String get cancel => 'لغو';

  @override
  String get confirm => 'تأیید';

  @override
  String get save => 'ذخیره';

  @override
  String get logout => 'خروج از حساب';

  @override
  String get attendance_title => 'حضور و غیاب';

  @override
  String get attendance_no_session => 'جلسه‌ای برای امروز ثبت نشده است';

  @override
  String get attendance_mark_present => 'حاضر';

  @override
  String get attendance_mark_absent => 'غایب';

  @override
  String get attendance_mark_late => 'تأخیر';

  @override
  String get attendance_mark_all_present => 'همه حاضر';

  @override
  String get attendance_submit => 'ثبت و تأیید جلسه';

  @override
  String get attendance_submit_success => 'جلسه با موفقیت ثبت و تأیید شد';

  @override
  String get attendance_error_submit => 'خطا در ثبت حضور و غیاب';

  @override
  String get teacher_shell_title => 'پوسته استاد';

  @override
  String get parent_shell_title => 'پوسته والد';

  @override
  String get student_shell_title => 'پوسته هنرجو';

  @override
  String get kiosk_shell_title => 'کیوسک حضور';

  @override
  String get switch_experience => 'تغییر نقش';

  @override
  String get login_title => 'ورود به ';

  @override
  String get login_phone_hint => 'شماره موبایل خود را وارد کنید';

  @override
  String get login_otp_hint => 'کد ۶ رقمی ارسال‌شده را وارد کنید';

  @override
  String get login_send_otp => 'ارسال کد';

  @override
  String get login_verify => 'ورود';

  @override
  String get finance_balance => 'موجودی حساب';

  @override
  String get finance_debt => 'بدهی';

  @override
  String get finance_pay => 'پرداخت';

  @override
  String session_number(int number, int total) {
    return 'جلسه $number از $total';
  }

  @override
  String get topics_covered_hint => 'مباحث تدریس‌شده در این جلسه را وارد کنید';

  @override
  String get homework_hint => 'تکلیف این جلسه را وارد کنید (اختیاری)';
}

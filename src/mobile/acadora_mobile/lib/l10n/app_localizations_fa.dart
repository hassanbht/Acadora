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

  @override
  String get reg_title => 'ثبت‌نام در کلاس';

  @override
  String get reg_step_student => 'هنرجو';

  @override
  String get reg_step_course => 'دوره و ارائه';

  @override
  String get reg_step_class => 'کلاس';

  @override
  String get reg_step_details => 'جزئیات ثبت‌نام';

  @override
  String get reg_step_pricing => 'قیمت و تخفیف';

  @override
  String get reg_step_plan => 'روش پرداخت';

  @override
  String get reg_step_review => 'بازبینی و تأیید';

  @override
  String get reg_next => 'ادامه';

  @override
  String get reg_back => 'قبلی';

  @override
  String get reg_submit => 'ثبت نهایی';

  @override
  String get reg_search_student_hint => 'جست‌وجو با نام، کد ملی یا موبایل';

  @override
  String get reg_existing_student => 'هنرجوی موجود';

  @override
  String get reg_new_student => 'هنرجوی جدید';

  @override
  String get reg_select_child => 'فرزند خود را انتخاب کنید';

  @override
  String get reg_self_student => 'ثبت‌نام برای خودم';

  @override
  String get reg_first_name => 'نام *';

  @override
  String get reg_last_name => 'نام خانوادگی *';

  @override
  String get reg_mobile_optional => 'موبایل (اختیاری)';

  @override
  String get reg_birth_date_optional =>
      'تاریخ تولد (برای دوره‌های دارای محدودیت سنی لازم است)';

  @override
  String get reg_national_code_optional => 'کد ملی (اختیاری)';

  @override
  String get reg_guardian_section => 'ولی / سرپرست';

  @override
  String get reg_guardian_hint => 'برای هنرجوی زیر ۱۸ سال الزامی است';

  @override
  String get reg_guardian_mobile => 'موبایل ولی *';

  @override
  String get reg_relationship => 'نسبت';

  @override
  String get reg_branch => 'شعبه';

  @override
  String get reg_all_branches => 'همه شعبه‌های مجاز';

  @override
  String get reg_course => 'دوره';

  @override
  String get reg_level => 'سطح';

  @override
  String get reg_offering => 'ارائه (ترم / قیمت)';

  @override
  String get reg_any => 'همه';

  @override
  String get reg_empty => 'موردی یافت نشد';

  @override
  String get reg_loading => 'در حال بارگذاری…';

  @override
  String reg_teacher(String name) {
    return 'مدرس: $name';
  }

  @override
  String reg_room(String name) {
    return 'کلاس/اتاق: $name';
  }

  @override
  String reg_seats(int capacity, int available) {
    return 'ظرفیت $capacity — خالی $available';
  }

  @override
  String get reg_class_full => 'ظرفیت تکمیل';

  @override
  String get reg_join_waitlist =>
      'در صورت تکمیل ظرفیت، به لیست انتظار اضافه شود';

  @override
  String get reg_notes => 'توضیحات (اختیاری)';

  @override
  String get reg_coupon_code => 'کد تخفیف';

  @override
  String get reg_manual_discount => 'تخفیف دستی (ریال)';

  @override
  String get reg_manual_discount_reason => 'دلیل تخفیف دستی *';

  @override
  String get reg_plan_full => 'پرداخت کامل';

  @override
  String get reg_plan_installments => 'اقساطی';

  @override
  String get reg_plan_pay_later => 'پرداخت بعدی (مجوز مالی)';

  @override
  String get reg_installment_count => 'تعداد اقساط';

  @override
  String get reg_get_quote => 'محاسبه قیمت توسط سرور';

  @override
  String get reg_price_from_server => 'مبالغ توسط سرور محاسبه شده است';

  @override
  String get reg_base_price => 'شهریه پایه';

  @override
  String get reg_registration_fee => 'هزینه ثبت‌نام';

  @override
  String get reg_material_fee => 'هزینه مواد';

  @override
  String get reg_discount => 'تخفیف';

  @override
  String get reg_final_amount => 'مبلغ نهایی';

  @override
  String get reg_due_now => 'پرداخت اولیه';

  @override
  String get reg_remaining => 'باقی‌مانده';

  @override
  String reg_installment_line(int number, String amount, String date) {
    return 'قسط $number: $amount — سررسید $date';
  }

  @override
  String reg_amount_toman(String amount) {
    return '$amount تومان';
  }

  @override
  String get reg_summary_student => 'هنرجو';

  @override
  String get reg_summary_schedule => 'برنامه';

  @override
  String get reg_status_PendingPayment => 'در انتظار پرداخت';

  @override
  String get reg_status_PendingApproval => 'در انتظار تأیید';

  @override
  String get reg_status_Waitlisted => 'در لیست انتظار';

  @override
  String get reg_status_Approved => 'تأیید شد — ثبت‌نام قطعی';

  @override
  String get reg_status_Cancelled => 'لغو شد';

  @override
  String get reg_status_Rejected => 'رد شد';

  @override
  String get reg_status_Draft => 'پیش‌نویس';

  @override
  String get reg_success_title => 'درخواست ثبت‌نام ثبت شد';

  @override
  String reg_number(String number) {
    return 'شماره ثبت‌نام: $number';
  }

  @override
  String reg_invoice_number(String number) {
    return 'فاکتور: $number';
  }

  @override
  String get reg_payment_pending_hint =>
      'ثبت‌نام پس از پرداخت (یا پرداخت قسط اول) قطعی می‌شود.';

  @override
  String get reg_waitlist_hint =>
      'در صورت آزاد شدن صندلی به شما اطلاع داده می‌شود و تا مهلت تعیین‌شده فرصت پذیرش دارید.';

  @override
  String get reg_approval_hint =>
      'این دوره نیاز به تأیید آموزشگاه دارد؛ فاکتور پس از تأیید صادر می‌شود.';

  @override
  String get reg_new_registration => 'ثبت‌نام جدید';

  @override
  String get reg_cancel_registration => 'لغو درخواست';

  @override
  String get reg_cancel_reason => 'دلیل لغو';

  @override
  String get reg_retry => 'تلاش دوباره';

  @override
  String get reg_err_forbidden => 'شما مجاز به این ثبت‌نام نیستید.';

  @override
  String get reg_err_not_found =>
      'هنرجو یا کلاس یافت نشد یا به آن دسترسی ندارید.';

  @override
  String get reg_err_class_full => 'ظرفیت کلاس تکمیل است.';

  @override
  String get reg_err_period_closed => 'مهلت ثبت‌نام بسته است.';

  @override
  String get reg_err_not_eligible => 'هنرجو شرایط این دوره را ندارد.';

  @override
  String get reg_err_age => 'سن هنرجو در بازه مجاز این دوره نیست.';

  @override
  String get reg_err_birth_date_required =>
      'این دوره محدودیت سنی دارد؛ تاریخ تولد لازم است.';

  @override
  String get reg_err_placement_required =>
      'تعیین سطح برای این دوره الزامی است.';

  @override
  String get reg_err_placement_mismatch =>
      'سطح کلاس با نتیجه تعیین سطح یکسان نیست.';

  @override
  String get reg_err_prerequisite => 'پیش‌نیاز این دوره گذرانده نشده است.';

  @override
  String get reg_err_already_enrolled =>
      'هنرجو قبلاً در این کلاس ثبت‌نام قطعی دارد.';

  @override
  String get reg_err_already_submitted =>
      'درخواست ثبت‌نام قبلاً ارسال شده است.';

  @override
  String get reg_err_idempotency =>
      'این درخواست قبلاً با اطلاعات دیگری ارسال شده است؛ صفحه را تازه کنید.';

  @override
  String get reg_err_guardian_required =>
      'برای هنرجوی زیر ۱۸ سال ثبت ولی الزامی است.';

  @override
  String get reg_err_inactive => 'این دوره، ارائه، کلاس یا شعبه فعال نیست.';

  @override
  String get reg_err_online_not_allowed =>
      'ثبت‌نام آنلاین این دوره فعال نیست؛ با پذیرش تماس بگیرید.';

  @override
  String get reg_err_discount => 'تخفیف قابل اعمال نیست.';

  @override
  String get reg_err_discount_reason => 'برای تخفیف دستی دلیل لازم است.';

  @override
  String get reg_err_installments =>
      'روش اقساطی برای این دوره یا با این تعداد مجاز نیست.';

  @override
  String get reg_err_pay_later => 'پرداخت بعدی فقط با مجوز مالی ممکن است.';

  @override
  String get reg_err_student_required => 'هنرجو را انتخاب یا ثبت کنید.';

  @override
  String get reg_err_class_required => 'یک کلاس انتخاب کنید.';

  @override
  String get reg_err_student_exists =>
      'هنرجویی با این مشخصات وجود دارد؛ از جست‌وجو استفاده کنید.';

  @override
  String get reg_err_payment_pending => 'پرداخت در انتظار است.';

  @override
  String get reg_err_cancel_has_payment =>
      'برای این ثبت‌نام پرداخت ثبت شده؛ ابتدا بازپرداخت انجام شود.';
}

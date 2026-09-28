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

  @override
  String get reg_detail_title => 'جزئیات ثبت‌نام';

  @override
  String reg_registered_at(String date) {
    return 'تاریخ ثبت: $date';
  }

  @override
  String reg_student_number(String number) {
    return 'شماره هنرجو: $number';
  }

  @override
  String get reg_section_catalog => 'دوره و کلاس';

  @override
  String get reg_department => 'دپارتمان';

  @override
  String get reg_section_pricing => 'مبالغ (محاسبه سرور)';

  @override
  String get reg_discount_kind_None => 'بدون تخفیف';

  @override
  String get reg_discount_kind_Coupon => 'کد تخفیف';

  @override
  String get reg_discount_kind_Manual => 'تخفیف دستی';

  @override
  String get reg_discount_kind_Sibling => 'تخفیف خواهر/برادر';

  @override
  String get reg_discount_kind_Referral => 'تخفیف معرفی';

  @override
  String reg_discount_percent(String percent) {
    return '$percent٪';
  }

  @override
  String get reg_section_payment => 'پرداخت و فاکتور';

  @override
  String get reg_payment_state_NotRequired => 'پرداختی لازم نیست';

  @override
  String get reg_payment_state_NotIssued => 'فاکتور هنوز صادر نشده';

  @override
  String get reg_payment_state_Draft => 'پیش‌نویس';

  @override
  String get reg_payment_state_Issued => 'در انتظار پرداخت';

  @override
  String get reg_payment_state_PartiallyPaid => 'بخشی پرداخت شده';

  @override
  String get reg_payment_state_Paid => 'پرداخت‌شده';

  @override
  String get reg_payment_state_Overdue => 'سررسید گذشته';

  @override
  String get reg_payment_state_Cancelled => 'لغوشده';

  @override
  String get reg_payment_state_Refunded => 'مستردشده';

  @override
  String get reg_paid => 'پرداخت‌شده';

  @override
  String get reg_refunded => 'مستردشده';

  @override
  String reg_billed_to_family(String name) {
    return 'صورت‌حساب به نام ولی/خانواده: $name';
  }

  @override
  String get reg_billed_to_student => 'صورت‌حساب به نام خود هنرجو';

  @override
  String get reg_section_enrollment => 'ثبت‌نام قطعی';

  @override
  String get reg_no_enrollment_yet => 'هنوز ثبت‌نام قطعی ایجاد نشده است.';

  @override
  String get reg_view_enrollment => 'مشاهده ثبت‌نام قطعی';

  @override
  String get reg_view_invoice => 'مشاهده فاکتور';

  @override
  String get reg_section_contract => 'قرارداد';

  @override
  String get reg_contract_status_PendingSignature => 'در انتظار امضا';

  @override
  String get reg_contract_status_Signed => 'امضا شد';

  @override
  String get reg_contract_status_Declined => 'رد شد';

  @override
  String get reg_contract_status_Cancelled => 'لغو شد';

  @override
  String reg_contract_version(int version) {
    return 'نسخه قالب: $version';
  }

  @override
  String get reg_sign_contract => 'مطالعه و امضای قرارداد';

  @override
  String get reg_decline_contract => 'رد قرارداد';

  @override
  String get reg_contract_accept => 'متن قرارداد را خواندم و می‌پذیرم';

  @override
  String get reg_signature_hint => 'در کادر زیر امضا کنید';

  @override
  String get reg_signature_clear => 'پاک کردن';

  @override
  String get reg_signature_confirm => 'ثبت امضا';

  @override
  String get reg_signature_required => 'امضا الزامی است';

  @override
  String get reg_section_history => 'تاریخچه';

  @override
  String reg_history_line(String note, String date) {
    return '$note — $date';
  }

  @override
  String get reg_action_pay => 'پرداخت آنلاین';

  @override
  String get reg_action_pay_remaining => 'پرداخت مانده';

  @override
  String get reg_action_approve => 'تأیید';

  @override
  String get reg_action_reject => 'رد درخواست';

  @override
  String get reg_action_edit => 'ویرایش';

  @override
  String get reg_action_accept_offer => 'پذیرش صندلی پیشنهادی';

  @override
  String get reg_reject_reason => 'دلیل رد';

  @override
  String get reg_edit_title => 'ویرایش ثبت‌نام';

  @override
  String get reg_edit_notes => 'توضیحات اداری';

  @override
  String get reg_edit_saved => 'تغییرات در سرور ذخیره شد';

  @override
  String get reg_edit_plan_locked =>
      'پس از صدور فاکتور، قیمت، تخفیف و روش پرداخت قابل تغییر نیست.';

  @override
  String get reg_save => 'ذخیره';

  @override
  String get reg_dialog_cancel => 'انصراف';

  @override
  String get reg_refresh => 'به‌روزرسانی';

  @override
  String get reg_open_details => 'مشاهده جزئیات ثبت‌نام';

  @override
  String reg_waitlist_offer_until(String date) {
    return 'مهلت پذیرش تا $date';
  }

  @override
  String get reg_referral_code => 'کد معرف';

  @override
  String get reg_err_referral_invalid =>
      'کد معرف معتبر نیست یا سقف استفاده آن تکمیل شده است.';

  @override
  String get reg_err_referral_used =>
      'این هنرجو قبلاً از کد معرف استفاده کرده است.';

  @override
  String get reg_err_referral_self =>
      'کد معرفِ خانواده خودتان قابل استفاده نیست.';

  @override
  String get reg_err_referral_not_new => 'کد معرف فقط برای هنرجوی جدید است.';

  @override
  String get reg_err_not_editable => 'این مورد قابل ویرایش نیست.';

  @override
  String get reg_err_contract_required => 'ابتدا قرارداد ثبت‌نام را امضا کنید.';

  @override
  String get reg_err_unauthorized_payer => 'پرداخت‌کننده انتخاب‌شده مجاز نیست.';

  @override
  String get reg_err_waitlist_expired =>
      'مهلت پذیرش صندلی پیشنهادی تمام شده است.';

  @override
  String get reg_err_invalid_transition =>
      'این عملیات در وضعیت فعلی ثبت‌نام ممکن نیست.';

  @override
  String get pay_title => 'پرداخت آنلاین';

  @override
  String get pay_amount_from_server => 'مبلغ قابل پرداخت (تعیین‌شده توسط سرور)';

  @override
  String get pay_start => 'انتقال به درگاه پرداخت';

  @override
  String get pay_initiating => 'در حال آماده‌سازی پرداخت…';

  @override
  String get pay_pending =>
      'پرداخت در درگاه در جریان است. پس از پایان پرداخت به برنامه بازگردید؛ نتیجه را سرور تأیید می‌کند.';

  @override
  String get pay_check_status => 'بررسی نتیجه پرداخت';

  @override
  String get pay_reopen => 'بازکردن دوباره درگاه';

  @override
  String get pay_succeeded => 'پرداخت توسط سرور تأیید شد.';

  @override
  String get pay_enrolled => 'ثبت‌نام قطعی شد.';

  @override
  String get pay_failed => 'پرداخت ناموفق بود یا تأیید نشد.';

  @override
  String get pay_expired => 'مهلت این تلاش پرداخت تمام شد.';

  @override
  String get pay_already_paid => 'این فاکتور قبلاً پرداخت شده است.';

  @override
  String get pay_retry => 'پرداخت دوباره';

  @override
  String pay_tracking(String code) {
    return 'کد رهگیری: $code';
  }

  @override
  String get pay_close => 'بستن';

  @override
  String pay_error(String message) {
    return 'پرداخت آغاز نشد: $message';
  }

  @override
  String get enr_title => 'جزئیات ثبت‌نام قطعی';

  @override
  String enr_start(String date) {
    return 'شروع: $date';
  }

  @override
  String get enr_attendance => 'حضور و غیاب';

  @override
  String enr_attendance_summary(
      int present, int late, int absent, int recorded) {
    return 'حاضر $present • تأخیر $late • غایب $absent (از $recorded جلسه ثبت‌شده)';
  }

  @override
  String enr_sessions(int held, int planned) {
    return 'جلسات برگزارشده: $held از $planned';
  }

  @override
  String get enr_financial => 'وضعیت مالی';

  @override
  String get enr_financial_hidden => 'اطلاعات مالی برای شما قابل مشاهده نیست.';

  @override
  String enr_registration_ref(String number) {
    return 'شماره ثبت‌نام: $number';
  }

  @override
  String get enr_current => 'ثبت‌نام‌های فعلی';

  @override
  String get enr_none => 'ثبت‌نام فعالی وجود ندارد.';

  @override
  String get enr_status_PendingPayment => 'در انتظار پرداخت';

  @override
  String get enr_status_Confirmed => 'قطعی';

  @override
  String get enr_status_Waitlisted => 'لیست انتظار';

  @override
  String get enr_status_Cancelled => 'لغوشده';

  @override
  String get enr_status_Transferred => 'منتقل‌شده';

  @override
  String get enr_status_Dropped => 'انصراف';

  @override
  String get enr_status_Completed => 'پایان‌یافته';

  @override
  String get reglist_title => 'ثبت‌نام‌ها';

  @override
  String get reglist_all => 'همه';

  @override
  String get reglist_load_more => 'نمایش بیشتر';

  @override
  String get reglist_empty => 'ثبت‌نامی یافت نشد.';

  @override
  String get reg_confirm_action => 'تأیید';

  @override
  String get common_not_saved_server =>
      'تغییر روی سرور ثبت نشد؛ لطفاً دوباره تلاش کنید.';

  @override
  String get common_feature_unavailable =>
      'این عملیات هنوز به سرور متصل نیست و غیرفعال است.';

  @override
  String get common_saved_server => 'روی سرور ثبت شد.';

  @override
  String get attendance_queued_offline =>
      'روی دستگاه ذخیره شد؛ پس از برقراری اتصال ارسال می‌شود.';

  @override
  String get attendance_sync_conflict =>
      'سرور برای این جلسه نتیجه دیگری ثبت کرده است؛ پیش از اصلاح آن را بررسی کنید.';

  @override
  String get reg_guardian_national_code_optional => 'کد ملی ولی (اختیاری)';

  @override
  String get reg_family_login_hint =>
      'هنرجو و ولی با موبایل خود (یا کد ملی) و رمز اولیه وارد اپ آموزشگاه می‌شوند.';

  @override
  String get reg_family_logins_title =>
      'ورود به اپلیکیشن (به خانواده اطلاع دهید)';

  @override
  String get reg_family_login_student => 'هنرجو';

  @override
  String get reg_family_login_guardian => 'ولی';

  @override
  String reg_family_login_username(String username) {
    return 'نام کاربری: $username';
  }

  @override
  String reg_family_login_password(String password) {
    return 'رمز اولیه: $password';
  }

  @override
  String get reg_family_login_existing =>
      'حساب از قبل وجود دارد؛ رمز فعلی خودش';

  @override
  String get reg_family_login_change_hint =>
      'در اولین ورود، اپ از کاربر می‌خواهد رمز شخصی تعیین کند.';

  @override
  String get auth_username_label => 'موبایل یا کد ملی (نام کاربری)';

  @override
  String get auth_username_hint => '۰۹۱۲۳۴۵۶۷۸۹';

  @override
  String get auth_set_personal_password_title => 'تعیین رمز شخصی';

  @override
  String get auth_logout => 'خروج';
}

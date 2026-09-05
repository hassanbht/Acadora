class ErrorMapper {
  static const Map<String, String> _persianMessages = {
    'session.already_finalized': 'این جلسه قبلاً نهایی شده است.',
    'attendance.session_finalized': 'جلسه نهایی شده و امکان تغییر حضور و غیاب وجود ندارد.',
    'session.no_attendance': 'لطفاً پیش از نهایی‌سازی، حضور و غیاب را ثبت کنید.',
    'phone.invalid': 'شماره موبایل وارد شده معتبر نیست.',
    'payment.idempotency_required': 'شناسه یکتایی پرداخت نامعتبر است.',
    'enrollment.class_full': 'ظرفیت این کلاس تکمیل شده است.',
    'network.timeout': 'ارتباط با سرور برقرار نشد. داده‌ها به صورت آفلاین ذخیره شدند.',
    'auth.rate_limited': 'تعداد تلاش‌های ناموفق ورود بیش از حد مجاز است. لطفاً چند دقیقه دیگر مجدداً تلاش نمایید.',
    'auth.invalid_credentials': 'نام کاربری یا کلمه عبور وارد شده نادرست است.',
    'auth.user_not_found': 'کاربری با مشخصات وارد شده یافت نشد.',
    'auth.otp_expired': 'کد تایید منقضی شده است. لطفاً مجدداً درخواست ارسال کد دهید.',
    'auth.otp_invalid': 'کد تایید وارد شده نادرست است.',
  };

  static String mapToMessage(String code, [String? fallback]) {
    return _persianMessages[code] ?? fallback ?? 'خطایی در پردازش اطلاعات رخ داد ($code)';
  }
}

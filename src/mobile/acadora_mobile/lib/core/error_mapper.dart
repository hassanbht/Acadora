class ErrorMapper {
  static const Map<String, String> _persianMessages = {
    'session.already_finalized': 'این جلسه قبلاً نهایی شده است.',
    'attendance.session_finalized': 'جلسه نهایی شده و امکان تغییر حضور و غیاب وجود ندارد.',
    'session.no_attendance': 'لطفاً پیش از نهایی‌سازی، حضور و غیاب را ثبت کنید.',
    'phone.invalid': 'شماره موبایل وارد شده معتبر نیست.',
    'payment.idempotency_required': 'شناسه یکتایی پرداخت نامعتبر است.',
    'enrollment.class_full': 'ظرفیت این کلاس تکمیل شده است.',
    'network.timeout': 'ارتباط با سرور برقرار نشد. داده‌ها به صورت آفلاین ذخیره شدند.',
  };

  static String mapToMessage(String code, [String? fallback]) {
    return _persianMessages[code] ?? fallback ?? 'خطایی در پردازش اطلاعات رخ داد ($code)';
  }
}

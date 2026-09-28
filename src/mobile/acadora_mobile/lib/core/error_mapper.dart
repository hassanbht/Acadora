class ErrorMapper {
  static const Map<String, String> _persianMessages = {
    'http.conflict': 'این عملیات با وضعیت فعلی اطلاعات تعارض دارد.',
    'http.unprocessable': 'شرایط لازم برای این عملیات برقرار نیست.',
    'http.gone': 'این قابلیت بازنشسته شده است؛ لطفاً برنامه را به‌روزرسانی کنید.',
    'session.already_finalized': 'این جلسه قبلاً نهایی شده است.',
    'attendance.session_finalized':
        'جلسه نهایی شده و امکان تغییر حضور و غیاب وجود ندارد.',
    'session.no_attendance':
        'لطفاً پیش از نهایی‌سازی، حضور و غیاب را ثبت کنید.',
    'phone.invalid': 'شماره موبایل وارد شده معتبر نیست.',
    'payment.idempotency_required': 'شناسه یکتایی پرداخت نامعتبر است.',
    'enrollment.class_full': 'ظرفیت این کلاس تکمیل شده است.',
    'network.timeout':
        'ارتباط با سرور برقرار نشد. داده‌ها به صورت آفلاین ذخیره شدند.',
    'auth.rate_limited':
        'تعداد تلاش‌های ناموفق ورود بیش از حد مجاز است. لطفاً چند دقیقه دیگر مجدداً تلاش نمایید.',
    'auth.invalid_credentials': 'نام کاربری یا کلمه عبور وارد شده نادرست است.',
    'auth.user_not_found': 'کاربری با مشخصات وارد شده یافت نشد.',
    'auth.otp_expired':
        'کد تایید منقضی شده است. لطفاً مجدداً درخواست ارسال کد دهید.',
    'auth.otp_invalid': 'کد تایید وارد شده نادرست است.',
    'auth.password_too_short': 'رمز عبور باید حداقل ۸ کاراکتر باشد.',
    'user.password_too_short': 'رمز عبور باید حداقل ۸ کاراکتر باشد.',
    'auth.password_mismatch': 'رمز عبور و تکرار آن مطابقت ندارند.',
    'auth.invalid_old_password': 'رمز عبور فعلی نادرست است.',
    'register.rate_limited':
        'تعداد درخواست ثبت‌نام بیش از حد مجاز است. کمی صبر کنید',
    'register.user_exists': 'کاربری با این شماره موبایل قبلاً ثبت‌نام کرده است',
    // Phase 0/1 — دسترسی و دامنه داده
    'register.disabled':
        'ثبت‌نام عمومی غیرفعال است. برای ایجاد حساب با آموزشگاه تماس بگیرید.',
    'auth.forbidden': 'شما اجازه دسترسی به این اطلاعات را ندارید.',
    'auth.account_disabled': 'حساب کاربری شما غیرفعال شده است.',
    'auth.session_invalid':
        'حساب کاربری غیرفعال یا نامعتبر است. لطفاً دوباره وارد شوید.',
    'auth.tenant_claim_missing': 'نشست کاربری معتبر نیست. لطفاً دوباره وارد شوید.',
    'tenant.mismatch': 'این درخواست متعلق به آموزشگاه حساب شما نیست.',
    'scope.academy_wide_required':
        'این گزارش فقط برای دسترسی سطح کل آموزشگاه در دسترس است.',
    'http.not_found': 'اطلاعات مورد نظر یافت نشد یا به آن دسترسی ندارید.',
    'me.not_student': 'حساب شما به پرونده هنرجو متصل نیست.',
    'me.not_guardian': 'حساب شما به پرونده ولی متصل نیست.',
    'me.not_teacher': 'حساب شما به پرونده مدرس متصل نیست.',
    'guardian.child_not_found': 'این هنرجو در فهرست فرزندان شما نیست.',
    'identity.person_not_linked': 'حساب شما به پرونده شخص متصل نیست.',
    // Phase 6 — legacy registration edit retired (same text as reg_err_not_editable)
    'registration.not_editable': 'این مورد قابل ویرایش نیست.',
    'registration.legacy_edit_retired': 'این مورد قابل ویرایش نیست.',
  };

  static String mapToMessage(String code, [String? fallback]) {
    return _persianMessages[code] ??
        fallback ??
        'خطایی در پردازش اطلاعات رخ داد ($code)';
  }
}

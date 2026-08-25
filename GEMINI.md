# Acadora (آکادورا) — Gemini & Antigravity Configuration

این فایل حاوی قوانین و تنظیمات اصلی پروژه **Acadora** برای ابزار Antigravity / Gemini است.

## قوانین ۱۰ گانه شکست‌ناپذیر
1. **هیچ کوئری بدون `tenant_id`:** سیستم بر پایه Postgres RLS و Tenant Isolation طراحی شده است.
2. **واحد پول = `numeric(18,0)` ریال:** هرگز از `double` یا `float` برای پول استفاده نکنید. در C# همواره از Value Object به نام `Money` استفاده شود.
3. **زمان = `timestamptz` UTC در DB:** تبدیل تاریخ جلالی فقط در لایه Presentation صورت می‌پذیرد. `DateTime.Now` ممنوع است و همیشه `IClock` تزریق می‌شود.
4. **حذف فیزیکی ممنوع:** حذف منطقی با `deleted_at` همراه با Audit Log.
5. **Ledgerها فقط-افزودنی‌اند (Append-Only):** `UPDATE` روی `account_ledger` و `session_credit_ledger` ممنوع است و برای اصلاح از ورودی معکوس استفاده می‌شود.
6. **رویداد مالی فقط از `session.finalized`:** هیچ کد دیگری نباید اعتبار جلسه را کسر کند.
7. **عدم Merge خودکار داده‌های مالی در Sync آفلاین:** در هنگام تعارض، تصمیم‌گیری به کاربر واگذار می‌شود.
8. **الزام Idempotency:** تمامی درخواست‌های POST مالی و عملیات همگام‌سازی (Sync) باید دارای `Idempotency-Key` باشند.
9. **حفظ حریم خصوصی و امنیت لاگ:** ثبت OTP، توکن، کدملی و شماره کارت در لاگ‌ها اکیداً ممنوع است.
10. **به‌روزرسانی چک‌لیست و مستندات:** با هر فیچر جدید، مستندات و چک‌لیست مربوطه در `docs/` به‌روزرسانی می‌شوند.

## مهارت‌های فعال (Custom Skills)
- `academy-domain`: قوانین دامنه، اینوریانت‌ها، ماشین‌های حالت و الگوهای تکرارشونده
- `academy-dotnet-backend`: ساختار Modular Monolith، Minimal API، RLS و الگوهای Result در ASP.NET Core
- `academy-flutter-app`: معماری Riverpod، Drift محلی برای آفلاین، پوسته‌های چندگانه و فارسی‌سازی
- `academy-postgres`: مدیریت اسکیما، RLS، ایندکس‌ها و امنیت دیتابیس
- `academy-offline-sync`: الگوهای Outbox و همگام‌سازی دیتابیس محلی با سرور
- `academy-iran-locale`: استانداردهای تاریخ شمسی، اعتبارسنجی کدملی، موبایل ایران، ریال/تومان و RTL
- `academy-code-review`: چک‌لیست بررسی کیفیت کد و انطباق با اصول معماری

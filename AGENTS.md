# AGENTS.md — Academy OS

قوانین حاکم بر هر Agent یا انسانی که در این ریپو کد می‌نویسد.

## قوانین شکست‌ناپذیر

1. **هیچ کوئری بدون `tenant_id`.** RLS فعال است؛ اگر تستی به‌خاطر RLS شکست خورد، RLS را دور نزن — کد را درست کن.
2. **پول = `numeric(18,0)` ریال.** هرگز `double`/`float`. در C# از `Money` value object استفاده کن.
3. **زمان = `timestamptz` UTC در DB.** تبدیل جلالی فقط در Presentation. `DateTime.Now` ممنوع — `IClock` تزریق کن.
4. **حذف فیزیکی ممنوع.** `deleted_at` + Audit.
5. **Ledgerها فقط-افزودنی‌اند.** `UPDATE` روی `account_ledger` و `session_credit_ledger` ممنوع؛ ورودی معکوس بزن.
6. **رویداد مالی فقط از `session.finalized`.** هیچ کد دیگری نباید اعتبار جلسه را کم کند.
7. **هیچ merge خودکار روی داده مالی در Sync.** تعارض را به انسان نشان بده.
8. **بدون Idempotency، هیچ POST مالی یا Sync پذیرفته نمی‌شود.**
9. **در Log هرگز: OTP، توکن، کد ملی، شماره کارت.**
10. **هر Feature جدید = آپدیت `BUILD-CHECKLIST.md` و `docs/` در همان PR.**
11. **ارتباط زنده تمام صفحات با API و سرور:** تمامی اطلاعات، فرم‌ها و صفحات مدیریتی و اجرایی سامانه (کاربران، اساتید، دوره‌ها، کلاس‌ها، مالی، CRM و...) باید به طور کامل و مستقیم به سرور و API ارسال و از آن دریافت شوند. تکیه به داده‌های درون‌حافظه‌ای (In-Memory Singletons) یا دیتابیس لوکال بدون ثبت در سرور ممنوع است. **تنها منطق آفلاین مجاز در سامانه، حضور و غیاب آفلاین مربیان (Offline Attendance)** است.

## سبک کد

**Backend (C#/.NET 10)**
- Modular Monolith، Vertical Slice، Selective CQRS. MediatR را همه‌جا نریز.
- خروجی عملیات: `Result<T>` نه Exception برای خطاهای دامنه. Exception فقط برای خطای واقعی.
- Minimal API endpoints per module. Validation با FluentValidation.
- EF Core: `AsNoTracking` برای خواندن، `IQueryable` از Repository بیرون نده.
- هر Domain Event از طریق Outbox منتشر می‌شود، نه فراخوانی مستقیم.

**Flutter**
- یک Codebase، چند Experience. مجوز با Capability، نه `if (isTeacher)`.
- State: Riverpod. هیچ منطق دامنه در Widget.
- شبکه فقط از طریق Repository. UI هرگز مستقیم Dio صدا نمی‌زند.
- آنلاین‌محور در تمام صفحات: کلیه تغییرات داده بلافاصله به API ارسال می‌شوند؛ تنها منطق ذخیره‌سازی آفلاین و Outbox اختصاص به «حضور و غیاب» دارد.
- l10n: `de`-style نداریم؛ `fa` منبع حقیقت است، `en` باید Parity داشته باشد. هیچ رشته hardcode.

**SQL**
- snake_case، تک‌واژه مفرد، `tenant_id` روی هر جدول Tenant-scoped.
- هر مهاجرت باید Reversible باشد یا Rollback مستند داشته باشد.

## تیم Agent پیشنهادی

| Agent | مسئولیت | Skillها |
|---|---|---|
| `domain-guardian` | نگهبان Invariantها و مدل دامنه؛ قبل از هر تغییر Schema/State machine مشورت شود | `academy-domain` |
| `backend-dev` | ماژول‌های .NET، API، EF، Outbox | `academy-dotnet-backend`, `academy-domain` |
| `flutter-dev` | اپ، UI، Drift، Sync | `academy-flutter-app`, `academy-offline-sync` |
| `db-architect` | Schema، مهاجرت، ایندکس، RLS، Performance | `academy-postgres`, `academy-domain` |
| `locale-specialist` | fa/en، جلالی، RTL، نرمال‌سازی فارسی | `academy-iran-locale` |
| `reviewer` | مرور PR بر اساس ۱۰ قانون بالا | `academy-code-review` |
| `qa` | تست‌های آفلاین، RLS، بار، امنیت | `academy-code-review`, `academy-offline-sync` |

## دستور کار پیش‌فرض هر Agent

```
1. docs/ مرتبط را بخوان (به‌خصوص 02-DOMAIN-MODEL و اسپک ماژول)
2. تسک مربوطه را در BUILD-CHECKLIST.md پیدا کن
3. اگر تسک با اسپک تناقض دارد → توقف، سؤال بپرس، حدس نزن
4. کد + تست بنویس
5. BUILD-CHECKLIST و docs را در همان PR آپدیت کن
```

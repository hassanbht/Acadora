# 09 — Security & Multi-tenancy

## Multi-tenancy: دفاع در عمق

MVP = **Shared DB + tenant_id + Row Level Security**. فقط EF Global Query Filter کافی نیست (یک `IgnoreQueryFilters()` یا Raw SQL و داده لو می‌رود).

```sql
ALTER TABLE student ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_isolation ON student
  USING (tenant_id = current_setting('app.tenant_id')::uuid);
```
- در `DbCommandInterceptor`: قبل از هر Command، `SET LOCAL app.tenant_id = ...`
- کاربر DB اپلیکیشن **نباید** `BYPASSRLS` داشته باشد.
- تست خودکار: برای هر جدول، تلاش خواندن با tenant دیگر → باید ۰ ردیف. (تسک در چک‌لیست)

## Tenant Resolution

ترتیب: JWT claim `tid` → Subdomain → Header. **هرگز از پارامتر Query.**
اگر کاربر به چند Tenant دسترسی دارد (مثلاً مدرس در دو آموزشگاه) → انتخاب صریح Tenant هنگام Login و درج در توکن.

## RBAC + Capability

نقش‌ها: `Owner, Manager, Finance, Reception, Teacher, Student, Guardian, OrgAdmin(P3)`
اما مجوزدهی در کد بر اساس **Capability** است نه نقش:
```
attendance.view | attendance.finalize | attendance.correct
finance.view | finance.collect | finance.refund | finance.discount
student.view | student.edit | student.delete
report.financial | payroll.manage | settings.manage
```
مجوزهای سطح رکورد: مدرس فقط کلاس‌های خودش، والد فقط فرزندان خودش، شعبه فقط شعبه خودش.

## Audit

هر Write روی `student, invoice, payment, attendance_record, enrollment, user_role, setting` باید:
```
audit_log(tenant_id, actor_user_id, entity, entity_id, action, before jsonb, after jsonb, ip, ua, at)
```
Append-only، بدون مجوز DELETE برای کاربر اپ.

## Auth

- OTP: ۶ رقمی، TTL ۲ دقیقه، حداکثر ۵ درخواست/ساعت/شماره، Lockout پس از ۵ کد اشتباه، بدون افشای وجود/عدم وجود شماره.
- JWT ۱۵ دقیقه + Refresh چرخشی با تشخیص Reuse (اگر Refresh قدیمی دوباره استفاده شد → ابطال کل Family).
- Rate limit سراسری و per-endpoint.

## Secrets و پیکربندی (Phase 0 — SEC-02)

هیچ Secret در ریپو نیست. مقادیر زیر فقط از متغیر محیطی / Secret Store / `dotnet user-secrets` (محلی) خوانده می‌شوند:

| کلید | متغیر محیطی | کاربرد |
|---|---|---|
| `ConnectionStrings:DefaultConnection` | `ConnectionStrings__DefaultConnection` | اتصال PostgreSQL |
| `Jwt:Key` (حداقل ۳۲ کاراکتر) | `Jwt__Key` | امضای Access token |
| `Jwt:Issuer` / `Jwt:Audience` | `Jwt__Issuer` / `Jwt__Audience` | اعتبارسنجی iss/aud توکن |
| `Storage:SigningSecret` | `Storage__SigningSecret` | امضای Presigned URL |
| `Security:QrSecret` | `Security__QrSecret` | کارت/QR پویای ورود |
| `Firebase:CredentialsPath` | `Firebase__CredentialsPath` یا `GOOGLE_APPLICATION_CREDENTIALS` | مسیر فایل Service Account (خارج از ریپو) |
| `PayPing:ApiKey`، `PaymentGateway:CallbackUrl` | `PayPing__ApiKey`، `PaymentGateway__CallbackUrl` | درگاه پرداخت؛ کلید و آدرس بازگشت هرگز از کلاینت پذیرفته نمی‌شوند |
| `Auth:PublicRegistration:Enabled` (پیش‌فرض `false`) | `Auth__PublicRegistration__Enabled` | ثبت‌نام عمومی؛ در صورت فعال بودن OTP و `X-Tenant-Id` الزامی است |

- خارج از `Development`/`Testing`/`RlsIntegrationTesting`، نبودِ هر Secret یا کوتاه‌تر بودن از ۳۲ کاراکتر → **Startup متوقف می‌شود** (`SecretsConfiguration`).
- درگاه Sandbox فقط در Development/Testing مجاز است.
- Seed داده نمایشی (حساب `admin`) فقط در Development/Testing؛ آموزشگاه واقعی فقط از `/api/v1/platform/tenants/onboard` با ورود OTP مالک.
- حساب‌هایی که خودکار ساخته می‌شوند رمز تصادفی غیرقابل‌حدس دارند (ورود با OTP یا بازنشانی توسط کارمند مجاز).
- مدیریت کاربران: فقط نقش‌هایی قابل اعطاست که فراخواننده همه دسترسی‌هایش را دارد؛ نقش/حساب مالک فقط توسط مالک؛ تغییر نقش/وضعیت خود ممنوع؛ غیرفعال‌سازی/تغییر رمز همه Refresh tokenها را باطل می‌کند.

## داده حساس

- کد ملی، شماره حساب، مدارک پزشکی → رمزنگاری در سطح ستون (`pgcrypto` یا Application-level AES-GCM با کلید در KMS/فایل محافظت‌شده).
- فایل‌ها: Presigned URL کوتاه‌مدت، هرگز URL عمومی، نام فایل تصادفی.
- در Log هیچ‌وقت: OTP، توکن، کد ملی، شماره کارت.

## GDPR-ish (چون احتمالاً بعداً به بازار غیرایرانی هم فکر می‌کنی)

- Soft delete + Job پاکسازی پس از دوره نگهداری
- Export کامل داده Tenant (JSON + فایل‌ها) با یک کلیک ← هم اعتمادساز، هم ضد قفل‌شدگی

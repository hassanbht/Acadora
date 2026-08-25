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

## داده حساس

- کد ملی، شماره حساب، مدارک پزشکی → رمزنگاری در سطح ستون (`pgcrypto` یا Application-level AES-GCM با کلید در KMS/فایل محافظت‌شده).
- فایل‌ها: Presigned URL کوتاه‌مدت، هرگز URL عمومی، نام فایل تصادفی.
- در Log هیچ‌وقت: OTP، توکن، کد ملی، شماره کارت.

## GDPR-ish (چون احتمالاً بعداً به بازار غیرایرانی هم فکر می‌کنی)

- Soft delete + Job پاکسازی پس از دوره نگهداری
- Export کامل داده Tenant (JSON + فایل‌ها) با یک کلیک ← هم اعتمادساز، هم ضد قفل‌شدگی

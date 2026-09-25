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

**پیاده‌سازی فعلی (Phase 1 — fail-closed، `TenantMiddleware`):**
- درخواست احراز هویت‌شده: tenant **فقط** از Claim امضاشده `tid`. توکن بدون `tid` → ۴۰۱ `auth.tenant_claim_missing`. اگر هدر `X-Tenant-Id` فرستاده شود و با `tid` برابر نباشد → ۴۰۳ `tenant.mismatch` (کلاینت نمی‌تواند با عوض کردن هدر به آموزشگاه دیگری برود).
- درخواست ناشناس (ارسال OTP، ثبت‌نام در صورت فعال بودن، فرم‌های عمومی): `X-Tenant-Id` فقط «آموزشگاه مقصد» را مشخص می‌کند و هیچ داده محافظت‌شده‌ای را باز نمی‌کند (endpointهای محافظت‌شده بدون توکن ۴۰۱ می‌دهند).
- EF Global Query Filter: `IsSystemContext || x.TenantId == ctx.TenantId`. **TenantId خالی دیگر به معنای «همه tenantها» نیست** — نتیجه صفر ردیف است. دور زدن فیلتر فقط با `TenantContext.IsSystemContext = true` صریح: BackgroundServiceها (Outbox، یادآوری‌ها)، Migrate/Seed هنگام Startup، و در تست‌ها فقط scopeهای خارج از درخواست HTTP.
- استعلام‌های عمومی بین‌tenant (تصدیق گواهی با کد، ویترین/نمایشگاه با slug، فرم لندینگ با شناسه صفحه، شمارش Outbox در health) `IgnoreQueryFilters()` صریح دارند و tenant را از خود رکورد/slug می‌گیرند.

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

## Identity & Access Scope (Phase 1)

> «احراز هویت = چه کسی هستی؟ مجوز (Capability) = چه کاری مجازی؟ دامنه (Scope) = روی کدام داده؟» — هر سه باید با هم برقرار باشند.

### مدل هویت
```
AppUser (sub/uid) ──PersonId──► Person (Type: Student | Guardian | Teacher | Staff)
   │                                 ├─ StudentProfile / TeacherProfile / StaffProfile
   └─ AssignedBranchIds ∪ StaffProfile.AssignedBranchIds ──► Branch
Guardian Person ──GuardianStudentLink (HasEducationalAccess, HasFinancialAccess, CanPickup, …)──► Student Person
Teacher Person ──ClassGroup.TeacherPersonId / AssistantTeacherPersonId / ClassSession.SubstituteTeacherPersonId──► Class/Session
Student Person ──Enrollment──► ClassGroup (BranchId)
```
- Claimهای توکن: `sub`/`uid`، `tid`، `pid` (PersonId)، `branch` (هر شعبه تخصیص‌یافته)، `role`، `perm`. Claimهای `pid`/`branch` فقط اطلاعاتی‌اند؛ سرور در هر درخواست کاربر را از دیتابیس می‌خواند (`AccessScopeMiddleware`): کاربر حذف‌شده/غیرفعال یا متعلق به tenant دیگر → ۴۰۱ `auth.session_invalid` **فوراً** (نه پس از انقضای ۸ ساعته توکن)؛ PersonId و شعبه‌ها از دیتابیس؛ شعبه فقط اگر واقعاً در همان tenant وجود داشته باشد.
- **هویت فراخواننده هرگز از بدنه درخواست نیست.** `personId`/`studentId`/`guardianId`/`StaffPersonId`/`AssessedByTeacherPersonId` در بدنه فقط «منبع هدف» است و با دامنه سنجیده می‌شود؛ بازبین/تأییدکننده از `ResolveCallerPersonIdAsync` (توکن) تعیین می‌شود.

### IAccessScope (`src/backend/Acadora.Api/Security/AccessScope.cs`)
یک سرویس Scoped که برای هر درخواست احراز هویت‌شده ساخته می‌شود: `UserId, TenantId, PersonId, PersonType, BranchIds, Kind, Warnings` و پرس‌وجوهای قابل ترکیب `StudentIds(db, need)`, `ClassGroupIds(db)`, `SessionIds(db)`, `EnrollmentIds(db)` (خروجی `null` = بدون محدودیت در همان tenant) و `CanAccessStudent/Class/Session/Invoice/EnrollmentAsync`.

**تعیین نوع دامنه (`AccessScope.Decide`) — به ترتیب اولویت:**
| # | شرط | دامنه |
|---|---|---|
| 1 | `Person.Type == Student` | **Student** — فقط خود (مستقل از هر مجوزی که نقش داشته باشد) |
| 2 | `Person.Type == Guardian` | **Guardian** — فقط فرزندان پیوندشده، طبق پرچم هر پیوند |
| 3 | مالک (`*`) یا `scope.all_branches` | **AcademyWide** — کل tenant |
| 4 | هر مجوز کارمندی (students.read/create/update، finance.*، classes.manage، users.*، crm.*، reports.* …) | **Branch** — فقط شعبه‌های صریحاً تخصیص‌یافته؛ بدون تخصیص = هیچ داده شعبه‌ای (fail-closed) + هشدار `scope.branch_assignment_required` |
| 5 | Person مدرس یا دارای TeacherProfile | **Teacher** — کلاس‌های خودش (مدرس/کمک‌مدرس)، جلسات آن‌ها و جلسات جایگزینی خودش، هنرجویان با ثبت‌نام فعال در آن کلاس‌ها |
| 6 | غیره | **None** |

**مجوز ≠ دامنه:** `attendance.read` برای مدرس یعنی «حضور جلسات خودش»؛ `students.read` برای کارمند شعبه یعنی «هنرجویان شعبه‌اش». یک حساب خانواده (هنرجو/ولی) هرگز نمی‌تواند دامنه کل آموزشگاه بگیرد.

**مجوز جدید:** `scope.all_branches` — فقط «روی کدام داده» را گسترش می‌دهد. پیش‌فرض: AcademyManager و Accountant (مالک با `*`). BranchManager و Receptionist فقط شعبه‌های تخصیص‌یافته.

**عضویت هنرجو در شعبه:** هنرجو ستون شعبه ندارد؛ عضویت = ثبت‌نام در کلاسی از آن شعبه. هنرجوی بدون هیچ ثبت‌نام («ورودی تازه») برای کارمندان شعبه قابل مشاهده است تا بتوانند ثبت‌نامش کنند (محدودیت مستند تا فاز Registration).

### نقش‌های پیش‌فرض (پس از Phase 1)
- Student: فقط `courses.read`, `finance.pay_online` (بدون classes/sessions/attendance/finance.read کل آموزشگاه).
- Guardian: فقط `finance.pay_online` (بدون students/attendance/finance.read کل آموزشگاه).
- داده خانواده فقط از `/api/v1/me/*` و endpointهای والد که با دامنه فیلتر می‌شوند.
- مهاجرت داده‌ای `Phase1AccessScopeRoles` نقش‌های سیستمی tenantهای موجود را همسان می‌کند (در tenant تک‌شعبه، BranchManager/Receptionist بدون تخصیص به همان شعبه وصل می‌شوند؛ در چندشعبه‌ای حدس زده نمی‌شود).

### endpointهای `/api/v1/me`
| مسیر | خروجی |
|---|---|
| `GET /me` | userId, tenantId, personId, personType, fullName, roles, permissions, dataScope, branchIds, warnings |
| `GET /me/student`، `/me/student/enrollments`، `/sessions?fromUtc&toUtc`، `/attendance`، `/invoices`، `/invoices/{id}` | فقط داده خود هنرجو (بدون InternalNotes/کد ملی) |
| `GET /me/guardian` | ولی + فرزندان پیوندشده با پرچم‌های هر پیوند |
| `GET /me/guardian/children/{studentId}`، `/enrollments`، `/sessions`، `/attendance` (نیاز به HasEducationalAccess)، `/invoices` (نیاز به HasFinancialAccess)؛ `GET /me/guardian/invoices`، `/invoices/{id}` | فقط فرزند پیوندشده؛ غیر آن ۴۰۴ |
| `GET /me/teacher`، `/me/teacher/classes`، `/me/teacher/sessions`، `/me/teacher/classes/{classId}/students` | پروفایل و داده عملیاتی مدرس؛ روستر فقط نام/عکس (بدون تلفن/کد ملی/مالی) |
| `GET /api/v1/admin/identity-review` (users.manage) | حساب‌هایی که به‌طور امن قابل دامنه‌گذاری نیستند: بدون Person، بدون نقش، نقش شعبه‌ای بدون تخصیص شعبه |

هیچ‌کدام userId/personId/studentId «خودِ» فراخواننده را از کلاینت نمی‌گیرند.

### اعمال دامنه روی endpointهای موجود
- **فیلترهای قابل استفاده مجدد** (`ScopeEndpointFilters`): `RequireStudentScope`, `RequireClassScope`, `RequireSessionScope`, `RequireInvoiceScope`, `RequireEnrollmentScope`, `RequireAssignmentScope`, `RequireReportCardScope`, `RequireBranchScope`, `RequireStudentScopeFromBody<TDto>` و `RequireAcademyWideScope` — شناسه را از route (یا query) می‌خوانند و خارج از دامنه → **۴۰۴** (همان پاسخ رکورد ناموجود؛ وجود داده دیگران افشا نمی‌شود). نبودِ Capability همچنان **۴۰۳** است.
- **فهرست‌ها/جستجو/dropdown:** همان پرس‌وجوی دامنه روی فهرست (students, guardians, teachers, classes, enrollments, invoices, installments, certificates, safety alerts, forms requests, leave requests, contracts, assignments, report cards, today sessions, weekly schedule, duplicate-check). فیلترهای کلاینت (`studentPersonId`, `teacherId`, `branchId`, `classGroupId`) فقط **داخل** دامنه اعمال می‌شوند و هرگز آن را گسترش نمی‌دهند.
- **Cache:** کلید cache در سطح tenant است؛ برای دامنه محدود یا cache استفاده نمی‌شود یا نتیجه cache‌شده پس از خواندن با دامنه فیلتر می‌شود.
- **داشبورد/گزارش:** `admin/operations/dashboard-summary` با دامنه شمرده می‌شود؛ تجمیع‌های سطح آموزشگاه که هنوز شعبه‌محور نیستند (analytics، advanced analytics، custom reports، cashflow، payroll periods، multi-branch/clearing، AI copilot) با `RequireAcademyWideScope` برای کارمند شعبه‌ای ۴۰۳ `scope.academy_wide_required` می‌دهند (fail-closed). خروجی Excel/CSV واقعی در API وجود ندارد (custom report builder هنوز placeholder است) و همان قاعده را دارد.
- **نوشتن:** ایجاد/ویرایش/حذف/تأیید/نهایی‌سازی روی منبع خارج از دامنه → ۴۰۴ (جلسه مدرس دیگر، فاکتور خانواده دیگر، کلاس شعبه دیگر، کارنامه/تکلیف کلاس دیگر، درخواست برای کودک پیوندنشده، بازبینی درخواست مرخصی خود ممنوع).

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

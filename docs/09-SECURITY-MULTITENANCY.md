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
- **داشبورد/گزارش:** `admin/operations/dashboard-summary` با دامنه شمرده می‌شود؛ تجمیع‌های سطح آموزشگاه که هنوز شعبه‌محور نیستند (analytics، advanced analytics، custom reports، cashflow، payroll periods، multi-branch/clearing، AI copilot) با `RequireAcademyWideScope` برای کارمند شعبه‌ای ۴۰۳ `scope.academy_wide_required` می‌دهند (fail-closed). خروجی Excel/CSV واقعی در API وجود ندارد (custom report builder هنوز placeholder است) و همان قاعده را دارد. **(Phase 2: بخش بزرگی از این تجمیع‌ها اکنون شعبه‌محور است — پایین‌تر.)**
- **نوشتن:** ایجاد/ویرایش/حذف/تأیید/نهایی‌سازی روی منبع خارج از دامنه → ۴۰۴ (جلسه مدرس دیگر، فاکتور خانواده دیگر، کلاس شعبه دیگر، کارنامه/تکلیف کلاس دیگر، درخواست برای کودک پیوندنشده، بازبینی درخواست مرخصی خود ممنوع).

## Complete Data Scope & Access Hardening (Phase 2)

> منبع: `Document/Acadora — Phase 2_ Complete Data Scope, Branch Isolation & Access Hardening.md`. سازوکار Phase 1 (`IAccessScope`) گسترش یافت؛ هیچ پیاده‌سازی دومی ساخته نشد. سه لایه جدا می‌مانند: **هویت** (چه کسی؟) ← **مجوز** (چه کاری؟) ← **دامنه داده** (کدام رکورد؟) + RLS فقط دفاع در عمق.

### P0 — مالکیت فایل (`stored_file` + `Api/Security/FileAccessPolicy.cs`)
- هر فایل آپلودشده یک ردیف مالکیت دارد: tenant، `OwnerPersonId` (هنرجو/ولی/مدرس/کارمند)، `ClassGroupId`، `BranchId`، `Visibility` (`Private` | `StaffOnly` | `Academy`)، آپلودکننده (از توکن) و soft-delete. نام فایل ذخیره‌سازی یا امضای presigned هرگز مجوز نیست.
- **خواندن** (download، preview با `inline=true`، metadata، presigned download): آپلودکننده؛ `Academy` = همه کاربران tenant؛ فایل هنرجو ← خود هنرجو، ولی با پرچم پیوند (دسته‌های مالی `receipts/invoices/payments/finance` ← `HasFinancialAccess`، بقیه ← `HasEducationalAccess`)، مدرس فقط برای «مصنوعات آموزشی» (`assignments/homework/submissions/portfolio/artworks/class-materials`) هنرجوی ثبت‌نامی کلاس خودش (نه مدارک هویتی/پزشکی)، کارمند در دامنه شعبه/آموزشگاه؛ `StaffOnly` از هنرجو/ولی/مدرس پنهان است؛ فایل کلاس ← دامنه کلاس؛ فایل شعبه ← کارمند همان شعبه؛ بدون مالک/کلاس/شعبه ← فقط دامنه کل آموزشگاه. خارج از دامنه، ناموجود، حذف‌شده یا tenant دیگر ← همیشه **۴۰۴** یکسان.
- **آپلود:** `ownerPersonId/classGroupId/branchId/visibility` فقط «درخواست»اند و با دامنه سنجیده می‌شوند؛ حساب خانواده فقط فایل `Private` برای خود یا فرزند پیوندشده؛ `StaffOnly` فقط کارمند.
- **حذف:** فقط آپلودکننده (پس‌گرفتن فایل خود) یا کارمند دارای `files.manage` که دامنه‌اش فایل را پوشش می‌دهد؛ بدون `files.manage` برای فایل دیگران ← ۴۰۳ مستقل از وجود فایل (قرارداد SEC-12). حذف = **soft delete** ردیف (`DeletedAtUtc`, `DeletedByUserId`) + Audit خودکار؛ blob حذف نمی‌شود. endpoint «جایگزینی/replace» در API وجود ندارد.
- **فایل‌های قدیمی (پیش از Phase 2):** ردیف مالکیت ندارند ← فقط کارمند کل‌آموزشگاهی با `files.manage` باز می‌کند و همان لحظه ردیف `StaffOnly` ثبت می‌شود. انتساب مالک برای فایل‌های قدیمی دستی است.
- **مدارک اشخاص** (`/api/v1/documents`): اکنون واقعاً ذخیره می‌شوند و باید به فایل آپلودشده **همان شخص** اشاره کنند؛ `GET /documents/person/{personId}`، `GET /documents/{id}`؛ تأیید/رد توسط کارمند در دامنه، بازبین از توکن (قبلاً روی سند ساختگی عمل می‌کرد).

### P1 — حضور و غیاب آفلاین (`AttendanceWriteGuard` + `OfflineAttendanceCommandHandler`)
- پیش از Phase 2 هر دستور `/sync/commands` (جز finalize) بدون نوشتن هیچ داده‌ای «Applied» پاسخ می‌گرفت، شناسه دستورات Flutter (`att-<millis>`) GUID نبود و درخواست کامل رد می‌شد، و مسیرهای REST فلاتر (`/academic/sessions/{id}/attendance|confirm`) روی سرور وجود نداشت — یعنی حضور و غیاب اپ مدرس هرگز به سرور نمی‌رسید.
- اکنون REST (`mark`, `quick-mark-all`, `confirm`) و Sync از یک دروازه عبور می‌کنند: جلسه باید در `IAccessScope.SessionIds` باشد (مدرس کلاس/دستیار/جایگزین؛ کارمند شعبه) — مدرس از توکن، نه از کلاینت؛ جلسه لغوشده ← رد؛ جلسه نهایی‌شده ← رد در REST (۴۰۹) / `Conflict` در Sync (اصلاح فقط از endpoint `correction` با `attendance.correct`)؛ هر هنرجو باید ثبت‌نام معتبر برای **همان جلسه** داشته باشد: همان کلاس، ثبت‌نام قبل از پایان جلسه، وضعیت PendingPayment/Confirmed/Completed یا Dropped/Transferred پس از شروع جلسه، یا درخواست جبرانی تأییدشده برای همین جلسه. «عضو آموزشگاه بودن» کافی نیست. تأییدکننده جلسه = مدرس احراز هویت‌شده (`TeacherPersonId` بدنه نادیده گرفته می‌شود).
- **Idempotency:** همان `sync_command_log` (کلید سراسری `CommandId`). تکرار در همان batch ← یک‌بار؛ ارسال دوباره ← `Duplicate` (فقط اگر بار اول Applied بوده؛ دستور رد/تعارض‌شده وضعیت اصلی‌اش را برمی‌گرداند، نه «Duplicate» که اپ آن را همگام‌شده تلقی می‌کرد)؛ همان شناسه از کاربر/tenant دیگر ← `Rejected` بدون افشای نتیجه؛ ثبت حضور و ردیف log در یک `SaveChanges` (اتمی)؛ مسابقه دو درخواست هم‌زمان ← `Duplicate`.
- **سیاست تعارض:** از `07-OFFLINE-SYNC-SPEC.md`: تکراری ← duplicate؛ نهایی‌شده ← conflict («اولین نهایی‌سازی برنده»)؛ لغو ← rejected. حالت «آفلاین حاضر ↔ آنلاین غایب توسط کاربر دیگر روی جلسه نهایی‌نشده» در اسپک تعریف نشده بود ← طبق قاعده «هرگز Silent Merge؛ به انسان نشان بده» به‌صورت `Conflict` با وضعیت سرور برمی‌گردد و چیزی نوشته نمی‌شود. **این یک تصمیم دامنه‌ای باز است** (07 → «تصمیم دامنه‌ای باز»).
- `attendance.finalize` آفلاین جعل نمی‌شود: پس از بررسی لغو/نهایی بودن ← `Rejected` با `sync.finalize_online_only` (کسر اعتبار لجر فقط از مسیر آنلاین finalize — قانون ۶). نوع دستور ناشناخته ← `Rejected` (قبلاً Applied).
- **Pull:** فید تغییرات برای مدرس/کارمند شعبه فقط رکوردهای جلسات دامنه خودش (قبلاً کل tenant).

### P2 — داشبورد و تحلیل شعبه‌ای (بدون فیلتر در Flutter)
- فیلتر `RequireAggregateScope`: دامنه کل آموزشگاه یا شعبه (با حداقل یک شعبه تخصیص‌یافته)؛ مدرس/خانواده/بدون دامنه ← ۴۰۳.
- `AggregateStudentIds` (در `AccessScope`): برای شعبه، هنرجو فقط وقتی در تجمیع شعبه حساب می‌شود که **همه** ثبت‌نام‌های لغونشده‌اش در شعبه‌های مجاز باشد (یا بدون ثبت‌نام، شعبه خانگی مجاز باشد). فاکتور ستون شعبه/ثبت‌نام ندارد؛ این قاعده «انحصاری» تضمین می‌کند که پول شعبه B در جمع شعبه A نیاید (هنرجوی چندشعبه‌ای از جمع شعبه‌ها کنار می‌ماند — کم‌شماری به‌جای نشت).

| گزارش | Owner / Academy Manager | Branch Manager / Receptionist / Branch Accountant | Teacher |
|---|---|---|---|
| `analytics/kpis`, `executive-summary`, `manager-digest` (`reports.finance`) | کل آموزشگاه | فاکتور/هنرجوی انحصاری شعبه، حضور جلسات شعبه، هزینه `Expense.BranchId` شعبه؛ حق‌التدریس (بدون شعبه روی فیش) حذف و `teacherPayoutsIncluded=false` | ۴۰۳ |
| `admin/operations/dashboard-summary` | کل | جلسات امروز/حاضر/غایب شعبه، معوقات انحصاری، کلاس‌های نزدیک ظرفیت شعبه (قبلاً اعداد ثابت ۶/۴۲/۳/۲) | ۴۰۳ |
| `finance/cashflow-summary` | کل | پرداختی فاکتورهای انحصاری + هزینه شعبه | ۴۰۳ |
| `analytics/profitability/courses`, `course-performance/{id}` | کل | کلاس‌ها/ثبت‌نام‌های شعبه (انتساب دقیق: ثبت‌نام ← کلاس ← شعبه) | ۴۰۳ |
| `analytics/room-utilization` | کل | اتاق‌های `Room.BranchId` شعبه | ۴۰۳ |
| `analytics/teacher-performance[/{id}]` | کل (+حقوق/بازخورد) | مدرسین تخصیص‌یافته یا مدرس کلاس شعبه، فقط کلاس‌های شعبه؛ حقوق و بازخورد خصوصی حذف؛ `branchId` فقط محدودکننده | فقط `/{خودش}` (در صورت داشتن `reports.view`) |
| `analytics/churn-risk-alerts`, `nps-summary`, `feedback/nps-report` | کل | هنرجویان دامنه شعبه (`nps-report` قبلاً هیچ دامنه‌ای نداشت) | ۴۰۳ |
| `analytics/churn-risk/assess` | محاسبه خالص روی بدنه درخواست؛ داده tenant نمی‌خواند | همان | — |
| advanced analytics، custom report builder، payroll periods، clearing، multi-branch، AI copilot، `tenants/export`، گزارش سازمانی B2B | کل | ۴۰۳ `scope.academy_wide_required` (منطقاً سطح آموزشگاه/بدون انتساب شعبه) | ۴۰۳ |

- نقش پیش‌فرض BranchManager مجوز `reports.finance` (فقط روی شعبه‌های خودش) گرفت (مهاجرت Phase 2).

### P3 — هنرجوی بدون شعبه
- مدل دامنه ستون شعبه برای هنرجو نداشت؛ «دیده‌شدن هنرجوی بدون ثبت‌نام برای همه شعبه‌ها» (Phase 1) حذف شد. ستون صریح `student_profile.HomeBranchId` (nullable) اضافه شد و فقط از مسیر مجاز تنظیم می‌شود.
- دامنه شعبه برای هنرجو = ثبت‌نام در کلاس شعبه **یا** شعبه خانگی. هنرجوی بدون هر دو «بدون شعبه» است و در فهرست/جستجو/جزئیات عادی شعبه دیده نمی‌شود.
- جریان کمینه: `GET /api/v1/people/students/unassigned` (کارمند با `students.update`؛ فقط نام، ۴ رقم آخر موبایل، تاریخ) ← `POST /api/v1/people/students/{id}/assign-branch {branchId}` (شعبه در دامنه؛ کارمند شعبه فقط هنرجوی بدون شعبه؛ Audit خودکار روی `StudentProfile`) ← ثبت‌نام. ایجاد هنرجو توسط کارمند تک‌شعبه‌ای ← شعبه خانگی خودکار؛ یا `?branchId=` (در دامنه). هنرجو/ولی/مدرس ← ۴۰۳.

### P4 — آزمون تعیین سطح
- `GET /api/v1/academic/placements[/{id}]`: هنرجو خودش، ولی با `HasEducationalAccess`، مدرس فقط آزمون‌هایی که ارزیاب آن است، کارمند در دامنه شعبه. ایجاد: هنرجو در دامنه + ارزیاب باید مدرس tenant باشد. تکمیل: ارزیاب همان آزمون یا کارمند دارای `students.update` در دامنه؛ لغو: فقط کارمند در دامنه. `/api/v1/placement/tests|submit` placeholder است (هیچ داده‌ای نمی‌خواند/ذخیره نمی‌کند).

### P5 — تمدید (CRM Renewal)
- `renewals/upcoming` و `renewals/due-for-outreach` فقط ثبت‌نام‌های کلاس‌های دامنه؛ `GET renewals/offers` (کارمند با `crm.leads.read` در دامنه کلاس؛ هنرجو خودش؛ ولی با `HasFinancialAccess`)؛ ایجاد پیشنهاد: هنرجو و کلاس در دامنه؛ پذیرش/رد: هنرجو، ولی مالی یا کارمند با `crm.leads.manage` در دامنه (قبلاً هر کاربر واردشده هر پیشنهادی را می‌پذیرفت).

### P6 — خروجی/گزارش
- فهرست موجود: `tenants/export` (placeholder، کل آموزشگاه)، `reports/custom/generate` (placeholder، کل آموزشگاه)، گزارش سازمانی B2B (کل آموزشگاه)، کارنامه‌ها و رسیدها (دامنه هنرجو/فاکتور)، دانلود فایل (`FileAccessPolicy`). موتور Excel/CSV ساخته نشد.
- جلوگیری از دور زدن در آینده: هر فیلتر `Require*Scope` یک `DataScopeMetadata` روی endpoint می‌گذارد (`DeclaresDataScope(...)` برای بررسی داخل handler)؛ تست `EveryExportReportOrDownloadRoute_DeclaresADataScope` هر مسیر احراز هویت‌شده شامل export/report/download/receipt/csv/xlsx/pdf بدون دامنه اعلام‌شده را رد می‌کند.

### P7 — ایزوله‌سازی پایگاه داده (RLS، دفاع در عمق)
- سیاست (`DatabaseIsolation.PolicySql`، روی هر جدول دارای `"TenantId"`): `"TenantId" = NULLIF(current_setting('app.tenant_id', true), '')::uuid OR current_setting('app.system_context', true) = 'on'` — tenant خالی/ناموجود ← هیچ ردیف (قبلاً `''::uuid` خطا می‌داد).
- `PostgresTenantCommandInterceptor`: هر بار باز شدن اتصال هر دو تنظیم را با `set_config` پارامتری می‌نویسد (Npgsql اتصال pool را با `DISCARD ALL` reset می‌کند و cache قبلی «قبلاً تنظیم شده» می‌توانست SET را جا بیندازد)، tenant خالی را `''` می‌نویسد، و `system_context='on'` فقط برای `IsSystemContext` (BackgroundServiceها، Startup) یا endpointهای ناشناس بازبینی‌شده با `AllowCrossTenantLookup()` (login، OTP، register، refresh، onboarding، تأیید گواهی عمومی، showcase عمومی، landing lead، callback درگاه، health). این پرچم فقط روی RLS اثر دارد؛ Query Filterهای EF تغییر نمی‌کنند.
- **نقش DB:** API باید با نقش `NOSUPERUSER NOBYPASSRLS` وصل شود. docker-compose: نقش `acadora_app` (`db/init/02-app-role.sh`، رمز `APP_DB_PASSWORD`) در `DefaultConnection`؛ مهاجرت، سیاست‌ها و GRANTها با مالک از `ConnectionStrings:MigrationConnection`؛ `Database:RequireRlsEnforcedRole=true` ← اگر نقش API سوپریوزر/BYPASSRLS باشد برنامه **اجرا نمی‌شود**. `/healthz/ready` فیلد `dbRoleBypassesRls` را گزارش می‌دهد. توسعه محلی بدون `MigrationConnection` مثل قبل روی یک اتصال کار می‌کند (هشدار در لاگ). **فاز ۷:** کانتینر API دیگر رمز مالک را ندارد؛ مهاجرت، سیاست‌ها و GRANTها فقط در گام صریح `docker compose --profile migrate run --rm acadora-migrate` (با `MigrationConnection`) اجرا می‌شوند و API بیرون از Development با migration معوق بالا نمی‌آید.
- **Volume موجود:** اسکریپت init فقط روی volume تازه اجرا می‌شود؛ یک‌بار با مالک اجرا کنید: `CREATE ROLE acadora_app LOGIN NOSUPERUSER NOBYPASSRLS PASSWORD '...'; GRANT CONNECT ON DATABASE acadora_production TO acadora_app; GRANT USAGE ON SCHEMA public TO acadora_app;` سپس API با `MigrationConnection` بالا بیاید (GRANT جداول را خودش انجام می‌دهد).
- RLS جایگزین مجوز برنامه نیست: `IAccessScope` و Capabilityها بدون تغییر لایه اصلی‌اند. RLS در این فاز یک مورد واقعی را هم گرفت: `access/scan-user` کاربر را در همه tenantها جستجو می‌کرد (predicate tenant در کد هم اضافه شد).
- محدودیت: RLS فقط tenant را ایزوله می‌کند (نه شعبه/شخص) — شعبه و شخص فقط در لایه برنامه‌اند.

### کارها و وضعیت پس‌زمینه
- BackgroundServiceها: `OutboxProcessorBackgroundService` و `ScheduledReminderBackgroundService` — هر دو صریحاً `IsSystemContext = true` (عملیات سیستمی سراسری). job پس‌زمینه دیگری (تمدید/حقوق/پاک‌سازی/گزارش) وجود ندارد.
- **Flutter (تعویض کاربر، §29–§30):** دستورات Outbox شناسه GUID و برچسب مالک دارند و فقط وقتی مالکشان وارد است ارسال می‌شوند (هرگز با توکن کاربر دیگر)؛ دستورات قدیمی غیرGUID با پیام «دوباره ثبت کنید» failed می‌شوند؛ کش‌های کاربر (جلسات امروز، پیش‌نویس حضور، cursor همگام‌سازی) هنگام ورود (رمز، OTP، ثبت‌نام)، خروج و ۴۰۱ نهایی پاک می‌شوند؛ ثبت حضور و تأیید جلسه اکنون از `/sync/commands` (تنها مسیر idempotent) می‌رود.

### کارایی (§31) — اندازه‌گیری‌شده روی PostgreSQL 16 واقعی با نقش محدود و RLS فعال (`Phase2ScopePerformanceTests`)
| درخواست | پرس‌وجوی EF در هر درخواست | میانگین زمان |
|---|---|---|
| `GET /api/v1/me` | ۵ (پیش از بهینه‌سازی ۶) | ~۱۲ ms |
| `GET /api/v1/people/students` | ~۴.۴ (پیش ۵.۴) | ~۱۵ ms |
| `GET /api/v1/academic/classes` | ۵ (پیش ۶) | ~۳۲ ms |

به‌علاوه یک `set_config` به ازای هر باز شدن اتصال. `AccessScopeMiddleware` نوع شخص و وجود پروفایل مدرس را در یک رفت‌وبرگشت می‌خواند (یک پرس‌وجو کمتر در هر درخواست احراز هویت‌شده). هیچ اطلاعات مجوزی بین درخواست‌ها cache نمی‌شود (تغییر نقش/شعبه/غیرفعال‌سازی از درخواست بعدی اعمال می‌شود؛ مجوزهای Capability همچنان از توکن‌اند تا refresh).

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
| `Sms:Medianasms:ApiKey` | `Sms__Medianasms__ApiKey` | کلید دسترسی پیامک Mediana (فقط در هدر؛ هرگز در لاگ) |

- خارج از `Development`/`Testing`/`RlsIntegrationTesting`، نبودِ هر Secret یا کوتاه‌تر بودن از ۳۲ کاراکتر → **Startup متوقف می‌شود** (`SecretsConfiguration`).
- درگاه Sandbox فقط در Development/Testing مجاز است.
- Seed داده نمایشی (حساب `admin`) فقط در Development/Testing؛ آموزشگاه واقعی فقط از `/api/v1/platform/tenants/onboard` با ورود OTP مالک.
- حساب‌های **هنرجو/ولی** که پذیرش می‌سازد (ثبت‌نام، فرم هنرجو/ولی) به تصمیم محصول با رمز اولیهٔ آموزشگاه (`Auth:FamilyLogin:InitialPassword`، پیش‌فرض `123456`) ساخته می‌شوند؛ نام کاربری موبایل خودِ شخص یا کد ملی. جبران: `mustChangePassword` در پاسخ ورود و اجبار تغییر در اپ، رد بازگشت به رمز اولیه، سقف سراسری تلاش ناموفق با رمز اولیه (۳۰/۵ دقیقه)، جست‌وجوی حساب فقط در آموزشگاهِ `tenantSlug` اپ. سایر حساب‌های خودکار (کارکنان/مدرس) همچنان رمز تصادفی غیرقابل‌حدس دارند.
- مدیریت کاربران: فقط نقش‌هایی قابل اعطاست که فراخواننده همه دسترسی‌هایش را دارد؛ نقش/حساب مالک فقط توسط مالک؛ تغییر نقش/وضعیت خود ممنوع؛ غیرفعال‌سازی/تغییر رمز همه Refresh tokenها را باطل می‌کند.

## داده حساس

- کد ملی، شماره حساب، مدارک پزشکی → رمزنگاری در سطح ستون (`pgcrypto` یا Application-level AES-GCM با کلید در KMS/فایل محافظت‌شده).
- فایل‌ها: Presigned URL کوتاه‌مدت، هرگز URL عمومی، نام فایل تصادفی.
- در Log هیچ‌وقت: OTP، توکن، کد ملی، شماره کارت.

## GDPR-ish (چون احتمالاً بعداً به بازار غیرایرانی هم فکر می‌کنی)

- Soft delete + Job پاکسازی پس از دوره نگهداری
- Export کامل داده Tenant (JSON + فایل‌ها) با یک کلیک ← هم اعتمادساز، هم ضد قفل‌شدگی

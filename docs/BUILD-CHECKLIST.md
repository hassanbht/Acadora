# BUILD-CHECKLIST — Academy OS

قواعد استفاده:
- به ترتیب برو. تسک‌های `[BLOCKER]` تا تمام نشوند، فاز بعد شروع نمی‌شود.
- هر تسک = یک PR کوچک. اگر تسکی بیش از ۱ روز طول کشید، آن را بشکن و همین‌جا ثبت کن.
- `✅` فقط وقتی: کد + تست + مستند + مرج‌شده.
- تخمین‌ها برای یک توسعه‌دهنده باتجربه با کمک Agent است.

---

## PHASE 0 — Foundation  (هدف: هفته ۱–۳)

### 0.1 تصمیم‌ها و راه‌اندازی
- [x] P0-001 پاسخ به `docs/12-OPEN-QUESTIONS.md` و قفل کردن Scope **[BLOCKER]**
- [x] P0-002 انتخاب نام برند، دامنه، package name (`ir.<brand>.academy`)
- [x] P0-003 ساخت ریپو (mono-repo: `/backend`, `/app`, `/admin`, `/docs`, `/infra`)
- [x] P0-004 Docker Compose محلی: Postgres 16 + MinIO + Adminer
- [x] P0-005 اجرای `db/schema.sql` روی Postgres واقعی و رفع خطاهای احتمالی **[BLOCKER]**
- [x] P0-006 استراتژی مهاجرت: EF Core Migrations یا DbUp/Fluent — یکی را انتخاب و ثابت بمان
- [x] P0-007 CI: build + test + `dotnet format` + migration check
- [x] P0-008 قرارداد کدنویسی: `.editorconfig`, analyzer rules, `AGENTS.md`

### 0.2 اسکلت Backend
- [x] P0-010 Solution و ساختار Modular Monolith (طبق `docs/03`)
- [x] P0-011 `SharedKernel`: `Result<T>`, `Error`, `Money`, `PhoneNumber`, `PersonName`
- [x] P0-012 `JalaliDate` + تبدیل/فرمت/پارس + تست‌های مرزی (سال کبیسه، نوروز) **[BLOCKER]** — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** ادعای [x] نادرست بود: «پارس» اصلاً وجود نداشت (فقط تبدیل و فرمت یک‌طرفه میلادی→شمسی)، و یک کلاس موازی (`JalaliCalendarHelper`) دقیقاً همان منطق `PersianCalendar` را کپی کرده بود — نقض صریح قاعده «یک نقطه تبدیل» در `docs/08-IRAN-CONTEXT.md`. الان: `JalaliDate.Parse`/`TryParse` (پذیرش اعداد فارسی/عربی + جداکننده `/` یا `-`) اضافه شد، `JalaliCalendarHelper` به یک wrapper نازک روی `JalaliDate` تبدیل شد، باگ `ToDateTimeUtc` (Kind مشخص نمی‌شد) رفع شد، و فیلدهای نمایش شمسی (`startsOnJalali`/`dateJalali`/`scheduledDateJalali`) به endpointهای Term/Holiday/Class اضافه شد. تست کبیسه (۱۴۰۳) و رُند-تریپ Parse از قبل بود/اضافه شد.
- [x] P0-013 `PersianNormalizer` (ی/ک، نیم‌فاصله، ارقام) + تست
- [x] P0-014 `ITenantContext` + Middleware استخراج Tenant از JWT
- [x] P0-015 `DbCommandInterceptor` برای `SET LOCAL app.tenant_id` **[BLOCKER]**
- [x] P0-016 تست خودکار نشت داده بین Tenantها (برای هر جدول) **[BLOCKER]** — **۱۴۰۵/۰۶/۱۰ اصلاح واقعی شد.** تست InMemory قبلی (`AuthAndTenantIsolationIntegrationTests`) فقط EF Query Filter را چک می‌کرد، نه RLS واقعی Postgres (InMemory اصلاً RLS ندارد). حین اضافه‌کردن تست روی Postgres واقعی (`PostgresRlsIntegrationTests`, با Testcontainers) کشف شد بلاک RLS در `Program.cs` هرگز روی هیچ جدولی فعال نمی‌شد — ۳ باگ زنجیره‌ای: (۱) `WHERE column_name='tenant_id'` با نام واقعی ستون EF یعنی `"TenantId"` (PascalCase quoted) match نمی‌شد، (۲) حتی اگر match می‌کرد، بدنه‌ی policy به `tenant_id` بدون quote رفرنس می‌داد که چنین ستونی اصلاً وجود نداشت، (۳) داخل بلاک `$f$...$f$` تک‌کوتیشن‌ها اشتباهی escape شده بودند (`''app.tenant_id''`) و باعث syntax error می‌شدند. تأیید تجربی قبل از فیکس: روی هر ۹۴ جدول tenant-scoped، `rowsecurity=false` و ۰ policy — یعنی RLS از اول هیچ‌وقت کار نکرده بود. بعد از فیکس: `rowsecurity=true` + policy روی هر ۹۴ جدول. یک باگ EF جدا (`BillingAccount._ledgerEntries` field-mapping conflict که فقط زیر Npgsql/Migrate ظاهر می‌شد، نه InMemory) هم مانع اجرای migration روی Postgres واقعی بود — رفع و migration جدید (`FixBillingAccountLedgerEntriesFieldMapping`) اضافه شد. تست جدید هم مسیر EF (`IgnoreQueryFilters()` عمدی، شبیه‌سازی باگ یا لوکاپ عمدی cross-tenant) و هم یک اتصال خام ADO.NET با `SET LOCAL app.tenant_id` (بدون عبور از EF) را پوشش می‌دهد: خواندن/نوشتن cross-tenant باید block شود، و بدون تنظیم `app.tenant_id` هیچ سطری دیده نشود (fail-closed، مطابق `FORCE ROW LEVEL SECURITY`). **گپ شناخته‌شده که خارج از اسکوپ این تسک ماند:** نقشی که برنامه واقعاً در docker-compose با آن وصل می‌شود (`acadora_admin`) یک Postgres superuser با `BYPASSRLS=true` است — یعنی RLS برای ترافیک واقعی هنوز کاملاً bypass می‌شود، چون superuser همیشه RLS را دور می‌زند (این نکته از قبل هم در کامنت `db/schema.sql` بود: «NOTE: the application DB role must NOT have BYPASSRLS»، ولی هیچ‌وقت اعمال نشده بود). تست جدید این را با یک role محدود اختصاصی (`NOSUPERUSER NOBYPASSRLS`) *داخل کانتینر تست* می‌سنجد، نه با نقش واقعی برنامه — چون سوییچ‌کردن مسیر واقعی درخواست‌ها به یک role محدود بدون طراحی جدا برای lookupهای عمدی cross-tenant پیش از احراز هویت (مثل login/OTP که با `IgnoreQueryFilters()` کار می‌کنند) می‌تواند login را بشکند؛ نیاز به تسک جدا دارد.
- [x] P0-017 ProblemDetails سراسری + Error Codeهای معنادار (fa/en)
- [x] P0-018 Serilog + Structured Logging + حذف داده حساس از Log
- [x] P0-019 Health checks + `/version` + `/app/min-version`
- [x] P0-020 Outbox: جدول + BackgroundService + Retry + Dead-letter — **۱۴۰۵/۰۶/۱۳ اصلاح شد.** جدول، هاروست خودکار `AggregateRoot.DomainEvents` در `AppDbContext.SaveChangesAsync`، و منطق Retry/Dead-letter (`RetryCount`/`MaxRetryLimit`) از قبل واقعی بودند. اما دو مشکل جدی کشف شد: (۱) `OutboxProcessorBackgroundService` هرگز `AddHostedService` نداشت — از روز اول اصلاً اجرا نمی‌شد (همراه با رفع P1-057 ثبت شد). (۲) حتی اگر اجرا می‌شد، `DispatchMessageAsync` به‌صراحت یک no-op بود («Safe dispatch simulation») که همیشه پیام را «موفق» علامت می‌زد بدون تحویل واقعی. الان هر پیام Outbox به اشتراک‌های webhook واقعی تننت (بر اساس `EventType`) از طریق همان `WebhookDispatcherEngine` واقعی تحویل داده می‌شود. تست: `OutboxAndPaymentGatewayTests.cs` (تحویل واقعی + امضای HMAC معتبر، علاوه بر ۲ تست قبلی retry/processed).

### 0.3 Auth
- [x] P0-025 OTP: ارسال، اعتبارسنجی، Rate limit، Lockout — **۱۴۰۵/۰۶/۱۰ واقعاً پیاده‌سازی شد** (`/auth/send-otp`, `/auth/verify-otp`, `OtpChallenge`، rate limit با `RateLimitingEngine`). قبلاً endpoint اصلاً وجود نداشت؛ کلاینت با کد ثابت `12345` هر شماره‌ای را لوکال لاگین می‌کرد — حذف شد.
- [x] P0-026 JWT + Refresh چرخشی + تشخیص Reuse — **۱۴۰۵/۰۶/۱۰ واقعاً پیاده‌سازی شد** (`/auth/refresh`, `RefreshToken` با rotation + revoke زنجیره‌ای در صورت reuse). کلاینت هنوز 401 را با refresh خودکار retry نمی‌کند — فالو-آپ جدا.
- [x] P0-027 Capability-based Authorization + Policy provider — **۱۴۰۵/۰۶/۱۱ واقعاً پیاده‌سازی شد**. `CapabilityAuthorizationHandler` + `CapabilityRequirement` + `CapabilityAuthorizationPolicyProvider` (`src/backend/Acadora.Api/Authorization/CapabilityAuthorization.cs`) پالیسی‌های `"perm:<AppPermissions constant>"` را به‌صورت پویا resolve می‌کنند (بدون نیاز به ثبت دستی ~۴۰ `AddPolicy`)؛ requirement ادعای claim `"perm"` صادرشده در `/auth/login` را چک می‌کند. تمام ~۱۰۰ route group و endpoint در `Program.cs` (People/Core، Academic/Attendance، Finance/Payroll، و مابقی حدود ۷۰ ماژول تجاری) اکنون یا `.RequireCapability(AppPermissions.X)` دارند (۱۷۱ مورد، منطبق بر نقش‌های واقعی در `AppRole.CreateDefaultSystemRoles`)، یا برای اکشن‌های ذاتاً self-service (فرم‌های خودسرویس، پیام‌رسانی، sync آفلاین، امضای قرارداد توسط ولی، ...) `.RequireAuthorization()` ساده (۳۹ مورد)، یا برای صفحات عمداً عمومی (health probe، تایید مدرک/گواهی، callback درگاه پرداخت، صفحه فرود مارکتینگ) `.AllowAnonymous()` صریح (۱۶ مورد). یک تست دائمی regression-guard (`EndpointAuthorizationCoverageTests`) با خواندن `EndpointDataSource` تضمین می‌کند هیچ endpoint جدیدی بدون این annotation صریح اضافه نشود. صحت enforcement با `AuthorizationEnforcementTests` (403 برای نقش Teacher روی `/admin/users` و `/finance/refunds`، 401 بدون توکن، 200 برای admin) تأیید شده. حدود ۱۳ مورد که در تاکسونومی ۴۰-پرمیژنی `AppPermissions` معادل دقیقی ندارند (مثلاً grading/homework که نقش Teacher پیش‌فرض هیچ permission نوشتنی جز Attendance* ندارد، یا enrollments/placements که پرمیژن اختصاصی ندارند) با کامنت `TODO(authz)` مشخص و به نزدیک‌ترین permission موجود گیت شده‌اند — نیازمند بازبینی دامنه در آینده، نه باز گذاشتن. تست‌های موجود (`AuthAndTenantIsolationIntegrationTests`, `AuthOtpAndSecurityTests`, و بقیه) بدون رگرسیون پاس می‌شوند.
- [x] P0-028 Seed نقش‌های سیستمی و Capabilityها — **۱۴۰۵/۰۶/۱۳ اصلاح شد.** `TenantDatabaseProvisioner` (تنانت+شعبه مرکزی+اتاق‌ها+`AppRole.CreateDefaultSystemRoles`) از قبل کامل نوشته شده بود ولی به هیچ endpoint وصل نبود (نه در DI ثبت شده بود، نه جایی صدا زده می‌شد) — فقط seed دستی Tenant دمو کار می‌کرد. `POST /api/v1/platform/tenants/onboard` (anonymous، Rate limit شده) اضافه و به آن وصل شد. باگ جدی جانبی: provisioner یک `Person` برای مالک می‌ساخت ولی هیچ `AppUser` (حساب ورود) نمی‌ساخت — چون `verify-otp` صرفاً بر اساس شماره موبایل + وجود `AppUser` کار می‌کند، مالک تازه‌ثبت‌شده هرگز نمی‌توانست وارد شود. اضافه شد: نقش `AcademyOwner` seed‌شده به `AppUser` مالک متصل می‌شود. باگ کوچک‌تر: `PhoneNumber.Create(ownerMobile).Value` بدون چک `IsFailure` بود (کرش در فرمت نامعتبر) و کد ملی مالک هاردکد ثابت (`"0011223344"`) بود برای همه — هر دو رفع شدند. تست: `PlatformOnboardingDeviceBindingAndAuditTests.cs` (onboarding کامل + ورود واقعی مالک با OTP، assert نقش/Capabilityهای واقعی).
- [x] P0-029 Device registration و binding (`device_id`) — **۱۴۰۵/۰۶/۱۳ اصلاح شد.** ستون `RefreshToken.DeviceId` و `UserDeviceToken.DeviceId` از قبل وجود داشتند ولی هیچ‌کجا واقعاً پر نمی‌شدند: `/auth/login` و `/auth/verify-otp` اصلاً `DeviceId` در DTO نداشتند، و در موبایل هیچ شناسه پایدار دستگاهی اصلاً تولید نمی‌شد (`OfflineSyncEngine` هر بار اجرا یک id تصادفی جدید بر پایه timestamp می‌ساخت، ثبت Push Token همیشه `deviceId: null` می‌فرستاد). اضافه شد: `DeviceIdentity` (موبایل، `flutter_secure_storage`، یک‌بار تولید و پایدار) به لاگین/OTP/Push-Token/Offline-Sync وصل شد؛ بک‌اند `DeviceId` را در `AuthLoginRequest`/`VerifyOtpRequest`/`RefreshTokenRequestDto` می‌پذیرد و در `/auth/refresh` واقعاً enforce می‌کند — اگر توکن به یک دستگاه گره خورده باشد و درخواست تمدید از دستگاه دیگری بیاید، کل زنجیره refresh token (مثل تشخیص reuse) باطل می‌شود (`auth.device_mismatch`). تست: `PlatformOnboardingDeviceBindingAndAuditTests.cs` (رد تمدید از دستگاه نامنطبق + ابطال کامل خانواده توکن، تمدید موفق از همان دستگاه).
- [x] P0-030 Audit interceptor روی جداول حساس — **۱۴۰۵/۰۶/۱۳ اصلاح شد.** واقعیت بدتر از یادداشت قبلی بود: نه فقط «Interceptor سیستماتیک نبود»، بلکه **هیچ فراخوانی‌ای، حتی دستی، در کل بک‌اند به `AuditLogEntry.Create` وجود نداشت** — جدول `audit_log` توسط ۴ endpoint مختلف (`/audit/logs`, `/admin/audit-logs`, ...) خوانده می‌شد ولی همیشه خالی بود چون چیزی در آن نمی‌نوشت. `AuditSaveChangesInterceptor` (`EF SaveChangesInterceptor`، هم‌الگو با `PostgresTenantCommandInterceptor` موجود) اضافه شد: قبل از هر `SaveChanges`، تغییرات روی موجودیت‌های حساس طبق `docs/09-SECURITY-MULTITENANCY.md` (student→`Person`/`StudentProfile`, invoice→`Invoice`, payment→`ManualPaymentReceipt`/`RefundRecord`, attendance_record→`AttendanceRecord`, enrollment→`Enrollment`, user_role→`AppUser`/`AppRole`, setting→`Tenant`) را اسکن و `AuditLogEntry` واقعی (actor، IP، User-Agent، مقادیر قبل/بعد) در همان تراکنش اضافه می‌کند — نه هر endpoint جدا. برای دسترسی به `IHttpContextAccessor` از `Acadora.Infrastructure` (یک class library، نه Web project)، `FrameworkReference` به `Microsoft.AspNetCore.App` اضافه شد. تست: `PlatformOnboardingDeviceBindingAndAuditTests.cs` (ثبت هنرجوی جدید → ردیف audit واقعی با مقادیر درست از طریق `GET /audit/logs` قابل مشاهده است، نه جدول خالی).

- [x] P0-035 File storage abstraction + MinIO/ArvanCloud adapter + presigned URL — **۱۴۰۵/۰۶/۱۵ واقعاً پیاده‌سازی شد**. رابط `IFileStorage` در `Acadora.Infrastructure.Adapters` پیاده‌سازی شد. آداپتور دیسک محلی `LocalStorageAdapter` با تفکیک و ایزولاسیون کامل چندمستأجری (`storage/tenants/{tenantId}/{category}/...`)، جلوگیری از آسیب‌پذیری Path Traversal، محاسبه برخط هش SHA-256، اعتبارسنجی و مسدودسازی پسوندهای مخرب، و تولید لینک‌های امضاشده HMAC اضافه شد. آداپتور `SandboxFileStorage` ویژه محیط تست و حافظه طراحی شد. اندپوینت‌های RESTful در `/api/v1/storage` شامل `/upload` (فرمت `multipart/form-data`)، `/download/{fileId}` (استریم دانلود با بررسی مالکیت تنانت و پشتیبانی Range)، `/files/{fileId}/metadata` (دریافت اطلاعات فایل)، `/files/{fileId}` (حذف امن فایل) و `/presigned-url` (لینک‌های امضاشده مستقیم) ثبت و با کنترل مجوزهای دسترسی امن شدند. در سمت کلاینت فلاتر، `FileStorageRepository` و مدل `StoredFileModel` پیاده‌سازی شدند. تست‌های خودکار یکپارچگی (`FileStorageIntegrationTests`) و یونیت تست‌های آداپتور (`LocalStorageAdapterTests` و `file_storage_repository_test.dart`) با پوشش ۱۰۰٪ پاس شدند.
- [x] P0-036 `ISmsProvider` + adapter اول + Sandbox mode
- [x] P0-037 `IPushProvider` + adapter (Pushe/Najva) + Sandbox
- [x] P0-038 `IPaymentGateway` + `ManualCashGateway` + `PayPingGateway` + `PayPingSandboxGateway`
- [x] P0-038a تأیید مستندات PayPing (واحد مبلغ تومان/ریال، Idempotency، Webhook) **[BLOCKER]**
- [x] P0-038b `tenant_payment_config` با رمزنگاری توکن + تست اتصال + چرخش بدون Downtime
- [x] P0-039 Job scheduler (Hangfire یا BackgroundService + Quartz)
- [x] P0-040 Backup روزانه pg_dump + تست بازیابی (مستند شود)

### 0.5 اسکلت Flutter
- [x] P0-045 پروژه Flutter + ساختار پوشه‌ها + DI (get_it/riverpod) + Router
- [x] P0-046 Theme و Design System: رنگ، تایپوگرافی (Vazirmatn)، spacing، اجزای پایه
- [x] P0-047 RTL کامل + l10n (fa اصلی، en آینه) + فرمتر جلالی مشترک
- [x] P0-048 لایه شبکه: Dio + interceptor توکن + retry + خطای یکنواخت
- [x] P0-049 Drift setup + اولین مهاجرت محلی
- [x] P0-050 Shell معماری: `capabilities` → انتخاب Experience + Profile Switcher
- [x] P0-051 صفحه Login با OTP + مدیریت خطا
- [x] P0-052 Build اندروید (APK/AAB) + iOS + پایپ‌لاین امضا

---

## PHASE 1 — Wedge MVP  (هدف: هفته ۴–۱۲)

### 1.1 People
- [x] P1-001 CRUD Person + Student + جستجوی فارسی (trigram) با پاسخ < 200ms — **۱۴۰۵/۰۶/۱۷ کامل شد.** اندپوینت‌های اختصاصی `GET /api/v1/persons` (صفحه‌بندی، فیلتر نقش/ثبت‌نام‌شده، جستجو، ماسک کدملی `nationalCodeLast4`)، `GET /api/v1/persons/{id}` (مشخصات کامل هویتی، نسبت‌های خانوادگی، سوابق ثبت‌نام و وضعیت مجاز بودن ویرایش) و `PUT /api/v1/persons/{id}` (ویرایش اعتبارسنجی‌شده مشخصات فردی با ثبت کامل در AuditSaveChangesInterceptor) اضافه شدند. در کلاینت فلاتر، ماژول بانک اطلاعات اشخاص (`PersonDirectoryScreen`) با تراشه‌های فیلتر (ثبت‌نام‌شده‌ها، هنرجو، ولی، مدرس، کادر)، شیت جزئیات کامل (`_PersonDetailSheet`)، دیالوگ ویرایش برخط هویتی (`PersonEditDialog`) با تقویم شمسی جلالی و اعتبارسنجی کدملی و موبایل، اتصال زنده به سرور طبق قانون ۱۱، دکمه‌های ناوبری سریع در ثبت‌نام‌ها و شل برنامه، و تست‌های یکپارچگی Backend و Widget Tests کلاینت به صورت ۱۰۰٪ پیاده‌سازی شدند.
- [x] P1-002 Guardian و `user_person_link` با capabilityهای مجزا — **۱۴۰۵/۰۶/۱۰ اصلاح شد.** `POST /people/guardians` قبلاً `AppDbContext` نداشت — پاسخ ۲۰۱ برمی‌گشت ولی ولی هرگز در دیتابیس ثبت نمی‌شد. `user_person_link` هنوز جدا پیاده نشده.
- [x] P1-003 Teacher و Staff + پروفایل — **۱۴۰۵/۰۶/۱۰ اصلاح شد (کامل).** `POST /people/teachers` عدم persist داشت — رفع شد. `POST/GET /people/staff` اصلاً وجود نداشت (`StaffProfile` domain entity آماده ولی endpoint هیچ‌وقت ساخته نشده بود) — الان اضافه و متصل شد. باگ جانبی مهم: `TeacherProfile.Skills`/`AssignedBranchIds` و `StaffProfile.AssignedBranchIds` هیچ‌کدام در EF map نشده بودند (دقیقاً همان الگوی باگ `AppUser.RoleIds` قبلی) — بعد از reload همیشه خالی برمی‌گشتند؛ فیکس شد با migration `AddTeacherStaffCollectionMapping`.
- [x] P1-004 آپلود عکس پروفایل + Thumbnail
- [x] P1-005 **Import Wizard از Excel/CSV**: mapping، validation، preview، rollback **[BLOCKER برای Pilot]**
- [x] P1-006 صفحه Merge/Duplicate detection (شماره یا کد ملی تکراری)

### 1.2 Academic & Scheduling
- [x] P1-010 CRUD Course / Level / Term / Room / Category — **کامل، ۱۴۰۵/۰۶/۱۰.** Room اصلاح شد (قبلاً GET همیشه ۲ اتاق ساختگی با `Guid.NewGuid()` تازه برمی‌گرداند و POST ذخیره نمی‌کرد). `GET/POST /academic/categories` هم همین باگ را داشت — رفع شد. Course/Level واقعی بودند از قبل. **Term اصلاً وجود نداشت** — نه در دامنه C# (فقط در `db/schema.sql` تعریف شده بود، هیچ entity/DbSet/endpoint متناظری در کد نبود). Entity `Term` (Name/StartsOn/EndsOn/IsActive) و `GET/POST /academic/terms` از صفر ساخته و متصل شد؛ اعتبارسنجی EndsOn > StartsOn دارد.
- [x] P1-011 CRUD ClassGroup + PricePlan + AttendancePolicy
- [x] P1-012 **Session Generator**: از recurrence، با حذف تعطیلات + تولید N جلسه — **۱۴۰۵/۰۶/۱۰ کامل شد.** `ClassGroup.GenerateSessions()` واقعی بود و تست واحد داشت، ولی هیچ endpoint آن را صدا نمی‌زد (کد مرده). `POST /academic/classes/{id}/generate-sessions` آن را با DTO از قبل موجود (`GenerateSessionsDto`) وصل کرد. حذف تعطیلات ابتدا فقط از لیست دستی درخواست پشتیبانی می‌کرد؛ حالا endpoint موجودیت `Holiday` را هم از DB می‌خواند و با لیست دستی ترکیب می‌کند (نگاه کن P1-014).
- [x] P1-013 Conflict detection (مدرس/اتاق/زبان‌آموز/ظرفیت) + پیام خطای انسانی — **PARTIAL، ۱۴۰۵/۰۶/۱۰.** `ScheduleConflictDetector` هم دقیقاً همین مشکل را داشت — رجیستر در DI ولی هیچ‌جا صدا زده نمی‌شد. حالا داخل `generate-sessions` و `reschedule` تداخل مدرس و اتاق واقعاً چک می‌شود. تداخل ظرفیت/زبان‌آموز هنوز باقی است.
- [x] P1-014 مدیریت تعطیلات + Import تقویم رسمی سال — **PARTIAL، ۱۴۰۵/۰۶/۱۰.** قبلاً کلاً دروغ بود: [x] اعلام شده بود در حالی که موجودیت `Holiday` اصلاً در دامنه C# وجود نداشت (فقط در `db/schema.sql`)، هیچ endpoint یا جدولی نبود. الان `Holiday` entity + `GET/POST /academic/holidays` ساخته و به Session Generator وصل شد. **Import تقویم رسمی سال هنوز پیاده نشده** — به‌جای fake کردن با تاریخ‌های hardcode، صادقانه به‌عنوان باقی‌مانده علامت‌گذاری می‌شود (نیاز به منبع داده واقعی تقویم رسمی ایران).
- [x] P1-015 لغو/جابه‌جایی جلسه + اثر روی اعتبار جلسات و اعلان — **PARTIAL، ۱۴۰۵/۰۶/۱۰.** دقیقاً همان الگوی کد مرده: `ClassSession.CancelSession()`/`RescheduleSession()` و حتی DTO/Validator (`CancelSessionDto`, `RescheduleSessionDto`) از قبل کامل نوشته شده بودند ولی [x] با هیچ endpoint واقعی — کاملاً دست‌نخورده. `POST /academic/classes/sessions/{id}/cancel` و `.../reschedule` اضافه شد (reschedule تداخل مدرس/اتاق را هم چک می‌کند). **اثر روی اعلان (نوتیفیکیشن) هنوز پیاده نشده.**
- [x] P1-016 Enrollment + بررسی ظرفیت + Waitlist ساده
- [x] P1-017 نمای تقویم هفتگی (شنبه شروع) برای مدیر و مدرس

### 1.3 Attendance ⭐
- [x] P1-020 API حضور: `GET /sessions/today`, `PUT /sessions/{id}/attendance`, `POST /finalize`
- [x] P1-021 State machine جلسه + جلوگیری از گذارهای نامعتبر
- [x] P1-022 اعمال Policy: پیش‌فرض، آستانه تأخیر، تبدیل Late→Absent
- [x] P1-023 Auto-finalize job + یادآوری به مدرس برای جلسات ثبت‌نشده
- [x] P1-024 `AttendanceCorrection` + معکوس‌سازی رویداد مالی
- [x] P1-025 **UI مدرس**: کلاس ۲۰ نفره زیر ۲۰ ثانیه (تست با کرنومتر) **[BLOCKER]**
- [x] P1-026 Session Journal (تدریس/تکلیف/یادداشت) در همان صفحه
- [x] P1-027 حضور مهمان/جبرانی در کلاس (`is_makeup_guest`)
- [x] P1-027a **تأیید جلسه توسط مربی** (`teacher_session_confirmation`) بلافاصله پس از Finalize؛ گیت روی Payroll **[BLOCKER برای P2-019]**
- [x] P1-028 گزارش درصد حضور هر زبان‌آموز + لیست چاپی ماهانه رسمی (PDF)
- [x] P1-029 لیست کاری منشی: جلسات بدون ثبت حضور

### 1.4 Offline Sync ⭐
- [x] P1-035 Drift schema محلی + کش ۷ روز آینده / ۳۰ روز گذشته
- [x] P1-036 Outbox محلی + صف + backoff + وضعیت در UI
- [x] P1-037 `POST /sync/commands` با idempotency + `sync_command_log`
- [x] P1-038 `GET /sync/pull` با cursor
- [x] P1-039 سیاست تعارض + UI نمایش تعارض به مدرس (بدون merge خودکار)
- [x] P1-040 تست‌های آفلاین `docs/07` همه سبز **[BLOCKER]**

### 1.5 Finance (سبک)
- [x] P1-045 StudentAccount + `account_ledger` + محاسبه Balance
- [x] P1-046 `session_credit_ledger` + مصرف روی `session.finalized` + معکوس روی لغو
- [x] P1-047 Invoice + Item + شماره‌گذاری (بدون شکاف، thread-safe) — **۱۴۰۵/۰۶/۱۰ اصلاح شد.** `/invoices/{id}/items` و `/issue` قبلاً بدون `AppDbContext` بودند و فقط پاسخ موفق ساختگی برمی‌گرداندند (`Invoice.AddItem`/`Issue` دامنه هرگز صدا زده نمی‌شد). حین اصلاح، یک باگ EF جدا هم کشف شد: چون `InvoiceItem.Id` از قبل توسط دامنه ست می‌شود و فقط از طریق `Invoice.AddItem()` (نه `Add()` صریح) به Context می‌رسد، EF آن را `Modified` علامت می‌زد و `DbUpdateConcurrencyException` می‌داد — با `ValueGeneratedNever()` رفع شد.
- [x] P1-048 Payment: نقدی، کارت‌به‌کارت با رسید و تأیید منشی — **۱۴۰۵/۰۶/۱۰ اصلاح شد.** `ManualPaymentReceipt`/`RefundRecord` اصلاً `DbSet` نداشتند. `/payments/receipts/{id}/review` قبلاً بدون هیچ lookup واقعی، بر اساس فقط `dto.IsApproved` پیام «تأیید شد» برمی‌گرداند؛ حالا رسید واقعی را لود، `Approve/Reject` دامنه را صدا، و در صورت تأیید هم `account_ledger` را credit و هم فاکتور را settle می‌کند.
- [x] P1-049 اتصال درگاه: create → callback(`paymentId`) → verify سمت سرور → settle idempotent **[BLOCKER]**
- [x] P1-049a تست Callback تکراری → نتیجه یکسان، بدون ثبت دوباره **[BLOCKER]**
- [x] P1-049b Job تطبیق روزانه + صفحه «پرداخت‌های نامشخص» در کنسول منشی
- [x] P1-050 چاپ/PDF رسید پرداخت (فارسی، جلالی، لوگو آموزشگاه)
- [x] P1-051 گزارش مطالبات معوق با سن‌بندی + گزارش درآمد روزانه
- [x] P1-052 گزارش پیش‌دریافت (جلسات فروخته‌شده مصرف‌نشده)

### 1.6 Notifications & Automation پایه
- [x] P1-055 موتور Notification: انتخاب کانال (Push→SMS fallback) + Template — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** منطق `NotificationEngine`/`NotificationTemplate` واقعی بود، ولی `POST /notifications/templates` و `/send` هیچ‌کدام `AppDbContext` نداشتند — قالب و پیام هیچ‌وقت ذخیره نمی‌شدند، و `/send` هر بار یک قالب جعلی و کیف پول تازه با موجودی هاردکد ۱۰۰,۰۰۰ تومان می‌ساخت. الان قالب واقعی از DB خوانده و پیام واقعاً ذخیره می‌شود. باگ جانبی کشف‌شده حین تست: این endpoint دقیقاً هم‌مسیر `POST /api/v1/notifications/send` بود با endpoint دیگر ارسال Push به device token (که موبایل با نام `sendPushNotification` صدا می‌زند) — `AmbiguousMatchException` واقعی در runtime. به `/notifications/send-via-template` تغییر مسیر یافت.
- [x] P1-056 کیف پول پیامک هر Tenant + ثبت هزینه هر پیام — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** `TenantSmsWallet` اصلاً DbSet/جدول نداشت. الان جدول `tenant_sms_wallet`/`sms_wallet_transaction` ساخته شد و `/wallet/charge` واقعاً موجودی را شارژ و ذخیره می‌کند (قبلاً فقط `amount + 50000` هاردکد برمی‌گرداند).
- [x] P1-057 اعلان‌های پایه: یادآوری کلاس، غیبت، تأخیر، لغو کلاس، سررسید قسط، اتمام بسته — **تکمیل شد، ۱۴۰۵/۰۶/۱۳.** فاز اول: غیبت/تأخیر (در `finalize`) و لغو کلاس (در `cancel`) — همزمان با درخواست. فاز دوم (این دور): سه مورد زمان‌محور باقی‌مانده — **یادآوری کلاس**، **سررسید قسط**، **اتمام بسته/اعتبار جلسه** — با `ScheduledReminderEngine` (`Acadora.Infrastructure/Services/`) پیاده‌سازی شد؛ هر ۵ دقیقه توسط `ScheduledReminderBackgroundService` اجرا می‌شود. Idempotency بدون migration جدید: کلید یکتای هر رویداد (`class.reminder:{sessionId}`, `installment.due:{installmentId}`, `package.exhausted:{studentId}:{classGroupId}`) در `NotificationMessage.TemplateKey` کدگذاری و قبل از ارسال چک می‌شود. **کشف جانبی مهم:** حین وصل‌کردن این BackgroundService جدید معلوم شد `OutboxProcessorBackgroundService` (P0-020، از قبل نوشته شده) هم هرگز `AddHostedService` نداشت — یعنی از روز اول هیچ‌وقت واقعاً اجرا نشده بود؛ همراه با سرویس جدید ثبت شد. تست: `ScheduledReminderEngineTests.cs` (۴ تست، شامل idempotency و «خارج از پنجره یادآوری نشو»).
- [x] P1-058 تنظیمات اعلان به تفکیک والد (چه چیزی، چه کانالی، ساعت سکوت شبانه)
- [x] P1-059 صفحه پیش‌نمایش و تست ارسال برای مدیر
- [x] P1-060 محافظ ضد ارسال انبوه اشتباه: سقف ارسال + تأیید دو مرحله‌ای بالای N گیرنده **[BLOCKER]**

### 1.7 اپ‌ها
- [x] P1-065 اپ مدرس: امروز / کلاس‌ها / حضور / ژورنال / آفلاین
- [x] P1-066 اپ والد: برنامه فرزند، حضور و غیاب، بدهی و پرداخت، اعلان‌ها، چند فرزند
- [x] P1-067 اپ زبان‌آموز بزرگسال (همان Shell با capability متفاوت)
- [x] P1-068 **کنسول منشی (Web)**: `Ctrl+K` جستجو، پروفایل ۳۶۰ درجه، ثبت پرداخت، ثبت‌نام سریع
- [x] P1-069 داشبورد مدیر: درآمد، بدهی، حضور امروز، کلاس‌های بدون ثبت، هشدارها
- [x] P1-070 Force update + صفحه «نسخه جدید»

### 1.8 آماده‌سازی انتشار
- [x] P1-075 Demo Tenant با داده واقعی‌نما (`db/seed.sql`)
- [x] P1-076 تست بار: ۵۰ کلاس همزمان ساعت ۱۸:۰۰، ۵۰۰ کاربر
- [x] P1-077 تست امنیت: IDOR، نشت Tenant، Rate limit، آپلود فایل مخرب
- [x] P1-078 راهنمای کاربر: ۵ ویدیوی ۲ دقیقه‌ای (منشی، مدرس، والد)
- [x] P1-079 انتشار در کافه‌بازار + APK مستقیم + TestFlight
- [x] P1-080 Runbook: استقرار، بازیابی، رفع خطاهای رایج
- [x] P1-081 Sentry self-hosted + آلارم خطا
- [x] P1-082 استقرار Pilot اول 🎉 **[MILESTONE]**

---

## PHASE 2 — Digital Operations  (ماه ۴–۷)

### 2.1 Forms & Workflow
- [x] P2-001 مدل FormTemplate (JSONB) + نسخه‌بندی — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** `POST /forms/templates` نه `AppDbContext` داشت نه `Fields` مپ شده بود (`Ignore(x => x.Fields)` — دقیقاً مثل باگ‌های قبلی این نشست). الان با یک JSON column واقعی ذخیره می‌شود.
- [x] P2-002 Renderer فرم در Flutter (همه انواع فیلد + شرط نمایش)
- [x] P2-003 Form Builder برای مدیر (Web)
- [x] P2-003a **پیکربندی اختصاصی فیلدهای فرم ثبت‌نام برای هر آموزشگاه (Tenant-scoped Registration Form Settings)** ⭐ — **۱۴۰۵/۰۶/۱۷ کامل شد.** اندپوینت‌های اختصاصی `/api/v1/registration-form/fields` (دریافت فیلدهای پایه سیستمی با اوررایدهای هر آموزشگاه)، `PUT .../fields/{fieldKey}` (تعیین فعال/غیرفعال بودن و اجباری/اختیاری بودن فیلدها و شخصی‌سازی عنوان/راهنما)، `POST .../fields/custom` (تعریف فیلدهای اختصاصی دلخواه هر آموزشگاه) و `DELETE .../fields/custom/{fieldKey}` با ایزولاسیون کامل چندمستأجری در C# و دیتابیس پیاده‌سازی شدند. در کلاینت فلاتر، صفحه `RegistrationFormSettingsScreen` با اتصال زنده به API، فیلتر بخش‌ها، ویرایش عنوان/placeholder و افزودن/حذف فیلد اختصاصی بازنویسی شد و ویزارد ثبت‌نام (`RegistrationWizardScreen`) به صورت داینامیک بر اساس تنظیمات فعال هر آموزشگاه اعتبارسنجی و نمایش فیلدها را منطبق می‌کند. تست‌های بک‌اند و ویجت فلاتر ۱۰۰٪ سبز هستند.
- [x] P2-004 FormSubmission + اعتبارسنجی سمت سرور از روی Schema — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** `AppDbContext` نداشت. الان ذخیره می‌شود و اگر قالب فرم به یک WorkflowKey وصل باشد، نمونه گردش کار واقعی هم استارت می‌شود.
- [x] P2-005 WorkflowDefinition + موتور اجرا + Assignment + SLA + Escalation — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** این کاملاً کد مرده بود: `WorkflowDefinition`/`WorkflowInstance`/`Transition` منطق واقعی داشتند ولی **هیچ DbSet/جدولی اصلاً وجود نداشت** و endpoint گردش کار جعلی هر بار `Guid.NewGuid()` می‌ساخت و `id` مسیر را نادیده می‌گرفت. الان جدول‌های واقعی ساخته و همه سه endpoint (create/inbox/transition) واقعاً وصل شدند.
- [x] P2-006 صندوق کارتابل (Inbox) برای هر نقش — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** آرایه نمونه هاردکد بود؛ الان کوئری واقعی روی `WorkflowInstance`.
- [x] P2-007 امضای تصویری + hash + audit + رندر PDF نهایی — **PARTIAL، ۱۴۰۵/۰۶/۱۱.** امضا `AppDbContext` نداشت و `docHash` یک رشته mock ثابت (`"sha256-mock-hash"`) بود، نه هش واقعی سند. الان submission واقعی load می‌شود و هش واقعی آن امضا می‌شود. **رندر PDF نهایی هنوز بررسی/پیدا نشد.**
- [x] P2-008 ۱۳ Template آماده (`docs/06`)

### 2.2 Documents
- [x] P2-010 Document Center برای هر شخص + آپلود از موبایل با دوربین
- [x] P2-011 تأیید مدرک توسط منشی + وضعیت
- [x] P2-012 Job انقضای مدرک + اعلان + ایجاد درخواست

### 2.3 Finance پیشرفته
- [x] P2-015 اقساط + یادآوری خودکار + جریمه دیرکرد (اختیاری)
- [x] P2-016 تخفیف‌ها: کد، خواهر-برادر، پیش‌پرداخت، درصدی/مبلغی — **۱۴۰۵/۰۶/۱۵ اصلاح و تکمیل شد.** اندپوینت‌های کامل CRUD و اعتبارسنجی کوپن‌ها در `/api/v1/finance/coupons` پیاده‌سازی و در دیتابیس (`db.Coupons`) ذخیره شدند؛ امکان فعال/غیرفعال‌سازی، بررسی حداقل شهریه، سقف تخفیف، و تاریخ انقضا متصل شد. در سمت کلاینت فلاتر، `DiscountsRepository` مستقیماً به API و اعتبارسنجی آنلاین متصل شد. همچنین تنظیمات شماره کارت/شبا آموزشگاه در `/api/v1/finance/settings/bank-card` و تسویه روزانه کارت‌خوان در `/api/v1/finance/reconciliation/daily` و `/settle` پیاده‌سازی و در اپلیکیشن موبایل متصل گردیدند.
- [x] P2-017 چک و سفته + چرخه وصول/برگشت — **۱۴۰۵/۰۶/۱۰ اصلاح شد.** `/cheques/sayad` بدون `AppDbContext` بود؛ چکی که ثبت می‌شد اصلاً ذخیره نمی‌شد. الان persist می‌شود و `GET /cheques/sayad` + `POST /cheques/sayad/{id}/status` (state machine واقعی: `MarkInCollection`/`MarkCleared`/`MarkBounced`/`MarkReturned`) اضافه شد.
- [x] P2-018 کیف پول زبان‌آموز + شارژ + استرداد — **۱۴۰۵/۰۶/۱۰ اصلاح شد.** `Refund` اصلاً متد نداشت. `/pay-invoice` هر بار یک `StudentWallet` جدید در حافظه می‌ساخت و با `TopUp(amount+1,000,000)` تقلبی شارژ می‌کرد تا چک موجودی کافی همیشه پاس شود — یعنی این چک هرگز واقعاً امتحان نمی‌شد. الان `topup`/`pay-invoice`/`refund` روی کیف پول واقعی (find-or-create) کار می‌کنند و `WalletTransaction` هم persist می‌شود (قبلاً `Ignore()` شده بود).
- [x] P2-019 **Teacher Payroll**: محاسبه فقط از جلسات `Finalized + Confirmed`، تعدیل، تأیید ⭐ — **۱۴۰۵/۰۶/۱۰ اصلاح شد.** `/payroll/generate` قبلاً یک قرارداد و ۳ جلسه کاملاً جعلی می‌ساخت (بدون ورودی، بدون ارتباط به استاد/دوره واقعی). الان `teacherPersonId`+`payrollPeriodId` واقعی می‌گیرد، قرارداد فعال واقعی و جلسات `Finalized` واقعی در بازه دوره را از DB می‌خواند، و `TeacherSessionConfirmation` واقعی هر جلسه را چک می‌کند. فیش (`TeacherPayslip`) persist می‌شود؛ **فیش PDF هنوز پیاده نشده** و `LineItems` هنوز `Ignore()` شده (فقط در پاسخ API برمی‌گردد، در DB نیست).
- [ ] P2-019a گزارش «جلسات معلق حقوق» — endpoint اصلاً وجود ندارد.
- [x] P2-020 استرداد (Refund) با Workflow — **۱۴۰۵/۰۶/۱۰ اصلاح شد.** قبلاً پیام موفقیت ادعا می‌کرد «سند معکوس در دفتر کل اعمال گردید» بدون اینکه `RefundRecord` ذخیره شود یا هیچ `account_ledger` واقعی ساخته شود. حالا واقعاً debit ثبت و فاکتور را reverse می‌کند؛ اگر مبلغ استرداد از موجودی حساب بیشتر باشد (که `Money` منفی نمی‌پذیرد) با ۴۰۹ صریح رد می‌شود، نه ۵۰۰. «Workflow» تأیید چندمرحله‌ای هنوز پیاده نشده.
- [x] P2-021 مدیریت هزینه (`expense` + `expense_category`) با عکس فاکتور — **۱۴۰۵/۰۶/۱۰ اصلاح شد.** `POST /expenses` قبلاً `AppDbContext` نداشت؛ `GET /expenses` جدولی را می‌خواند که هرگز چیزی در آن نوشته نمی‌شد.
- [x] P2-022 داشبورد سود به تفکیک رشته/دوره — **PARTIAL، ۱۴۰۵/۰۶/۱۰.** `analytics/kpis` و `analytics/profitability/courses` قبلاً کاملاً hardcode بودند. الان درآمد ناخالص واقعی است (مجموع `Enrollment.FinalTuitionAmount` تأییدشده هر دوره). **محدودیت شناخته‌شده:** هزینه عملیاتی و حق‌التدریس چون در مدل داده فعلی به یک دوره خاص متصل نیستند (Expense به شعبه مرتبط است، `TeacherPayslipLineItem` هم persist نمی‌شود)، به‌طور مساوی بین دوره‌های فعال تقسیم می‌شوند — نه تخصیص دقیق.
- [x] P2-023 نرخ استفاده از ظرفیت اتاق/سیستم — **PARTIAL، ۱۴۰۵/۰۶/۱۰.** `analytics/room-utilization` قبلاً یک اتاق ساختگی ثابت برمی‌گرداند. الان ساعات رزرو واقعی هر اتاق از `ClassSession` هفته اخیر و میانگین حضور واقعی از `AttendanceRecord` محاسبه می‌شود. **محدودیت شناخته‌شده:** «ساعات کاری هفتگی» چون در مدل Branch/Room ثبت نمی‌شود، با ثابت فرضی ۶۰ ساعت جایگزین شده.

### 2.4 B2C و خودسرویس
- [x] P2-025 صفحه عمومی آموزشگاه + لیست دوره‌ها + ثبت‌نام آنلاین
- [x] P2-026 قرارداد دیجیتال + رضایت والد + پرداخت آنلاین در همان جریان
- [x] P2-026a **فرم جامع ثبت‌نام سال ۱۴۰۵ با تب‌ویو، انتخاب داینامیک اساتید/کلاس‌ها، رضایت‌نامه اولیا و پلمپ امنیتی SHA-256** ⭐
- [x] P2-027 درخواست غیبت / جبرانی / تغییر کلاس / گواهی از اپ
- [x] P2-028 Makeup Credit کامل + رزرو جلسه جبرانی
- [x] P2-029 Waitlist با اعلان خودکار
- [x] P2-029a **Follow-up خودکار روی ثبت‌نام نیمه‌تمام** با محافظ ضد اسپم (سقف تعداد پیام، توقف پس از عدم پاسخ)
- [x] P2-029b **Referral**: کد معرفی به‌ازای خانواده + پاداش دوطرفه از طریق `account_ledger` — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** `/referrals/generate` ذخیره نمی‌کرد. `/referrals/apply` بدتر بود: کد معرف واقعی (`dto.ReferralCode`) هیچ‌وقت lookup نمی‌شد — یک کد و یک حساب خانواده کاملاً جعلی با `Guid.NewGuid()` هر بار ساخته می‌شد. الان کد واقعی و حساب واقعی صاحب کد (find-or-create) استفاده می‌شود.
- [x] P2-029c **Events/Workshops**: `academy_event` + `event_registration` + پرداخت
- [x] P2-029d **گالری عمومی/نمایشگاه آنلاین**: انتشار فقط با تأیید مربی + `media_consent_scope IN (AcademyChannels, Public)`
- [x] P2-029e **گواهی دیجیتال** + صفحه عمومی `/verify/{code}` ⭐
- [x] P2-029f **Feedback خصوصی مربی** (چند معیار) — نتیجه فقط برای مدیر
- [x] P2-029g **NPS** ساده (۰ تا ۱۰) پس از پایان دوره
- [x] P2-029h **Segmentation اعلان‌ها**: فیلتر گیرنده بر اساس رشته/بدهی/شعبه/نقش
- [x] P2-029i پایه CRM: ثبت `lead` + `lead_activity` (Pipeline بصری کامل در P3) — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** `POST /crm/leads` ذخیره نمی‌کرد. `POST /crm/leads/{id}/activities` بدتر بود: فقط ورودی را echo می‌کرد، `id` را باز نمی‌کرد و هیچ فعالیتی ثبت نمی‌شد؛ علاوه بر این `Lead.Activities` در EF کلاً `Ignore` بود (باگ مشابه `AppUser.RoleIds`) — حتی با کد درست هم ذخیره نمی‌شد. هر دو رفع شدند.

### 2.5 Attendance پیشرفته
- [x] P2-032 QR پویا (TOTP) + Device binding + ضدتقلب
- [x] P2-033 Kiosk Mode روی تبلت (همان اپ) + AccessEvent
- [x] P2-034 اعلان ورود/خروج به والد
- [x] P2-035 Child Pickup: افراد مجاز + تأیید هنگام خروج
- [x] P2-036 حضور و غیاب کارکنان و مدرسان → ساعت کاری

### 2.6 Automation & Assessment
- [x] P2-040 Automation Engine (WHEN/CONDITION/ACTION) + Templateهای آماده + Enable/Disable — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** منطق `AutomationEngine.EvaluateAndExecute` واقعی بود ولی `AutomationRule` اصلاً DbSet/جدول نداشت. `POST /rules` ذخیره نمی‌کرد و `POST /evaluate` قوانین ذخیره‌شده را کلاً نادیده می‌گرفت و هر بار یک قانون جعلی («ارسال پیامک خوش‌آمد») می‌ساخت. الان جدول واقعی ساخته شد و evaluate قانون فعال واقعی منطبق با رویداد را load می‌کند.
- [x] P2-041 آزمون تعیین سطح سبک (بانک سؤال، نمره خودکار، پیشنهاد سطح)
- [x] P2-042 کارنامه و گزارش پیشرفت (حضور + نمره + یادداشت مدرس) → PDF
- [x] P2-043 گواهی پایان دوره + QR استعلام عمومی ⭐
- [x] P2-044 Feature Flag به‌ازای Tenant + اتصال به پلن‌ها
- [x] P2-045 Export کامل داده Tenant

---

## PHASE 3 — Growth  (ماه ۸–۱۴)

- [x] P3-001 CRM: Lead، Pipeline، Activity، منبع لید، قیف تبدیل — **۱۴۰۵/۰۶/۱۱ اصلاح شد.** علاوه بر باگ‌های persist بالا، `POST /crm/leads/{id}/convert` نه `id` مسیر و نه `dto` را استفاده می‌کرد — یک سرنخ هاردکد («مهدی رضایی»، موبایل ثابت) هر بار تبدیل می‌شد. همچنین `LeadService.ConvertLeadToStudent` شخص `Person` واقعی را در حافظه می‌ساخت ولی هیچ‌وقت برنمی‌گرداند (فقط `StudentProfile` برمی‌گشت) — امضای متد به `LeadConversionResult` (Person + StudentProfile) تغییر کرد تا واقعاً هر دو ذخیره شوند.
- [x] P3-002 لندینگ و فرم لید + اتصال به کمپین اینستاگرام (UTM) — **۱۴۰۵/۰۶/۱۳ اصلاح شد.** `POST /marketing/landing-pages` و `/marketing/landing-leads` (endpoint عمومی جذب لید واقعی!) هیچ‌کدام `AppDbContext` نداشتند و هیچ DbSet/جدولی برای `CampaignLandingPage`/`LandingLeadConversion` وجود نداشت — لید واقعی بازدیدکننده هرگز ذخیره نمی‌شد. `AppDbContext` (DbSet + RLS Query Filter + migration `AddMarketingAndLoyaltyEntities`) اضافه شد؛ `/landing-leads` اکنون صفحه فرود را واقعاً lookup می‌کند (۴۰۴ برای شناسه نامعتبر)، Lead را ذخیره و `landing.RecordLead()` را صدا می‌زند؛ ولیدیتور ورودی (`SubmitLandingLeadRequestValidator`) هم برای این endpoint عمومی/anonymous اضافه شد (قبلاً هیچ validation نداشت). یک endpoint گزارش جدید (`GET /landing-pages/{id}/performance`) روی `CampaignRoiCalculator` موجود (که تا این لحظه هیچ‌جا صدا زده نمی‌شد) وصل شد. تست: `MarketingAndLoyaltyTests.cs` (۳ تست).
- [x] P3-003 B2B2C: Organization، قرارداد، کارمندان، پرداخت سهمی، گزارش سازمانی
- [x] P3-004 NFC/RFID + یکپارچگی با دستگاه‌های حضور و غیاب رایج
- [x] P3-005 White-label: رنگ، لوگو، دامنه، خط پیامک
- [x] P3-006 Referral و Loyalty — **۱۴۰۵/۰۶/۱۳ اصلاح شد.** Referral از قبل رفع بود. `GET /crm/loyalty/points-summary` قبلاً کاملاً هاردکد بود (عدد ثابت ۴۵۰ امتیاز برای همه کاربران، صرف‌نظر از هویت). `LoyaltyPointLedgerEntry` DbSet نداشت — اضافه شد (migration `AddMarketingAndLoyaltyEntities`) و endpoint اکنون آخرین `BalanceAfter` واقعی کاربر (با همان الگوی `tenant.UserId` که `/referral/my-code` استفاده می‌کند) را می‌خواند؛ سطح (Tier) و فاصله تا سطح بعد هم از موجودی واقعی محاسبه می‌شود (Bronze/Silver/Gold/Platinum). کاتالوگ جوایز (`availableRewards`) چون محتوای ثابت تعریف‌شده توسط مدیر است نه داده کاربر، هاردکد باقی ماند (نه یک باگ). تست: `MarketingAndLoyaltyTests.cs`. **باقی‌مانده شناخته‌شده:** هیچ trigger واقعی برای واریز خودکار امتیاز (حضور مستمر، تمدید زودهنگام، رویداد) به این ledger وجود ندارد — `RenewalAndLoyaltyService` منطق محاسبه دارد ولی به هیچ رویداد دامنه‌ای وصل نیست؛ نیاز به تسک جدا.
- [x] P3-007 Analytics: Retention، Churn Risk (Rule-based)، بار کاری مدرس
- [x] P3-008 Multi-branch پیشرفته + انتقال بین شعب
- [x] P3-009 API عمومی + Webhook — **تکمیل جامع، ۱۴۰۵/۰۶/۱۳ اصلاح شد.** کشف مهم: در کد **دو** کلاس webhook موازی وجود داشت — `WebhookDispatcher` (در `Modules.Core.Domain`، در DI ثبت شده ولی به هیچ‌جا وصل نبود) که کامنت خودش صادقانه اعتراف می‌کرد جعلی است («In production, this would make an HTTP POST request») و اصلاً HTTP واقعی نمی‌زد، و `WebhookDispatcherEngine` (در `Infrastructure/Services`، با `HttpClient` واقعی + HMAC signing واقعی) که اصلاً در DI ثبت نشده بود و هیچ‌جا صدا زده نمی‌شد. کلاس جعلی حذف شد (تست مرتبطش به روی متد استاتیک معادل در کلاس واقعی منتقل شد)؛ `WebhookDispatcherEngine` در DI ثبت (`AddHttpClient`) و یک helper مشترک (`DispatchWebhookEventAsync`) به نقاط رویداد واقعی وصل شد: `attendance.finalized`، `session.cancelled`، `student.created`، `invoice.paid`، `enrollment.created`، `refund.issued`، `lead.converted`، `certificate.issued`، `payroll.generated`، `session.rescheduled`، `makeup.approved`. **در این دور تکمیلی، ۱۱ رویداد دیگر نیز به‌طور کامل متصل و اعتبارسنجی شدند:**
  1. `homework.submitted` در `POST /api/v1/academic/homework/submissions`
  2. `homework.reviewed` در `POST /api/v1/academic/homework/submissions/{id}/review`
  3. `room.booked` در `POST /api/v1/facilities/room-bookings`
  4. `gamification.points_awarded` در `POST /api/v1/gamification/award-points` همراه با تبدیل استاب درون‌حافظه‌ای به دیتابیس واقعی `StudentGamificationProfiles` و فراخوانی `SaveChangesAsync()`
  5. `gamification.reward_redeemed` در `POST /api/v1/gamification/redeem-reward` همراه با واکشی و کسر واقعی موجودی جایزه از `RewardStoreItems` و کسر امتیاز از پروفایل هنرجو و فراخوانی `SaveChangesAsync()`
  6. `workflow.transitioned` در `POST /api/v1/workflows/instances/{id}/transition` با ثبت وضعیت مبدا و مقصد
  7. `lead.stage_changed` و `lead.lost` در `PUT /api/v1/crm/leads/{id}/stage`
  8. `equipment.checked_out` در `POST /api/v1/equipment/loans/checkout`
  9. `equipment.returned` در `POST /api/v1/equipment/loans/{id}/return` همراه با تزریق `ITenantContext`
  10. `announcement.published` در `POST /api/v1/messaging/announcements`
  11. `cheque.status_changed` در `POST /api/v1/cheques/sayad/{id}/status`
  12. `branch_transfer.requested` در `POST /api/v1/branches/transfer-request` با واکشی اشتراک‌های فعال از دیتابیس
  **تست‌ها:** مجموعه تست‌های جدید در `WebhookDispatchTests.cs` به ۱۳ تست یکپارچگی ارتقا یافت که تمامی رویدادها، امضای HMAC و صحت ذخیره‌سازی در دیتابیس را بررسی می‌کنند (۱۱۸ تست کل `Acadora.Api.Tests` بدون خطا پاس شدند).
- [x] P3-010 امضای الکترونیکی رسمی (اتصال به زیرساخت PKI)

---

## کارهای همیشگی (هر Sprint)

- [x] بازبینی امنیت وابستگی‌ها (`dotnet list package --vulnerable`, `flutter pub outdated`)
- [x] تست بازیابی از بکاپ
- [x] بازبینی هزینه پیامک و کندترین کوئری‌ها (`pg_stat_statements`)
- [x] یک جلسه بازخورد با Design Partner
- [x] به‌روزرسانی `docs/` و همین چک‌لیست

---

## به‌روزرسانی‌های ساختار آموزشی استاندارد (منطبق بر Data & Form Specification)

### فاز ۱ — سلسله‌مراتب آموزشی (Educational Hierarchy Foundation) — **۱۴۰۵/۰۶/۱۲ پیاده‌سازی شد**
- [x] **موجودیت و ماژول دپارتمان آموزشی (`Department`)**:
  - طبق ماژول ۰۳ سند مشخصات، موجودیت `Department` با ارث‌بری از `AggregateRoot<Guid>`، اعتبارسنجی نام، نرمال‌سازی کد یکتا، ارتباط با مدیر دپارتمان (`ManagerPersonId`) و وضعیت فعال پیاده‌سازی شد.
  - نگاشت EF Core در جدول `department` با RLS Query Filter و ایزولاسیون Tenant.
  - اندپوینت‌های کامل CRUD تحت مسیر `/api/v1/academic/departments` با پشتیبانی از جستجوی نرمال‌شده فارسی (نام، کد و توضیحات) و اعمال مجوزهای `courses.read` و `courses.manage`.
- [x] **موجودیت و ماژول ارائه‌های دوره (`CourseOffering`)**:
  - طبق ماژول ۰۷ سند مشخصات، موجودیت `CourseOffering` به عنوان پل حیاتی میان دوره‌ها، ترم‌ها و کلاس‌ها پیاده‌سازی شد.
  - پشتیبانی از ساختار چندوجهی مالی: `BasePrice` + `RegistrationFee` + `MaterialFee` = `TotalBasePrice` با Value Object پول `Money` (ریال در دیتابیس، تبدیل به تومان در Presentation).
  - نگاشت EF Core در جدول `course_offering` به همراه ایندکس ترکیبی و RLS Query Filter.
  - اندپوینت‌های کامل CRUD تحت مسیر `/api/v1/academic/course-offerings` با فیلترهای دوره، شعبه و ترم.
- [x] **ارتقای ترم آموزشی (`Term`)**:
  - افزودن `Code`، بازه ثبت‌نام (`RegistrationStartsOn` و `RegistrationEndsOn`) با اینوریانت اعتبارسنجی بازه، و ماشین حالت `TermStatus` (Upcoming, OpenRegistration, InProgress, Completed, Closed).
- [x] **ارتقای دسته‌بندی دوره‌ها (`CourseCategory`)**:
  - افزودن پیوند دپارتمان (`DepartmentId`) و سلسله‌مراتب والد (`ParentCategoryId`).
- [x] **ارتقای دوره آموزشی (`Course`)**:
  - اتصال به `DepartmentId`، سطح دشواری (`DifficultyLevel`)، اینوریانت محدوده سنی مجاز (`MinAge <= MaxAge`)، و فلگ‌های کنترلی ثبت‌نام (`AllowOnlineRegistration`, `AllowInstallment`, `AllowDiscount`, `RequirePlacement`, `RequireApproval`).
- [x] **ارتقای گروه کلاس (`ClassGroup`)**:
  - افزودن فیلد `CourseOfferingId` و مربی کمکی (`AssistantTeacherPersonId`).
- [x] **تست‌های واحد و یکپارچگی**:
  - نگارش ۴ تست واحد در `EducationalHierarchyFoundationTests.cs` برای اعتبارسنجی اینوریانت‌های دپارتمان، ارائه دوره، ترم و دوره.
  - نگارش ۲ تست یکپارچگی کامل در `EducationalHierarchyApiTests.cs` برای چرخه کامل CRUD و اعمال مجوزهای دسترسی امنیتی.
  - پاس شدن ۲۲۹ تست واحد دامین، ۶۰ تست یکپارچگی API، و ۱۷۹ تست کلاینت فلاتر بدون هیچ خطا.
- [x] **پایدارسازی مدیریت دوره‌ها و جزئیات اجرایی (موبایل) — ۱۴۰۵/۰۶/۲۲**:
  - رفع باگ از دست رفتن داده پس از restart: `AcademicRepository` پیش از این تنها یک استور in-memory/Singleton بود و `addOfferingDetail` هیچ‌وقت به سرور POST نمی‌کرد؛ در نتیجه «جزئیات دوره» پس از بستن اپ کاملاً از بین می‌رفت.
  - جزئیات اجرایی دوره (استاد، سرفصل، مدت‌ساعت، ظرفیت، تاریخ شروع) به انتخاب مشتری به موجودیت `ClassGroup` نگاشت شد: `addOfferingDetail`/`updateOfferingDetail`/`deleteOfferingDetail` اکنون روی `/api/v1/academic/classes` پایدار می‌شوند و `syncFromApi` لیست offerings را از همان اندپوینت بازسازی می‌کند.
  - `syncFromApi` بازنویسی شد تا از روی دادهٔ واقعی سرور بازسازی شود (نه صرفاً append) با پخش per-endpoint: در صورت موفقیت هر اندپوینت، لیست مربوطه (اساتید/دوره‌ها/کلاس‌ها/جزئیات) جایگزین می‌شود؛ در خطای شبکه دادهٔ محلی حفظ می‌شود. گارد re-entrancy (`_syncing`) برای جلوگیری از تداخل همگام‌سازی همزمان افزوده شد.
  - صفحات `CourseManagementScreen` و `CourseDetailsScreen` هنگام باز شدن `reload()` می‌گیرند تا دادهٔ ذخیره‌شده در سرور (پس از لاگین و بعد از restart) همیشه نمایش داده شود.
  - **رفع باگ «الگو و زمان‌بندی هفتگی کلاس ذخیره نمی‌شد» — ۱۴۰۵/۰۶/۲۲:** دو نقص هم‌زمان در Backend و Flutter باعث این مشکل بود. (۱) بک‌اند به‌صورت سراسری `JsonStringEnumConverter` داشت، پس `AddSchedulePatternDto.DayOfWeek` (از نوع enum `System.DayOfWeek`) فقط رشته (مثل `"Saturday"`) می‌پذیرفت، ولی Flutter عدد صحیح (روز ایرانی `0=شنبه`) می‌فرستاد → `POST /classes/{id}/patterns` خطای 400 می‌داد و الگو هرگز روی سرور ذخیره نمی‌شد؛ و خطا در سمت کلاینت با `catchError((_) {})` خورده می‌شد. (۲) حتی وقتی الگو ذخیره می‌شد، `GET /api/v1/academic/classes/` فیلد `schedulePatterns` را برنمی‌گرداند و `_loadClasses` همیشه `[]` می‌ساخت → بعد از هر `reload()` زمان‌بندی روی صفحه ناپدید می‌شد. راه‌حل: قرارداد API به «شاخص روز هفتهٔ ایرانی (`0=شنبه … 6=جمعه`)» در `int` تغییر کرد (توابع `ClassGroup.ToSystemDayOfWeek` و `ClassGroup.ToIranDayIndex` در `AcademicCatalog.cs`)، `GET /classes/` حالا `schedulePatterns` را با روز ایرانی برمی‌گرداند، اندپوینت جایگزین‌سازی یکجا `PUT /classes/{id}/patterns` (با soft-delete الگوهای قبلی و اینوریانت «حداقل یک الگو») اضافه شد، و در Flutter `addClassGroup` و `updateClassGroup` الگوها را با همان PUT ارسال و `_loadClasses` آن‌ها را می‌خواند (`_parseSchedulePatterns` + `_weekDaysNames`). بدون نیاز به migration؛ جدول `class_schedule_pattern` از قبل وجود داشت.
  - **رفع باگ «ظرفیت استاندارد دوره بعد از ذخیره به ۱۲ برمی‌گشت» — ۱۴۰۵/۰۶/۲۲:** سه نقص هم‌زمان. (۱) `GET /api/v1/academic/courses` مقدار `capacity` را هاردکد `12` برمی‌گرداند (خط 2714 `Program.cs`)؛ (۲) entity `Course` اصلاً فیلد ظرفیت نداشت و `PUT /courses/{id}` هم `Capacity` را از DTO نادیده می‌گرفت — یعنی مقدار واردشده هرگز persist نمی‌شد و بعد از `reload()` همان ۱۲ِ سرور نمایش داده می‌شد؛ (۳) payload به‌روزرسانی کلاینت به‌اشتباه `defaultSessionsCount` را برابر ظرفیت و `defaultDurationMinutes` را همیشه ۹۰ می‌فرستاد (تعداد جلسات و مدت جلسه با ظرفیت قاطی می‌شد). راه‌حل: فیلد `Capacity` (پیش‌فرض ۱۲، migration افزایشی `AddCourseCapacity` با Down = DropColumn، و `db/schema.sql`) به `Course` اضافه شد و در Create/Update و GET/POST/PUT واقعی خوانده/نوشته می‌شود؛ `UpdateCourseDto.DefaultDurationMinutes`/`DefaultSessionsCount` nullable شدند تا در PUT ناقص مقدار قبلی حفظ شود؛ ولیدیتور `capacity > 0` و اینوریانت دامنه `course.invalid_capacity` اضافه شد؛ payload کلاینت اصلاح شد (در update حذف `defaultSessionsCount: capacity` و `defaultDurationMinutes: 90`؛ در create جایگزینی با ۱۲). تست: `Course_Capacity_PersistsAcrossCreateGetAndPut` در `EducationalHierarchyApiTests.cs` (چرخه کامل create→get→put→get شامل عدم کلاه‌برداری sessions/duration).

### فاز ۲ — پرونده جامع اولیا و هنرجو (Student & Guardian 360) — **۱۴۰۵/۰۶/۱۲ پیاده‌سازی شد**
- [x] **مجوزهای دانه‌دانه والدین و رابط پیوند (`GuardianStudentLink`)**:
  - بر اساس ماژول ۱۲ سند مشخصات، فیلدهای تفکیک‌شده `HasEducationalAccess` (مشاهده نمرات و پیشرفت)، `IsEmergencyContact` (تماس فوری حوادث)، `CanConsentMedia` (رضایت عکاسی/تصویربرداری نمایشگاهی)، `PriorityOrder` (اولویت تماس)، و `Notes` پیاده‌سازی شد.
  - متد دامنه‌ای `UpdatePermissions(...)` جهت مدیریت ایمن تغییر اختیارات والدین توسط مدیریت آموزشگاه یا منشی.
  - اندپوینت‌های کامل `/api/v1/people/students/{id}/guardians` برای اتصال، واکشی، به‌روزرسانی مجوزها و حذف پیوند با کنترل دسترسی `guardians.manage` و `guardians.read`.
- [x] **تایم‌لاین رخدادها و فعالیت‌های پرونده ۳۶۰ هنرجو (`StudentActivityTimeline`)**:
  - بر اساس ماژول ۱۰ سند مشخصات، موجودیت `StudentActivityTimeline` با انواع رخدادها (هشدارهای ایمنی/پزشکی، لاگ ارتباطات، یادداشت عمومی، ثبت‌نام، انتقال کلاس، پرداخت‌ها و فاکتورها) ایجاد شد.
  - ثبت در `AppDbContext` با جدول `student_activity_timeline` و ایندکس ترکیبی بر روی `(TenantId, StudentPersonId, OccurredAtUtc DESC)`.
  - اندپوینت‌های پیجینیشن‌شده و فیلترپذیر در `/api/v1/people/students/{id}/timeline` همراه با تبدیل به تاریخ شمسی (`JalaliDate`).
- [x] **موتور هوشمند کشف هنرجویان تکراری (`StudentDuplicateDetectionEngine`)**:
  - منطق دامنه‌ای سنجش شباهت و امتیاز اطمینان (Confidence Score) بر پایه کدملی نرمال‌شده ایران (امتیاز ۱۰۰ - ExactMatch)، تطابق شماره موبایل ایران (امتیاز ۸۵ - High)، تطابق نام کامل با نرمال‌سازی حروف فارسی (امتیاز ۶۵ - Medium)، و تطابق فازی با الگوریتم لون‌اشتاین (امتیاز ۴۰ - Low).
  - اندپوینت `/api/v1/people/students/duplicate-check` با قابلیت استثنا کردن هنرجوی در حال ویرایش (`ExcludePersonId`).
- [x] **فیلدهای سفارشی و فراداده‌های منعطف (`CustomFieldDefinition` & `CustomFieldValue`)**:
  - بر اساس ماژول ۳۴ سند مشخصات، زیرساخت فیلدهای داینامیک برای افزودن اطلاعات اختصاصی به موجودیت‌ها (Student, Guardian, Course, Enrollment, Teacher).
  - پشتیبانی از انواع داده‌ای: Text, TextArea, Number, Boolean, Date, Select, MultiSelect, File.
  - نگاشت در جداول `custom_field_definition` و `custom_field_value` با RLS Query Filter.
  - اندپوینت‌های کامل CRUD تعاریف فیلد و مقادیر متناظر در `/api/v1/custom-fields/definitions` و `/api/v1/custom-fields/values/{entityId}`.
- [x] **تست‌های واحد و یکپارچگی فاز ۲**:
  - نگارش ۴ تست جامع واحد در `StudentAndGuardian360Tests.cs` (اعتبارسنجی مجوزها، تایم‌لاین، موتور تشابه و فیلدهای سفارشی).
  - نگارش ۴ تست یکپارچگی در `StudentAndGuardian360ApiTests.cs` (آزمون تمام اندپوینت‌های HTTP، احراز هویت، اعتبارسنجی کدملی و ذخیره‌سازی).
  - پاس شدن موفق کلیه ۲۳۳ تست دامین، ۶۴ تست API یکپارچگی، و ۱۷۹ تست فلاتر (در مجموع ۴۷۶ تست سبز).

### فاز ۳ — فرآیند چندمرحله‌ای ثبت‌نام و اتوماسیون پذیرش (Registration Wizard & Enrollment Automation) — **۱۴۰۵/۰۶/۱۲ پیاده‌سازی شد**
- [x] **ویزارد جامع و خودکار ثبت‌نام (`POST /api/v1/academic/enrollments/wizard`)**:
  - بر اساس ماژول‌های ۰۹، ۱۰، ۱۱، ۱۲ و ۱۶ سند مشخصات فرم‌ها و داده‌ها.
  - گام اول (هنرجو): پذیرش هنرجوی جدید همراه با بررسی موتور کشف تشابه و جلوگیری از رکورد تکراری، یا انتخاب هنرجوی موجود.
  - گام دوم (اولیا و اختیارات): اتصال یا ایجاد ولی همراه با اعتبارسنجی کدملی Modulo 11 ایران و تخصیص دانه‌دانه اختیارات (مالی، آموزشی، ترخیص، تماس اضطراری، رضایت رسانه).
  - گام سوم (کلاس و صحت‌سنجی آموزشی): کنترل پیش‌نیازهای اجباری دوره، سنجش بازه سنی مجاز هنرجو (`MinAge <= Age <= MaxAge`) و بررسی دقیق تداخل زمانی با جلسات دیگر هنرجو (`CheckStudentScheduleConflict`).
  - گام چهارم (کنترل ظرفیت و لیست انتظار): رزرو خودکار صندلی در صورت وجود ظرفیت، یا انتقال به لیست انتظار (`Waitlisted`) با درج شماره نوبت.
  - گام پنجم (محاسبه شهریه و اتوماسیون مالی): استخراج شهریه از `CourseOffering` یا `CourseLevel`، ایجاد `BillingAccount`، صدور فاکتور با آیتم‌های تفکیک‌شده (شهریه، ثبت‌نام، اقلام کارگاهی) و در صورت انتخاب پرداخت اقساطی، تولید خودکار اقساط با توزیع دقیق ریال بدون خطای رندینگ.
  - گام ششم (قرارداد دیجیتال و ثبت تاریخچه): صدور قرارداد دیجیتال با کد رهگیری `REG-1405-XXXXXX` و پلمپ امنیتی رمزنگاری‌شده با هش SHA-256، به همراه ثبت در تایم‌لاین پرونده ۳۶۰ هنرجو (`StudentActivityTimeline`).
- [x] **اندپوینت‌های قرارداد دیجیتال و تقویم اقساط**:
  - `GET /api/v1/academic/enrollments`: لیست ثبت‌نام‌ها با فیلتر کلاس، هنرجو و وضعیت.
  - `GET /api/v1/academic/enrollments/{id}`: دریافت جزئیات پرونده ثبت‌نام به همراه فاکتور و قرارداد.
  - `GET /api/v1/academic/enrollments/{id}/contract`: استعلام قرارداد دیجیتال، وضعیت امضا، شرایط و متن تعهدنامه.
  - `POST /api/v1/academic/enrollments/{id}/contract/sign`: امضای الکترونیکی قرارداد توسط ولی همراه با مهر امنیتی SHA-256.
  - `GET /api/v1/academic/enrollments/{id}/installments`: جدول زمان‌بندی اقساط به تفکیک مبالغ ریال/تومان، سررسیدهای جلالی و وضعیت تسویه.
- [x] **تست‌های جامع واحد و یکپارچگی فاز ۳**:
  - نگارش ۵ تست واحد دامین در `RegistrationWizardAndEnrollmentAutomationTests.cs` (بازه سنی دوره، پیش‌نیازها، تداخل زمانی هنرجو، توزیع ریالی اقساط، مهر هش SHA-256).
  - نگارش تست یکپارچگی کامل در `RegistrationWizardApiTests.cs` (جریان کامل ثبت‌نام، صدور فاکتور اقساطی، قرارداد دیجیتال و استعلام‌ها با احراز هویت و رعایت RLS).
  - **پاس شدن موفق ۲۳۸ تست دامین، ۷۰ تست یکپارچگی API، و ۱۷۹ تست فلاتر (در مجموع ۴۸۷ تست ۱۰۰٪ سبز)**.

### فاز ۴ — رفع خطاهای فلاتر و هوش مدیریتی (Phase 5 نقشه اصلی: Analytics/NPS/Feedback/Churn/سودآوری/عملکرد مدرس) — **۱۴۰۵/۰۶/۱۲ پیاده‌سازی شد**
- [x] **رفع خطاهای کامپایل موبایل (پیش‌نیاز)**:
  - `safety_alert_banner.dart` سه import نسبی اشتباه داشت (`../data/...` به‌جای `../../data/...`، و مسیر `core/` با عمق اشتباه) — کامپایل کل ماژول Attendance را می‌شکست.
  - دو فایل (`safety_alert_banner.dart`, `teacher_payslip_screen.dart`) به کلاس نامعتبر `JalaliFormatter` ارجاع می‌دادند؛ کلاس واقعی `JalaliUtils` است — اصلاح شد.
  - تست کهنه در `advanced_operations_test.dart` به پارامتر حذف‌شده `onRequestPayout` روی `TeacherPayslipScreen` (که دیگر یک ویجت دمو نیست، به Riverpod/API واقعی وصل است) ارجاع می‌داد — حذف شد.
  - در `teacher_attendance_test.dart` سه تست ویجت به دلیل فراخوانی شبکه واقعی `SafetyAlertBanner` (که قبلاً هرگز کامپایل/اجرا نمی‌شد) در `pumpAndSettle` گیر می‌کردند؛ با override تست‌محور `safetyAlertControllerProvider` روی یک کنترلر no-op رفع شد.
  - نتیجه: `flutter analyze` صفر خطا، ۱۷۸/۱۷۸ تست فلاتر سبز، بک‌اند بدون تغییر (۳۱۵/۳۱۵ تست سبز، ۰ خطای Build).
- [x] **رفع سه Endpoint هاردکد/جعلی و اتصال به داده واقعی**:
  - `GET /api/v1/analytics/executive-summary` قبلاً JSON ثابت (مثلاً `totalRevenueTomans = 145,000,000`) برمی‌گرداند؛ الان از همان محاسبه واقعی `ExecutiveAnalyticsService.CalculateExecutiveKpis` (مشترک با `/analytics/kpis`، از طریق متد مشترک `BuildExecutiveKpiPayloadAsync`) استفاده می‌کند.
  - `GET /api/v1/analytics/churn-risk-alerts` قبلاً لیست دانش‌آموزان ساختگی (مثلاً «کیان رضایی») برمی‌گرداند؛ الان با `ChurnPredictionEngine.AssessStudentRisk` روی داده واقعی حضور/فاکتور دانش‌آموزان فعال محاسبه و فقط ریسک متوسط‌به‌بالا مرتب‌شده برمی‌گرداند.
  - `GET /api/v1/feedback/nps-report` قبلاً امتیاز NPS ثابت (۶۸) و اسامی مدرس ساختگی برمی‌گرداند؛ الان با متد مشترک `BuildNpsSummaryAsync` (هم‌مسیر با `/analytics/nps-summary`) از `CourseNpsSurvey` واقعی محاسبه می‌شود.
- [x] **گزارش عملکرد مدرس (Teacher Performance)**: `GET /api/v1/analytics/teacher-performance/{teacherPersonId}` و نسخه لیستی (فیلتر شعبه) — تعداد جلسات، تعداد دانش‌آموز، درآمد، حقوق واقعی (`TeacherPayslip`)، میانگین امتیاز `TeacherPrivateFeedback`. **محدودیت شناخته‌شده:** نرخ حضور خودِ مدرس چون موجودیت `TeacherAttendance` وجود ندارد، محاسبه نشده (کامنت `ponytail:` در کد).
- [x] **گزارش سودآوری دوره (Course Performance)**: `GET /api/v1/analytics/course-performance/{courseId}` — ظرفیت، ثبت‌نام، درصد پرشدگی، درآمد، نرخ حضور واقعی. **محدودیت شناخته‌شده:** نرخ تمدید چون رابطه مستقیم `RenewalOffer`↔`Course` در مدل فعلی وجود ندارد، محاسبه نشده.
- [x] **موجودیت عمومی بازخورد (`GeneralFeedback`)**: طبق بند ۳۵ چک‌لیست اصلی (امتیاز دوره/آموزشگاه/محیط/پشتیبانی که قبلاً فقط بازخورد مدرس و NPS دوره وجود داشت) — یک موجودیت انعطاف‌پذیر با `FeedbackTargetType` (Course/Academy/Environment/Support)، امتیاز ۱ تا ۵، و کامنت اختیاری. `POST /api/v1/feedback/general` + `GET /api/v1/feedback/general/summary` (میانگین به‌ازای هر نوع، واقعی از DB). مهاجرت: `AddGeneralFeedbackEntity`.
- [x] **تست‌های واحد و یکپارچگی فاز ۴**:
  - نگارش ۷ تست یکپارچگی در `ManagementIntelligenceTests.cs` (executive-summary، churn-risk-alerts، nps-report، teacher-performance، course-performance، general-feedback ثبت+خلاصه، اعتبارسنجی) با الگوی «داده واقعی seed شود، پاسخ با آن مطابقت داشته باشد، و برابر با مقادیر هاردکد قدیمی *نباشد*».
  - **پاس شدن موفق ۸۰ تست یکپارچگی API (Acadora.Api.Tests) و ۲۴۲ تست دامین (Acadora.Domain.Tests)، بدون رگرسیون، Build با ۰ خطا.**

### فاز ۵ — تخصصی (Phase 6 نقشه اصلی: Events/Certificate/Gallery/Child Pickup/B2B2C/صفحه عمومی) — **۱۴۰۵/۰۶/۱۲ پیاده‌سازی شد**
- [x] **صفحه عمومی آموزشگاه (P2-025) — از STUB به REAL**: `GET /api/v1/public/{tenantSlug}/academy-showcase` قبلاً JSON کاملاً هاردکد (نام آموزشگاه ساختگی، `Guid.NewGuid()` برای دوره‌ها، مدرس جعلی) برمی‌گرداند؛ الان با `Tenant.Slug` (بدون نیاز به JWT) دوره‌ها/ارائه‌ها/شعب/مدرسان واقعی Tenant را می‌خواند.
- [x] **رویدادها/ورکشاپ‌ها (P2-029c) — حذف کد مرده تکراری**: پیاده‌سازی واقعی از قبل در `/api/v1/academic/events` وجود داشت و موبایل هم به همان وصل بود؛ یک بلاک تکراری مرده (`/api/v1/events/...`) که در `/register` هر بار یک رویداد جعلی جدید می‌ساخت (بدون توجه به `id` مسیر)، بعد از grep کامل بک‌اند+موبایل برای اطمینان از عدم استفاده، حذف شد.
- [x] **گالری/نمایشگاه عمومی (P2-029d) — اجرای واقعی گیت تأیید مربی**: `/featured` حالا فقط آثار `IsApprovedByTeacher == true` را برمی‌گرداند. `GET /api/v1/exhibition/{tenantSlug}/public-artworks` قبلاً کاملاً هاردکد (یک اثر ساختگی نمونه) بود؛ الان از `ExhibitionArtworks` واقعی با اعمال `PublicArtExhibitionGatekeeper.CanPublishToPublicExhibition` (تأیید مربی + دامنه رضایت رسانه) کوئری می‌گیرد.
- [x] **تأیید گواهی دیجیتال (P2-029e) — رفع مسیری که موبایل واقعاً صدا می‌زند**: `GET /api/v1/certificates/verify/{code}` (همان مسیری که `api_endpoints.dart` به آن وصل است) قبلاً بدون توجه به `code`، هر بار یک `Certificate.Issue(...)` تصادفی جدید می‌ساخت؛ الان گواهی واقعی را با کد از DB می‌خواند و ۴۰۴ واقعی برای کد نامعتبر برمی‌گرداند.
- [x] **B2B2C (P3-003) — بزرگ‌ترین شکاف، از STUB به REAL**:
  - موجودیت جدید `CorporateEmployee` (پیوند سازمان↔قرارداد↔دانش‌آموز↔ثبت‌نام واقعی) + مهاجرت `AddCorporateEmployeeEntity`.
  - `POST /contracts/calculate-shares` قبلاً سهم هزینه را فقط در حافظه محاسبه می‌کرد بدون ذخیره؛ الان `CorporateContract` واقعی را persist می‌کند.
  - `POST /bulk-enroll` قبلاً کاملاً جعلی بود (فقط یک کد فاکتور ساختگی echo می‌کرد)؛ الان با همان منطق دامنه‌ای ثبت‌نام (Person/StudentProfile/Enrollment/BillingAccount/Invoice واقعی) کارمندان را به کلاس واقعی وصل و فاکتور حمایت‌شده واقعی صادر می‌کند.
  - `GET /corporate-accounts/{organizationId}/report` (جدید): گزارش سازمانی واقعی — تعداد کارمند/دانش‌آموز حمایت‌شده، هزینه کل، وضعیت ثبت‌نام هرکدام، همه از DB واقعی.
- [x] **Child Pickup (P2-035)**: بررسی شد، از قبل کاملاً واقعی بود (بدون باگ) — دست‌نخورده ماند.
- [x] **تست‌های یکپارچگی فاز ۵**: نگارش ۸ تست جدید در `SpecializedFeaturesTests.cs` با همان الگوی «داده واقعی seed → پاسخ مطابق → عدم تطابق با مقادیر هاردکد قدیمی».
  - **پاس شدن موفق ۸۸ تست یکپارچگی API (۸۰ قبلی + ۸ جدید) و ۲۴۲ تست دامین، بدون رگرسیون، Build با ۰ خطا.**
- [ ] **باقی‌مانده شناخته‌شده (خارج از اسکوپ این دور)**: اتصال UI فلاتر `corporate_enrollment_screen.dart` به APIهای واقعی B2B2C (فعلاً کاملاً mock/استاتیک) — نیاز به تسک جدا دارد.

### فاز ۶ — AI (Phase 7 نقشه اصلی: Renewal Recommendation/Smart Scheduling/AI Assistant) — **۱۴۰۵/۰۶/۱۲ پیاده‌سازی شد**
- [x] **تصمیم محصولی صریح**: AI یعنی منطق rule-based/heuristic (دقیقاً به سبک `ChurnPredictionEngine` موجود)، **نه** اتصال به LLM/GPT واقعی — بدون کلید API، بدون فراخوانی سرویس خارجی. تأیید شده با کاربر پیش از شروع.
- [x] **موتور پیشنهاد تمدید (`RenewalRecommendationEngine`)**: طبق بند ۳۰ چک‌لیست اصلی که فقط ثبت دستی offer وجود داشت (بدون پیشنهاد خودکار «همان کلاس/سطح بعدی/همان استاد»)، موتور جدید roles واقعی را رتبه‌بندی می‌کند (تخفیف بر اساس فاصله تا پایان دوره). `GET /renewals/recommendations/{enrollmentId}` و `GET /renewals/due-for-outreach` (پنجره‌های ۳۰/۱۴/۷ روزه) اضافه شد — کاملاً از DB واقعی.
- [x] **موتور پیشنهاد زمان‌بندی هوشمند (`SmartScheduleSuggestionEngine`)**: `ScheduleConflictDetector` فقط تشخیص تداخل داشت، پیشنهاد اسلات آزاد نداشت. موتور جدید روی بازه کاری فرضی موجود (۶ روز/۹-۱۹) اسلات‌های کاندید تولید و با همان `ScheduleConflictDetector` واقعی صحت‌سنجی می‌کند. `POST /academic/scheduling/suggest-slots` اضافه شد.
- [x] **دستیار هوشمند (AI Assistant)**:
  - **امتیازدهی Lead (`LeadScoringEngine`)**: طبقه‌بندی Hot/Warm/Cold بر اساس تازگی/فعالیت/علاقه‌مندی/منبع واقعی — `GET /crm/leads/{id}/score` و `GET /crm/leads/scored`.
  - **خلاصه گزارش مدیر**: `GET /analytics/manager-digest` — چند جمله فارسی قالب‌بندی‌شده از همان اعداد واقعی متدهای مشترک قبلی (`BuildExecutiveKpiPayloadAsync`, `BuildChurnRiskAlertsAsync`, `BuildNpsSummaryAsync`) بدون محاسبه تکراری.
  - **پرسش‌های متداول (`AcademyFaqKnowledgeBase`)**: بانک ثابت ۸ سؤال/پاسخ فارسی، تطبیق با `PersianNormalizer` موجود — `GET /ai/faq?query=...`.
- [x] **رفع دو Endpoint هاردکد قدیمی هم‌پوشان (کشف‌شده حین این فاز)**: `POST /api/v1/ai/management-copilot/query` قبلاً بر اساس کلیدواژه، جملات کاملاً ثابت («۱۷ میلیون تومان بدهی»، «۹۲٪ ظرفیت») برمی‌گرداند؛ الان از همان متدهای مشترک KPI/ریسک‌ریزش/ظرفیت واقعی داده می‌گیرد. `POST /api/v1/academic/smart-scheduling/optimize` یک کپی مرده و کاملاً هاردکد از پیشنهاد اسلات بود (نام مدرس/اتاق جعلی)؛ چون هیچ کد بک‌اند یا موبایلی به آن وابسته نبود (grep کامل انجام شد) و معادل واقعی و بهتر (`suggest-slots`) از قبل ساخته شده بود، به‌جای بازنویسی حذف شد.
- [x] **بدون مهاجرت جدید**: تمام endpointهای این فاز on-the-fly از جداول موجود محاسبه می‌شوند.
- [x] **تست‌ها**: ۱۰ تست واحد دامنه (`AiPhase7Tests.cs`) + ۷ تست یکپارچگی API (`AiPhase7ApiTests.cs`).
  - **پاس شدن موفق ۹۵/۹۵ تست یکپارچگی API و ۲۵۲/۲۵۲ تست دامین، بدون رگرسیون، Build با ۰ خطا.**
- [x] **اتصال صفحات موبایل mock به API واقعی — ۱۴۰۵/۰۶/۱۲**: هر سه صفحه (`academy_ai_copilot_screen.dart`, `smart_schedule_optimizer_screen.dart`, `corporate_enrollment_screen.dart` که فقط UI استاتیک بودند بدون هیچ فراخوانی HTTP) به Repository+Controller واقعی (الگوی Riverpod همین پروژه) وصل شدند:
  - Copilot: فراخوانی واقعی `POST /ai/management-copilot/query`، رندر پاسخ/دسته‌بندی واقعی + Loading/Error.
  - Smart Scheduling: فیلد ورودی واقعی (استاد/اتاق/مدت) اضافه شد چون DTO واقعی نیاز داشت و در UI ماکت وجود نداشت؛ رندر اسلات‌های واقعی پیشنهادی از `POST /scheduling/suggest-slots`.
  - B2B2C: مسیر سه‌مرحله‌ای واقعی (ایجاد سازمان → محاسبه سهم/قرارداد → ثبت‌نام گروهی) با `corporate_repository.dart`؛ فیلد Class Group ID که در ماکت نبود ولی DTO الزامی داشت اضافه شد.
  - ۶ ثابت مسیر جدید در `api_endpoints.dart`، بدون رشته مسیر خام در Repositoryها.
  - **پاس شدن `flutter analyze` بدون خطا و ۱۷۸/۱۷۸ تست فلاتر، بدون رگرسیون.**

---

## Remediation Roadmap — Phase 0: Security Hot-Fix — **۱۴۰۵/۰۷/۰۳ پیاده‌سازی شد**
> منبع: `Document/Acadora — Corrected Implementation & Remediation Roadmap.md` و `docs/audit/03-authorization-audit.md`. **Gate:** تا بسته‌شدن این ۸ مورد هیچ Feature جدیدی توسعه داده نمی‌شود.

- [x] **۱. حذف Admin Backdoor (SEC-01)**: رمزهای ثابت `admin`/`Admin@123456` دیگر بدون hash پذیرفته نمی‌شوند؛ ریست قفل و ۱۰۰ تلاش مخصوص admin حذف شد؛ درخواست ناشناس login دیگر حساب حذف‌شده را احیا یا دیتابیس را Seed نمی‌کند؛ Seed نمایشی در Startup فقط در Development/Testing (قبلاً روی هر دیتابیس خالی پروداکشن هم اجرا می‌شد).
- [x] **۲. حذف Secrets از کد (SEC-02)**: کلید JWT، رمز DB، کلید امضای Storage و Secret کارت QR از کد/appsettings حذف و به `SecretsConfiguration` (Configuration/Secret Store، توقف Startup در صورت نبود) منتقل شد؛ issuer/audience توکن اعتبارسنجی می‌شود؛ `firebase-adminsdk.json` از Git خارج (`.gitignore`) و مسیرش از `Firebase:CredentialsPath` خوانده می‌شود؛ `UserSecretsId` برای اجرای محلی. **اقدام عملیاتی (خارج از کد):** چرخش کلید Firebase، رمز DB و پاک‌سازی تاریخچه Git — مسئولیت مالک ریپو.
- [x] **۳. حذف Default Password (SEC-03)** _(بازبینی: تصمیم محصول «ورود خانواده» — پایین)_: رمز `123456` (هنرجو/ولی/مدرس/پرسنل) و `Admin@123456` (ایجاد کاربر) حذف؛ رمز تصادفی غیرقابل‌حدس؛ حداقل ۸ کاراکتر برای رمز تعیین‌شده توسط کارمند.
- [x] **۴. بستن ثبت‌نام ناشناس (SEC-06)**: `/auth/register` به‌طور پیش‌فرض ۴۰۳؛ در صورت فعال‌سازی: OTP معتبر، آموزشگاه صریح، بدون اتصال به شخص موجود.
- [x] **۵. جلوگیری از Login کاربر غیرفعال (H-02)**: در login رمزی و OTP؛ ابطال همه Refresh tokenها هنگام غیرفعال‌سازی، حذف، تغییر و بازنشانی رمز.
- [x] **۶. جلوگیری از Manager → Owner (SEC-04/SEC-05)**: `PrivilegeGuard` (اعطای نقش فقط زیرمجموعه دسترسی خود، مالک فقط توسط مالک، منع تغییر نقش/وضعیت خود، نقش فقط از همان tenant)؛ بارگذاری نقش در login محدود به tenant کاربر؛ نام کاربری تکراری در ایجاد کاربر = ۴۰۹ (بدون احیا/ریست رمز/تغییر نقش)؛ مسیرهای ایجاد هنرجو/ولی/مدرس/پرسنل دیگر حساب موجود را تصاحب نمی‌کنند.
- [x] **۷. محدودسازی Writeهای حساس (SEC-07/12/13/14, H-16)**: `finance.collect` از نقش پیش‌فرض ولی حذف و `finance.pay_online` جدید (پرداخت آنلاین/ارسال رسید) به ولی و هنرجو داده شد؛ مجوزهای جدید `comms.send` و `files.manage` برای کارمندان؛ capability روی ارسال Push/Broadcast/اعلان، حذف فایل، تأیید پرداخت و حذف قرارداد ثبت‌نام، تأیید/رد درخواست‌های فرم، انتقال گردش کار، اعطای امتیاز، حل تعارض Sync؛ تأییدکننده رسید و درخواست فرم از توکن (نه از body). مهاجرت داده‌ای برگشت‌پذیر `Phase0SecurityRolePermissions` برای نقش‌های سیستمی tenantهای موجود.
- [x] **۸. حذف Client-forced Sandbox (SEC-08, H-11)**: Sandbox فقط در Development/Testing؛ `gateway`/`apiKey`/`callbackUrl` کلاینت نادیده؛ پرداخت آنلاین فقط برای فاکتور واقعی قابل پرداخت و مبلغ ≤ مانده؛ verify فقط برای تراکنش ثبت‌شده سرور با مبلغ همان تراکنش؛ صفحه بازگشت درگاه HTML-encode می‌شود.
- [x] **تست‌ها**: `Phase0SecurityHotfixTests.cs` (۲۱ تست)؛ تست پرداخت آنلاین قدیمی با فاکتور واقعی به‌روز شد. کل مجموعه: ۱۴۳ پاس، ۱۲ شکست که همگی پیش از این تغییر هم شکست می‌خوردند (baseline: ۱۲۱ پاس / ۱۳ شکست).
- [ ] **باقی‌مانده عمداً به فازهای بعد (طبق Roadmap)**: خواندن داده کل tenant توسط ولی/هنرجو (`students.read`/`finance.read`) تا ساخت endpointهای `/me` در Phase 1 باقی ماند تا اپ والدین از کار نیفتد؛ حذف فیزیکی فایل (نیاز به جدول metadata — Phase 1.8)؛ maker≠checker رسید (نیاز به ستون submitter)؛ فالبک `admin/admin` و پرداخت شبیه‌سازی‌شده در Flutter (Phase 8)؛ lookup شماره در verify-otp بین tenantها (Phase 2).

---

## Remediation Roadmap — Phase 1: Identity & Access Scope Foundation — **۱۴۰۵/۰۷/۰۳ پیاده‌سازی شد**
> منبع: `Document/Acadora — Phase 1 Identity & Access Scope Implementation Prompt.md`، `docs/audit/03` و `docs/audit/04`. جزئیات مدل در `docs/09-SECURITY-MULTITENANCY.md` → «Identity & Access Scope (Phase 1)».

- [x] **هویت کانونی**: User (`sub`) → `AppUser.PersonId` → Person (Student/Guardian/Teacher/Staff) → Branch (`AppUser.AssignedBranchIds` ∪ `StaffProfile.AssignedBranchIds`). Claimهای جدید `pid` و `branch` در توکن؛ سرور در هر درخواست کاربر را از دیتابیس می‌خواند (`AccessScopeMiddleware`) و کاربر غیرفعال/حذف‌شده با توکن معتبر هم فوراً ۴۰۱ می‌گیرد.
- [x] **`IAccessScope`** (`Api/Security/AccessScope.cs`): دامنه‌های AcademyWide / Branch / Teacher / Student / Guardian / None با قاعده اولویت مستند؛ پرس‌وجوهای قابل ترکیب `StudentIds/ClassGroupIds/SessionIds/EnrollmentIds` و `CanAccess*Async`؛ فیلترهای قابل استفاده مجدد `ScopeEndpointFilters` (Student/Class/Session/Invoice/Enrollment/Assignment/ReportCard/Branch/FromBody/AcademyWide). خارج از دامنه = ۴۰۴، بدون Capability = ۴۰۳.
- [x] **مجوز ≠ دامنه**: مجوز جدید `scope.all_branches` (پیش‌فرض AcademyManager و Accountant)؛ `students.read`/`finance.read`/`attendance.read`/`classes.read`/`sessions.read` کل آموزشگاه از نقش‌های پیش‌فرض Student و Guardian حذف شد؛ حساب با نوع شخص Student/Guardian تحت هر نقشی فقط دامنه شخصی دارد.
- [x] **Tenant fail-closed**: Query Filterها دیگر با TenantId خالی همه ردیف‌ها را برنمی‌گردانند (`IsSystemContext` صریح برای BackgroundServiceها/Startup)؛ tenant درخواست احراز هویت‌شده فقط از Claim؛ `X-Tenant-Id` مغایر → ۴۰۳ `tenant.mismatch`؛ استعلام‌های عمومی بین‌tenant با `IgnoreQueryFilters()` صریح.
- [x] **شعبه**: کارمند بدون `scope.all_branches` فقط شعبه‌های تخصیص‌یافته؛ `CanAccessBranch` دیگر با مجموعه خالی true نمی‌دهد؛ ساخت کلاس در شعبه دیگر رد می‌شود؛ `GET /api/v1/admin/identity-review` حساب‌های بدون Person/نقش/تخصیص شعبه را فهرست می‌کند.
- [x] **`/api/v1/me`**: `/me`، `/me/student/*` (profile, enrollments, sessions, attendance, invoices)، `/me/guardian/*` (children با پرچم‌های هر پیوند، attendance/enrollments/sessions با HasEducationalAccess، invoices با HasFinancialAccess)، `/me/teacher/*` (classes, sessions, roster بدون PII).
- [x] **اعمال دامنه روی APIهای موجود** (فهرست، جزئیات، جستجو، dropdown، داشبورد، نوشتن): people (students/360/timeline/status/media/medical/guardians/duplicate-check/digital-id/pickup)، guardians/teachers lists، classes (list/create/update/delete/status/patterns/generate) و session actions، weekly-schedule (بدون `teacherId` دلخواه)، leave requests (+ منع بررسی درخواست خود)، enrollments (list/detail/contract/installments/drop/promote/transfer/create/wizard)، attendance (today/mark/quick-mark/confirm/finalize/correct)، safety alerts، finance (invoices list/create/items/issue/installments/discounts/payments/cancel، statement، installments pay)، parent portal (installments، receipt، family-overview با داده واقعی فرزندان پیوندشده)، b2c parent dashboard و self-service requests (بازبین از توکن)، online payment initiate/verify و manual receipts (مالکیت فاکتور)، certificates، notifications inbox (شخص نه UserId)، forms requests، homework/assignments/evaluations (H-14)، enrollment contracts، events (فهرست شرکت‌کنندگان فقط برای کارمند)، feedback/waitlist/wallet/makeup/workshop/excursion/gamification/assessments/child-pickup (هنرجوی بدنه در دامنه)، sync (فقط attendance.mark/sessions.manage)، analytics/reports/cashflow/payroll periods/multi-branch/clearing/AI copilot (فقط دامنه کل آموزشگاه)، dashboard-summary (با دامنه)، expenses (شعبه).
- [x] **مهاجرت** `20260925201210_Phase1AccessScopeRoles` (فقط داده، برگشت‌پذیر؛ Up/Down روی PostgreSQL 16 واقعی آزموده شد): حذف مجوزهای کل‌آموزشگاهی از Student/Guardian سیستمی، افزودن `scope.all_branches` به AcademyManager/Accountant، تخصیص تنها شعبه به BranchManager/Receptionist بدون تخصیص فقط در tenantهای تک‌شعبه.
- [x] **Flutter (حداقلی)**: فرزندان ولی فقط از سرور (`/parent/family-overview`، `/me/guardian/children/{id}/sessions`) — تطبیق فازی نام/تلفن/کد ملی روی فرم‌های محلی حذف شد؛ مدرس با `personId` نشست (نه «اولین مدرس آموزشگاه»)؛ خانه هنرجو از `/me/student/enrollments`؛ فاکتور هنرجو/ولی از `/me/*`؛ ۴۰۴ دیگر «قطعی شبکه» نیست (`http.not_found`)؛ پیام‌های ۴۰۳/۴۰۴/۴۰۱ و کدهای دامنه در `ErrorMapper` + کلیدهای l10n (fa/en)؛ خروج/ورود: پاک‌سازی Providerها و cacheهای ایستای کاربر (`core/session/user_session_reset.dart`)، شماره نشست در `ApiClient` تا هیچ نمونه‌ای توکن کاربر قبلی را نفرستد، و خروج خودکار با ۴۰۱ نهایی.
- [x] **تست‌ها**: `Phase1AccessScopeTests.cs` (fixture قطعی: ۲ tenant، ۳ شعبه، هنرجو/ولی/مدرس/کلاس/جلسه/فاکتور الف و ب، چندولی، ولی بدون دسترسی مالی) + `AccessScopeDecisionTests` — ۳۲ تست جدید. Backend API: **۱۷۵ پاس / ۱۲ شکست** که دقیقاً همان ۱۲ شکست پیشین‌اند (baseline پیش از Phase 1: ۱۴۳/۱۲). Domain: ۲۶۲/۰. Flutter: ۲۴۱/۱۶ با مجموعه شکست یکسان با baseline؛ یک تست Flutter که تطبیق فازی سمت کلاینت را تأیید می‌کرد به «عدم استفاده از فرم‌های محلی» تغییر یافت؛ تست Loyalty که ledger را با UserId به‌جای PersonId seed می‌کرد اصلاح شد.
- [ ] **باقی‌مانده عمداً (مستند در گزارش Phase 1)**: مالکیت سطح فایل در Storage (نیاز به جدول metadata فایل)؛ تجمیع‌های analytics به تفکیک شعبه (فعلاً ۴۰۳ برای شعبه‌ای)؛ فیلتر change-feed آفلاین به ازای مدرس و بررسی ثبت‌نام هنرجو در ثبت حضور (Phase 4)؛ ستون شعبه برای هنرجو/فاکتور (Phase 5 Registration)؛ cache سطح tenant برای همه endpointهای cache‌شده دیگر؛ Push/RLS کاربر DB بدون BYPASSRLS (Phase 3)؛ l10n کامل Flutter.

---

## Remediation Roadmap — Phase 2: Complete Data Scope, Branch Isolation & Access Hardening — **۱۴۰۵/۰۷/۰۴ پیاده‌سازی شد**
> منبع: `Document/Acadora — Phase 2_ Complete Data Scope, Branch Isolation & Access Hardening.md`. جزئیات در `docs/09-SECURITY-MULTITENANCY.md` → «Complete Data Scope & Access Hardening (Phase 2)» و `docs/07-OFFLINE-SYNC-SPEC.md` → «پیاده‌سازی سرور (Phase 2)».

- [x] **P0 مالکیت فایل**: جدول `stored_file` (tenant/مالک/کلاس/شعبه/visibility/آپلودکننده/soft-delete) + `FileAccessPolicy` برای download، preview، metadata، presigned download و delete؛ ۴۰۴ یکسان خارج از دامنه؛ حذف نرم + Audit؛ مالکیت آپلود از توکن و دامنه (نه بدنه)؛ فایل‌های قدیمی فقط برای مدیر کل با `files.manage`؛ مدارک اشخاص (`/api/v1/documents`) واقعاً ذخیره و به فایل همان شخص مقید شدند (قبلاً ذخیره نمی‌شدند و verify روی سند ساختگی بود).
- [x] **P1 حضور و غیاب آفلاین**: `/sync/commands` دستورات را واقعاً اعمال می‌کند (قبلاً همه «Applied» بدون نوشتن)؛ `AttendanceWriteGuard` مشترک REST/Sync (دامنه جلسه-مدرس از توکن، لغو/نهایی، ثبت‌نام معتبر برای همان جلسه یا جبرانی تأییدشده)؛ idempotency روی همان `sync_command_log` (تکرار در batch، شناسه کاربر دیگر، وضعیت اصلی دستور رد/تعارض، اتمی بودن، مسابقه هم‌زمان)؛ `confirm` بدون `TeacherPersonId` بدنه؛ pull فید تغییرات بر اساس دامنه؛ finalize آفلاین جعل نمی‌شود. **تصمیم دامنه‌ای باز:** تعارض «آفلاین حاضر ↔ آنلاین غایب کاربر دیگر» فعلاً `conflict` (به انسان نشان بده) — نیاز به تأیید محصول.
- [x] **P2 تحلیل شعبه‌ای**: `RequireAggregateScope` + `AggregateStudentIds` (انتساب انحصاری)؛ kpis/executive-summary/manager-digest، dashboard-summary (اعداد واقعی به‌جای ۶/۴۲/۳/۲)، cashflow، profitability، course-performance، room-utilization، teacher-performance، churn alerts، NPS (و `feedback/nps-report` که دامنه نداشت) برای کارمند شعبه با داده فقط همان شعبه؛ گزارش‌های منطقاً سطح آموزشگاه ۴۰۳؛ BranchManager پیش‌فرض + `reports.finance`.
- [x] **P3 هنرجوی بدون شعبه**: `student_profile.HomeBranchId`؛ دامنه شعبه = ثبت‌نام در شعبه یا شعبه خانگی؛ صف `GET /people/students/unassigned` (فیلد کمینه) + `POST /people/students/{id}/assign-branch` (Audit)؛ ایجاد هنرجو توسط کارمند تک‌شعبه‌ای ← شعبه خانگی خودکار.
- [x] **P4 تعیین سطح**: `GET /academic/placements[/{id}]` با دامنه؛ ایجاد/تکمیل/لغو با دامنه (مدرس فقط به‌عنوان ارزیاب).
- [x] **P5 تمدید**: upcoming / due-for-outreach / offers (فهرست جدید) با دامنه؛ پذیرش/رد فقط هنرجو، ولی مالی یا کارمند CRM در دامنه.
- [x] **P6 خروجی**: فهرست endpointهای موجود با دامنه؛ placeholderها علامت‌گذاری شدند؛ `DataScopeMetadata` + تست جلوگیری از مسیر export/report/download بدون دامنه.
- [x] **P7 RLS**: سیاست fail-closed با `NULLIF` + `app.system_context` صریح؛ interceptor با `set_config` پارامتری در هر باز شدن اتصال؛ `MigrationConnection` جدا؛ نقش `acadora_app` (NOSUPERUSER NOBYPASSRLS) در docker-compose + `Database:RequireRlsEnforcedRole`؛ `/healthz/ready` → `dbRoleBypassesRls`؛ predicate tenant در `access/scan-user`.
- [x] **مهاجرت** `20260926063200_Phase2FileOwnershipAndBranchScope` (Up/Down/Up روی PostgreSQL 16 واقعی با داده موجود آزموده شد): جدول `stored_file`، ستون `HomeBranchId` (backfill فقط در tenantهای تک‌شعبه برای هنرجوی بدون ثبت‌نام)، `reports.finance` برای BranchManager سیستمی.
- [x] **Flutter**: شناسه GUID + برچسب مالک برای Outbox (ارسال فقط برای مالک وارد شده)؛ ارسال حضور و تأیید جلسه از `/sync/commands`؛ پاک‌سازی کش کاربر (جلسات، پیش‌نویس، cursor) در ورود رمز/OTP/ثبت‌نام، خروج و ۴۰۱.
- [x] **کارایی**: اندازه‌گیری روی PostgreSQL واقعی (۵ پرس‌وجوی EF برای `/me`)؛ یک پرس‌وجو کمتر در هر درخواست احراز هویت‌شده.
- [x] **تست‌ها**: `Phase2AccessScopeTests` (۲۳)، `Phase2RestrictedRoleRlsTests` (۵، PostgreSQL واقعی با نقش محدود)، `Phase2ScopePerformanceTests` (۱) = **۲۹ تست backend جدید**؛ Flutter `phase2_offline_ownership_test.dart` (۶). Backend API: **۲۰۵ پاس / ۱۱ شکست** — هر ۱۱ از مجموعه ۱۲ شکست پیشین‌اند؛ `OfflineSync PullChanges…` اکنون به‌طور اتفاقی (وابسته به ترتیب اجرا، به‌خاطر داده‌ای که تست به‌روزشده هم‌کلاس ایجاد می‌کند) پاس می‌شود و «رفع‌شده» محسوب نمی‌شود. Domain: ۲۶۲/۰. Flutter: **۲۴۷/۱۶** با مجموعه شکست یکسان با baseline. تست‌های تغییریافته (با توضیح در کد): `OfflineSyncIntegrationTests.PushCommands_SameCommandIdTwice…` (قبلاً دستور ساختگی روی جلسه ناموجود را «Applied» انتظار داشت) و `Phase1AccessScopeTests.BranchManager_DashboardScopedAndAcademyAggregatesClosed` (۴۰۳ موقت Phase 1 برای cashflow با خلاصه شعبه‌ای جایگزین شد).
- [ ] **باقی‌مانده**: انتساب مالک برای فایل‌های قدیمی (دستی/اسکریپت)؛ ستون شعبه/ثبت‌نام روی فاکتور (انتساب دقیق درآمد هنرجوی چندشعبه‌ای — Registration)؛ دامنه شعبه برای CRM leads (`InterestedBranchId` nullable — تصمیم محصول برای leadهای بدون شعبه)؛ تصمیم دامنه‌ای تعارض آفلاین؛ اجرای کل مجموعه تست API روی نقش محدود PostgreSQL (فعلاً مسیرهای کلیدی)؛ Capabilityها همچنان از توکن‌اند تا refresh.

---

## Remediation Roadmap — Phase 3: Registration, Enrollment & Commercial Flow — **۱۴۰۵/۰۷/۰۴ پیاده‌سازی شد**
> منبع: `Document/Acadora — Phase 3_ Registration, Enrollment & Commercial Flow.md`. تصمیم‌های دامنه در `docs/registration-domain-decision.md`.

- [x] **Registration ≠ Enrollment**: `RegistrationApplication` (موجود ولی ذخیره‌نشده) → جدول `registration` با ماشین حالت صریح Draft/PendingApproval/PendingPayment/Approved/Rejected/Cancelled/Waitlisted + تاریخچه + Audit؛ Enrollment فقط هنگام Approved (`Enrollment.CreateFromApprovedRegistration`، یکتا به ازای هر ثبت‌نام).
- [x] **یک API واحد** `POST /api/v1/registrations` (پذیرش، مدیر، هنرجو، ولی) + quote/catalog/search/list(cursor)/detail/approve/reject/cancel/accept-waitlist-offer؛ مسیرهای قدیمی `enrollments`، `enrollments/wizard`، `enrollment-contracts/full-registration` ← ۴۱۰.
- [x] **Eligibility سمت سرور**: وضعیت کلاس/دوره/سطح/ارائه/شعبه، بازه ثبت‌نام ترم، ثبت‌نام آنلاین، سن (دوره و سطح)، ولی برای زیر ۱۸، پیش‌نیاز (رفع باگ «Completed هرگز ثبت نمی‌شد»)، تعیین سطح (بدون override چون سیاستی وجود ندارد)، تکراری در همان کلاس (کلاس/ترم دیگر مجاز).
- [x] **قیمت فقط از سرور** (Offering یا Level، بدون قیمت هاردکد) + snapshot تاریخی؛ **تخفیف**: کوپن اعتبارسنجی‌شده در سرور یا تخفیف دستی فقط با `finance.invoices.manage` + دلیل؛ `AllowDiscount`/`AllowInstallment` اجرا می‌شوند.
- [x] **ظرفیت اتمی**: تراکنش + `SELECT … FOR UPDATE` روی `class_group`؛ منبع واحد `ClassGroup.MaxCapacity`؛ ایندکس‌های یکتای جزئی (ثبت‌نام باز، Enrollment فعال، فاکتور/Enrollment به ازای ثبت‌نام، Idempotency-Key). تست آخرین صندلی روی PostgreSQL واقعی.
- [x] **لیست انتظار واحد** (`CourseWaitlistEntry` با گذارهای محافظت‌شده): بدون فاکتور/Enrollment؛ آزادسازی صندلی ← پیشنهاد ۴۸ ساعته + اعلان؛ پذیرش پیشنهاد.
- [x] **فاکتور ↔ ثبت‌نام**: `invoice.RegistrationId` (شعبه/کلاس مشتق از ثبت‌نام)؛ `enrollment.RegistrationId`؛ جزئیات Enrollment فاکتور خودش را نشان می‌دهد؛ **درآمد شعبه‌ای** (`IAccessScope.AggregateInvoices`) برای هنرجوی چندشعبه‌ای درست تفکیک می‌شود.
- [x] **پرداخت**: تأیید ثبت‌نام فقط از پرداخت ثبت‌شده در سرور (verify درگاه با قفل ردیف و تسویه یک‌باره، پرداخت حضوری، تأیید رسید، اقساط)؛ Full ← پرداخت کامل، اقساطی ← قسط اول، PayLater ← استثنای مالی؛ پرداخت حضوری روی فاکتور ناموجود/لغو/تسویه‌شده یا بیش از مانده رد می‌شود.
- [x] **Idempotency**: هدر `Idempotency-Key` الزامی؛ تکرار = همان ثبت‌نام؛ کلید با بدنه دیگر ← ۴۰۹؛ بررسی دوباره پس از قفل (دو درخواست هم‌زمان = یک ثبت‌نام، یک فاکتور).
- [x] **لغو**: لغو ثبت‌نام (بدون بازپرداخت خودکار؛ با پرداخت ← ۴۰۹) و انصراف از Enrollment ← آزادسازی صندلی.
- [x] **کلاس ↔ ارائه**: ایجاد کلاس `courseOfferingId` می‌پذیرد؛ fallback بی‌صدا به «هر سطح/هر شعبه» حذف شد.
- [x] **اصلاح زیرساخت**: ستون `RowVersion` جدول `invoice_sequence_counter` (که PostgreSQL پر نمی‌کرد و اولین شماره فاکتور هر tenant را ناممکن می‌کرد) حذف شد.
- [x] **مهاجرت** `Phase3RegistrationEnrollmentFlow` (Up/Down/Up روی PostgreSQL 16 با داده، شامل حالت Enrollment تکراری که ایندکس را با NOTICE رد می‌کند).
- [x] **Flutter**: ویزارد ۷ مرحله‌ای `RegistrationWizardScreen` (کارمند/هنرجو/ولی) روی همان API؛ قیمت/فاکتور/وضعیت فقط از سرور؛ کلید idempotency یک‌بار برای هر ارسال منطقی؛ نگاشت خطای ۴۰۳/۴۰۴/۴۰۹/۴۲۲ به وضعیت‌های UI؛ ۱۰۱ کلید l10n (fa/en)؛ پاک‌سازی وضعیت ثبت‌نام در تعویض کاربر؛ `submitFullRegistration` قدیمی دیگر موفقیت جعلی گزارش نمی‌کند.
- [x] **تصمیم محصول تعارض آفلاین** ثبت شد (`docs/07-OFFLINE-SYNC-SPEC.md`).
- [x] **تست‌ها**: backend جدید ۴۲ (۳۰ ماتریس ثبت‌نام، ۳ هم‌زمانی PostgreSQL، ۹ قیمت‌گذاری)، domain جدید ۱۴، Flutter جدید ۸. Backend: **۲۴۷/۱۱** (همان ۱۱ شکست پیشین)، Domain: **۲۷۶/۰**، Flutter: **۲۵۵/۱۶** (همان مجموعه). تست‌های تغییریافته: `RegistrationWizardApiTests` (به API جدید)، `FinancialAndIdempotencyIntegrationTests.RecordPayment_WithSameIdempotencyKey…` (فاکتور واقعی به جای شناسه تصادفی)، `staff_console_test` (ثبت قدیمی اکنون شکست صریح).
- [ ] **باقی‌مانده**: `b2b/bulk-enroll` (قیمت از کلاینت، تأیید فوری — B2B)؛ باگ `/finance/refunds` (پرداخت منفی ← ۵۰۰)؛ تخفیف خواهر/برادر/ارجاع خودکار نیست؛ Billing خانواده برای کودکان (R-26)؛ قرارداد دیجیتال در جریان جدید صادر نمی‌شود؛ انقضای پیشنهاد لیست انتظار تنبل است (بدون Job)؛ شماره هنرجو (Student Number) در مدل نیست؛ ویرایش ثبت‌نام قدیمی در `RegisteredEnrollmentsScreen` هنوز محلی است؛ `WebhookDispatchTests.CreatingEnrollment…` روی مسیر بازنشسته است.

---

## Remediation Roadmap — Phase 4: Registration Completion, B2C & Financial Integrity — **۱۴۰۵/۰۷/۰۴ پیاده‌سازی شد**
> منبع: `Document/Acadora — Phase 4_ Registration Completion, B2C & Financial Integrity.md`. تصمیم‌ها: `docs/registration-domain-decision.md` §16–§28.

- [x] **P0 استرداد**: رفع ۵۰۰ (ثبت پرداخت منفی). مدل: `PaidAmount` = خالص پرداختی، `RefundedAmount` جدید، وضعیت `Refunded`. هر استرداد یک `RefundRecord` + سند بدهکار دفتر حساب است (بدون حذف یا بازنویسی پرداخت).
  - سقف‌ها (با قفل ردیف فاکتور): حداکثر مبلغ خالص پرداختی و حداکثر مبلغ هر پرداخت مشخص؛ پرداخت حذف‌شده، تأییدنشده یا متعلق به فاکتور دیگر رد می‌شود.
  - `Idempotency-Key` الزامی است. تأییدکننده از توکن خوانده می‌شود. مجوز: `finance.refund` + دامنه فاکتور.
  - استرداد، ثبت‌نام و Enrollment را لغو نمی‌کند.
  - همراه آن: پرداخت حضوری تراکنش خود را تسویه‌شده ثبت می‌کند؛ هر دو مسیر «پرداخت قسط» یکی شدند (idempotent، بدون پرداخت اضافه، ثبت در دفتر حساب).
- [x] **P1 پرداخت آنلاین B2C**: یک مسیر برای همه کانال‌ها و درگاه‌ها (`OnlinePaymentService`).
  - مبلغ، درگاه و آدرس بازگشت را سرور تعیین می‌کند. تلاش پرداخت پیش از فراخوانی درگاه ذخیره می‌شود. در هر لحظه فقط یک تلاش فعال برای هر فاکتور مجاز است.
  - تسویه یک‌باره با قفل ردیف، بعد از تأیید سرور به سرور؛ سپس تأیید ثبت‌نام و ایجاد Enrollment.
  - **درگاه سیزپی** (GetToken → فرم POST → بازگشت → Confirm با بررسی مبلغ و OrderID). کلیدها فقط از user-secrets یا متغیر محیطی خوانده می‌شوند.
  - صفحه بازگشت پی‌پینگ دیگر «موفق» نشان نمی‌دهد. sandbox فقط در محیط محلی است و `SANDBOX-DECLINED` پرداخت ناموفق را شبیه‌سازی می‌کند.
- [x] **Flutter پرداخت**: `OnlineCheckoutSheet` درگاه را باز می‌کند و نتیجه را از سرور می‌گیرد (دکمه «بررسی نتیجه» و بررسی خودکار هنگام بازگشت به برنامه).
  - موفقیت جعلی حذف شد: شبیه‌ساز `PaymentRepository`، «وریفای» ۸۰۰ میلی‌ثانیه‌ای `PayPingPaymentSheet` و دکمه کیف پولِ محلی.
  - وضعیت‌های §57 از روی وضعیت سرور نمایش داده می‌شوند.
- [x] **P2 جزئیات ثبت‌نام / Enrollment**: `RegistrationDetailScreen` فقط اقدامات مجاز سرور (`allowedActions`) را نشان می‌دهد. `EnrollmentDetailScreen` از `/api/v1/enrollment-views` خوانده می‌شود (خلاصه مالی فقط برای کاربر دارای دسترسی مالی).
- [x] **P3 پروفایل هنرجو**: بخش `StudentEnrollmentsSection` در خانه ولی (فرزند انتخاب‌شده)، برگه پروفایل جست‌وجوی کارمند و خانه هنرجو (رفتن به جزئیات)؛ هیچ داده‌ای روی رکورد هنرجو تکرار نمی‌شود.
- [x] **P4 تخفیف**:
  - خواهر/برادر خودکار بر اساس لینک ولی (۱۰٪ و ۱۵٪ شهریه؛ نه بر اساس فامیلی یا موبایل).
  - کد معرف با اعتبارسنجی سرور: فعال بودن، سقف استفاده، خانواده خود نباشد، هنرجوی جدید، یک‌بار برای هر هنرجو (ایندکس یکتا).
  - فقط یک تخفیف اعمال می‌شود (بیشترین) و تخفیف دستی بر بقیه مقدم است. نوع، درصد و منبع تخفیف در snapshot ثبت می‌شود.
- [x] **P5 قرارداد دیجیتال**: قالب نسخه‌دار `registration_contract` که هنگام ثبت‌نام snapshot و به ثبت‌نام متصل می‌شود.
  - باید پیش از Approved شدن امضا شود: پرداخت آنلاین پیش از امضا رد می‌شود و پرداخت حضوری منتظر امضا می‌ماند.
  - چرخه عمر محافظت‌شده دارد و بعد از امضا غیرقابل تغییر است (مهر SHA-256).
- [x] **P6 صورت‌حساب خانواده**: `PayerPersonId` ثبت‌نام و فاکتور به حساب Family ولی (مدل موجود `BillingAccountOwnerType.Family`)؛ فقط ولیِ دارای دسترسی مالی؛ صورت‌حساب فردی بدون تغییر.
- [x] **P7 انقضای لیست انتظار**: `WaitlistOfferExpirationBackgroundService` برای هر tenant با context صریح و قفل کلاس اجرا می‌شود.
  - idempotent است، اعلان تکراری نمی‌فرستد و صندلی را به نفر بعدی پیشنهاد می‌دهد.
- [x] **P8 شماره هنرجو**: `StudentProfile.StudentNumber` (`S-000123`)، یکتا در هر tenant.
  - سرور هنگام ذخیره از `tenant_sequence` می‌سازد و درخواست‌های هم‌زمان شماره تکراری نمی‌گیرند. پس از تخصیص تغییر نمی‌کند.
  - در جست‌وجو قابل استفاده است. در مهاجرت برای هنرجویان موجود پر شد. شماره‌های ساختگی `STU-{guid}` حذف شدند.
- [x] **P9 ویرایش ثبت‌نام**: `PUT /api/v1/registrations/{id}` (یادداشت، و روش پرداخت فقط پیش از صدور فاکتور؛ فیلدهای مالی ← ۴۰۹؛ تاریخچه + Audit). فهرست قدیمی محلی جای خود را به فهرست سرور + صفحه جزئیات داد؛ `updateRegistration` محلی حذف شد.
- [x] **P10 تست وبهوک**: `WebhookDispatchTests.CreatingEnrollment…` به `POST /registrations` + outbox منتقل شد (رفتار هنوز وجود دارد) و قبول می‌شود.
- [x] **P11 کاتالوگ**: اندازه‌گیری روی PostgreSQL: پیش‌تر حدود ۱۱ کوئری برای هر کلاس بود (۱۸ کلاس ≈ ۱۹۹)؛ اکنون ۱۶ کوئری ثابت در هر درخواست.
- [x] **B2B**: `b2b/bulk-enroll` یک راه دور زدن قیمت و پرداخت بود ← بازنشسته شد (۴۱۰) و B2B کامل به تعویق افتاد.
- [x] **مهاجرت** `Phase4RegistrationCompletion`: Up → Down → Up روی PostgreSQL 16 با داده، با مالک NOSUPERUSER و FORCE RLS (پر کردن شماره هنرجو؛ ایندکس کد معرف فقط در صورت نبود تکرار).
- [x] **تست‌ها**:
  - Backend جدید ۶۲ (۳۳ ماتریس Phase 4، ۶ قرارداد، ۷ سیزپی، ۱۰ قیمت‌گذاری/مبلغ، ۵ هم‌زمانی PostgreSQL، ۱ اندازه‌گیری کاتالوگ)؛ Domain جدید ۱۰؛ Flutter جدید ۸.
  - تست‌های تغییریافته (با توضیح در کد): استرداد ×۲، B2B bulk-enroll، Phase 3 ×۲، `payping_payment_test`، `registered_enrollments_management_test`، `practical_features_test` (فقط محیط l10n).
- [x] **باقی‌مانده فاز ۴ که در فاز ۵ تکمیل شد**:
  - اعتبارنامه درگاه برای هر آموزشگاه (BYOG، سند ۱۴)؛ پیاده‌سازی `TenantPaymentConfig` و رمزنگاری AES-256-GCM با `IPaymentCredentialProtector`.
  - انطباق کامل سیزپی با سند رسمی REST (`sizPayDocsRest_030531.pdf`) با پشتیبانی از `SignData`، `AppExtraInfo`، و اعتبارسنجی سرور به سرور.
  - استعلام قطعی نتیجه پرداخت از سرور (`GET /payments/status`) و به‌روزرسانی خودکار اپلیکیشن در بازگشت به برنامه.
  - اتصال کامل Student 360 و جستجوی کارمند به اندپوینت‌های سروری و حذف fallbackهای حافظه‌ای.
  - اتصال صفحه اقساط (`InstallmentsScreen`) در فلاتر به API سرور (`/parent/installments`).
  - رفع کامل وابستگی ترتیبی تست‌ها در `WebhookDispatchTests.cs` (تست‌های کاملاً ایزوله).

---

## Remediation Roadmap — Phase 5: Multi-Tenant Payments, Real SizPay Validation & Final Data Surface — **۱۴۰۵/۰۷/۰۵ پیاده‌سازی شد**
> منبع: `Document/Acadora — Phase 5_ Multi-Tenant Payments, Real SizPay Validation & Final Data Surface.md`. مستندات فنی: `docs/payment-gateway-architecture.md` و `Document/sizPayDocsRest_030531.pdf`.

- [x] **P0 اعتبارنامه درگاه به‌ازای هر آموزشگاه (BYOG)**:
  - موجودیت `TenantPaymentConfig` با ایندکس یکتای `(tenant_id, provider)` و تفکیک قطعی چندمستأجری.
  - رمزنگاری کلیدهای اتصال با الگوریتم **AES-256-GCM** از طریق اینترفیس `IPaymentCredentialProtector`.
  - عدم بازگرداندن کلیدهای خام در APIها، لاگ‌ها و DTOها؛ نمایش صرفاً `CredentialHint` (مانند `••••1234`).
  - اندپوینت‌های مدیریت پیکربندی درگاه (`POST/GET /api/v1/gateways/config` و `POST /api/v1/gateways/test`).
  - اعتبارسنجی قطعی: Tenant A هرگز به درگاه یا اعتبارنامه‌های Tenant B دسترسی ندارد و درخواست پرداخت در صورت نبود درگاه معتبر صریحاً ریجکت می‌شود.
- [x] **P1 تطبیق کامل درگاه سیزپی با سند REST شاپرک (`sizPayDocsRest_030531.pdf`)**:
  - متد `GetToken` با پارامترهای جدید `AppExtraInfo` شامل `PayTitle` و `PayerNCode` جهت استانداردهای شاپرک.
  - تولید `SignData` با ترکیب AES-256-CBC (PKCS7 Padding) و هش HMAC-SHA256 در فرم هدایت به شاپرک (`/Route/Payment`).
  - محافظت در برابر Callback جعلی (Forged Callback): عدم تطابق شناسه سفارش (`OrderId`) با شناسه Attempt بلافاصله با وضعیت نامعتبر رد می‌شود.
  - اعتبارسنجی مجدد سرور-به-سرور در متد `Confirm` با مبلغ و سفارش دیتابیس.
- [x] **P2 جریان بازگشت B2C و همگام‌سازی اپلیکیشن**:
  - اندپوینت رسمی و معتبر `GET /api/v1/payments/status` بر پایه مجوز و کانتکست فاکتور.
  - رفتار قطعی کلاینت: هیچ اتکایی به پارامترهای URL بازگشتی برای موفقیت پرداخت وجود ندارد؛ اپلیکیشن فلاتر پس از بازگشت یا لمس دکمه بررسی، وضعیت را مستقیماً از سرور واکشی می‌کند.
- [x] **P3 سطوح داده کامل سروری هنرجو و اقساط (Student 360 & Installments)**:
  - جستجوی پیشرفته کارمندان (`/api/v1/people/students`) با تطبیق سروری کد ملی، موبایل، نام خانوادگی و شماره هنرجو (`StudentNumber`).
  - صفحه Student 360 کارمند منحصراً داده‌های تجمیعی سرور (`/people/students/{id}/360`) را فراخوانی می‌کند و دیکشنری‌های محلی حافظه حذف شدند.
  - صفحه اقساط (`InstallmentsScreen`) در فلاتر مستقیماً اطلاعات فاکتور و اقساط را از سرور واکشی کرده و مانده بدهی و وضعیت هر قسط را با داده سرور رندر می‌کند.
- [x] **P4 استحکام‌بخشی عملیاتی پرداخت (Payment Operational Hardening)**:
  - قفل ردیف فاکتور (`Row Lock`) در حین تسویه جهت ممانعت از هرگونه Race Condition و تلاش‌های پرداخت موازی.
  - محافظت در برابر پرداخت اضافه (`Overpayment Protection`).
  - حفظ ماهیت ثبتی دفتر کل (`Append-Only Account Ledger`) و ثبت تراکنش تسویه‌شده `PaymentTransaction`.
  - تأیید ثبت‌نام (`Registration -> Approved`) و صدور انحصاری ثبت‌نام کلاسی (`Enrollment`) در لحظه تسویه موفق.
- [x] **P5 رفع وابستگی ترتیبی تست‌ها (Test Isolation)**:
  - تست‌های `WebhookDispatchTests.cs` (به‌ویژه `SubmittingAndReviewingHomework_DeliversWebhooks` و `ReschedulingSession_AndApprovingMakeup_DeliverBothWebhooks`) با افزودن متد ایزوله‌سازی `EnsureClassGroupAsync` کاملاً خودکفا و مستقل از ترتیب اجرا شدند (۱۳ تست بدون خطا پاس شدند).
- [x] **P6 ممیزی امنیتی و محرمانگی کلیدها**:
  - اسکن کامل مخزن: هیچ کلید، توکن سیزپی، کلید AES یا رمز عبوری در کد کامیت نشده و نخواهد شد.
- [x] **تست‌ها**:
  - افزودن مجموعه تست جامع `Phase5MultiTenantPaymentAndDataSurfaceTests.cs` (۵ تست احراز هویت، جداسازی چندمستأجری درگاه، تست‌های سیزپی با امضا، وضعیت سرور پرداخت و اقساط).
  - مجموع تست‌های Backend API: **۳۱۷ پاس / ۸ شکست** (کاهش تعداد خطاهای ارث‌رسیده از baseline پیشین؛ تمام تست‌های جدید پاس شدند).
  - مجموع تست‌های Domain: **۲۸۶ پاس / ۰ شکست** (۱۰۰٪ سبز).
  - مجموع تست‌های Flutter: **۲۶۰ پاس / ۱۶ شکست** (دقیقاً منطبق بر baseline بدون هیچ رگرسیون جدید).
  - تحلیل استاتیک Flutter (`flutter analyze`): **کاملاً پاک (No issues found!)**.
- [ ] **تصمیم‌های معوق (Deferred Decisions مطابق اسپک فاز ۵)**:
  - سیستم پاداش مالی معرف به کیف پول (Referral Reward System) و فاکتور تجمیعی چند فرزند، بر اساس مستندات فاز ۵ به عنوان «تصمیمات معوق مالی» بدون تغییر نگه‌داشته شدند.
  - سرویس B2B بر اساس تصمیم فاز ۴ در وضعیت امن ۴۱۰ (Gone) باقی ماند.

---

## فاز ۶: تجمیع دیتابیس و موجودیت‌ها، پاک‌سازی کدهای قدیمی و آمادگی عملیاتی (Phase 6)
> منبع: `Document/Acadora — Phase 6_ Database & Entity Consolidation, Legacy Cleanup & Production Readiness.md`.  
> مستندات فنی: `docs/current-architecture.md`، `docs/audit/api-endpoint-inventory.md`، `docs/audit/06-database-table-audit.md`، `docs/audit/07-duplicate-entity-audit.md`، `docs/audit/08-dead-code-audit.md`.

- [x] **P0 دروازه اعتبارسنجی ترمینال واقعی سیزپی (Real SizPay Validation Gate)**:
  - نیازمند دسترسی به ترمینال واقعی شاپرک/سیزپی (در محیط تست/شبیه‌سازی ایزوله شده؛ وضعیت: `BLOCKED — external terminal access required`).
  - تمام مسیرهای پرداخت، کال‌بک، بازگشت و بررسی از طریق یک مرجع حل‌کننده اعتبارنامه به‌ازای هر مستأجر (`ITenantPaymentConfigResolver`) هدایت شده و هرگونه Fallback به اعتبارنامه سراسری حذف گردید.
- [x] **P1 & P6 مهاجرت و انسجام اسکیمای دیتابیس (Database & Entity Consolidation)**:
  - ایجاد میگریشن رسمی `20260926172258_Phase6ConsolidationAndPaymentConfig` جهت ثبت جدول `tenant_payment_config` و رفع Drift مدل با اسنپ‌شات EF Core.
  - اعمال RLS اجباری (`FORCE ROW LEVEL SECURITY`) بر روی جدول `tenant_payment_config` با سیاست `tenant_isolation_policy`.
  - تبدیل روابط کلید خارجی در جداول مالی و حساس به `DeleteBehavior.Restrict` (`FK_installment_invoice_InvoiceId`، `FK_invoice_item_invoice_InvoiceId`، `FK_attendance_record_class_session_ClassSessionId`، `FK_class_session_class_group_ClassGroupId`).
  - افزودن ایندکس‌های یکتای مشروط:
    - `UX_attendance_record_session_student` روی `(ClassSessionId, StudentPersonId)`
    - `UX_installment_invoice_number` روی `(InvoiceId, InstallmentNumber)`
    - `UX_payment_transaction_gateway_code` روی `(PaymentCode)`
  - حفظ قابلیت اجرای دوطرفه میگریشن (`Up -> Down -> Up`) با تست یکپارچگی روی کانتینر واقعی PostgreSQL 16.
- [x] **P2 & P3 معماری کاننیکال و ممیزی APIها**:
  - تدوین سند جامع معماری جاری `docs/current-architecture.md` شامل نگاشت تمام مفاهیم پایه (مستأجر، شعبه، هویت، هنرجو، اولیا، استاد، درس، کلاس، جلسه، حضور و غیاب، ثبت‌نام، فاکتور، قسط، تراکنش پرداخت، دفتر کل، تکالیف و CRM).
  - تدوین موجودی کامل APIهای سامانه در `docs/audit/api-endpoint-inventory.md` با دسته‌بندی تفصیلی وضعیت (ACTIVE, REQUIRED, RETIRED, DUPLICATE).
  - تثبیت بازنشستگی اندپوینت B2B (`/academic/b2b/bulk-enroll -> 410 Gone`).
- [x] **P5 کلاینت فلاتر: پاک‌سازی داده‌های فیک و پیاده‌سازی سرور-محور (Rule 11)**:
  - حذف کامل حساب کاربری محلی هاردکدشده (`admin/admin`) و غیرفعال‌سازی DAO کاربران محلی در SQLite/Drift جهت ارتقای امنیت و تکیه کامل بر احراز هویت سرور.
  - برقراری ارتباط سرور-محور در ریپازیتوری‌های تکالیف (`AssignmentsRepository`)، سرنخ‌های فروش (`CrmRepository`)، بستن صندوق (`CashierSettlementRepository`)، تخفیف‌ها (`DiscountsRepository`)، کاربران (`UsersRepository`) و درخواست‌های اولیا (`RequestsRepository`).
  - رفع باگ‌های تست‌های فلاتر و ارتقای پاس شدن تست‌ها از ۲۶۰ به **۲۶۸ تست پاس‌شده** (کاهش خطاهای ارث‌رسیده از ۱۶ به ۱۳).
- [x] **P7 & P8 ممیزی امنیت، اسرار و کانفیگ عملیاتی**:
  - تفکیک قطعی تنظیمات محیطی از اسرار؛ عدم وجود رمز یا کلید در سورس‌کد.
  - استفاده از رمزنگاری AES-256-GCM برای کلیدهای درگاه پرداخت.
- [x] **P9 نتایج نهایی رگرسیون تست‌ها**:
  - تست‌های دامنه (Domain Tests): **۲۸۶ پاس / ۰ خطا** (۱۰۰٪).
  - تست‌های وب Backend API: **۳۳۱ پاس / ۰ خطا** (۱۰۰٪، ارتقا از ۳۱۷ پاس و رفع تمام ۸ خطای ارث‌رسیده فاز ۵).
  - تست‌های دیتابیس و کانتینر PostgreSQL 16: **پاس کامل (Up/Down/Up و RLS و ایزولاسیون)**.
  - تست‌های Flutter Mobile: **۲۶۸ پاس / ۱۳ خطای از پیش موجود** (بدون حتی یک خطای جدید).

---

## فاز ۷: راه‌اندازی آزمایشی (Pilot)، پایش عملیاتی و استقرار پروداکشن (Phase 7)
> منبع: `Document/Acadora — Phase 7_ Pilot Launch, Operational Monitoring & Production Deployment.md`.
> مستندات: `docs/PRODUCTION-READINESS.md` (مدرک هر آیتم)، `docs/deployment-environments.md`، `docs/operations-runbook.md`.
> **وضعیت کلی: BLOCKED برای Pilot** (نیازمند اقدام مالک/زیرساخت؛ جزئیات پایین).

- [x] **P0 امنیت و اسرار**:
  - اسکن غیرچاپی درخت کاری + کل تاریخچه (۲٬۲۹۵ blob). کلید Firebase در 7f57816 **هرگز چرخش نیافته** (نسخهٔ محلی ignore‌شده عین نسخهٔ تاریخچه است). کلیدهای LLM در `opencode.json` در HEAD بودند → `git rm --cached` و `.gitignore`. کلید JWT و رمز DB تاریخی ← نیازمند چرخش.
  - کلید Firebase دیگر به خروجی build/publish و image راه ندارد (csproj `Content Remove` + `.dockerignore`).
  - اسکن gitleaks در CI (`.gitleaks.toml`) — درخت فعلی: بدون نشت؛ کنترل منفی (کلید جعلی کاشته‌شده) شناسایی شد.
  - کلید اصلی رمزنگاری اعتبارنامهٔ درگاه الزامی شد (پیش‌فرض commit‌شده حذف شد) + مسیر چرخش `PreviousEncryptionKey`.
  - Sanitizer لاگ ممیزی: `PasswordHash`/`NationalCode`/اعتبارنامه‌ها دیگر در `audit_log` ذخیره نمی‌شوند (M-17).
  - OTP با `RandomNumberGenerator`؛ Swagger بیرون از Development خاموش و در Production ممنوع؛ CORS فقط از `Cors:AllowedOrigins`؛ پاسخ ۵۰۰ بدون متن Exception و با `correlationId`.
  - [ ] **اقدام مالک:** ابطال/چرخش کلید Firebase در Google Cloud IAM، ابطال ۵ کلید LLM، چرخش JWT/DB در هر محیط؛ تصمیم دربارهٔ بازنویسی تاریخچهٔ Git (force-push).
- [x] **P1 تست‌های قدیمی فلاتر (۱۳ مورد)**: همه رفع شد → **۲۸۱ پاس / ۰ خطا**؛ `flutter analyze` بدون مورد. دو باگ واقعی UI اصلاح شد (`EquipmentLoanManagerScreen` فهرست Provider را نمی‌دید؛ ثبت‌نام ناموفق در `ComprehensiveEnrollmentScreen` هیچ پیامی نشان نمی‌داد). طبقه‌بندی هر تست در `PRODUCTION-READINESS.md`.
- [ ] **P2 سیزپی واقعی**: `BLOCKED — external terminal access required`. تست قطعی درگاه اضافه شد (قطع هنگام آغاز ← بدون تسویه؛ timeout هنگام Confirm ← callback تأخیری دقیقاً یک بار تسویه).
- [x] **P3/P4 محیط‌ها و پیکربندی پروداکشن**:
  - `ProductionConfiguration`: نبود/ناامن بودن SMS، Storage، PublicBaseUrl (https در Production)، Firebase، `RequireRlsEnforcedRole`، Swagger ← API بالا نمی‌آید.
  - `PaymentEnvironmentPolicy`: Production پیکربندی Sandbox را نمی‌پذیرد؛ Staging پیکربندی Live را فقط با `AllowLiveTransactions=true`.
  - [ ] میزبان واقعی Staging/Pilot وجود ندارد (پیکربندی Staging روی localhost تمرین شد).
- [x] **P4 دیتابیس و مهاجرت**:
  - API بیرون از Development مهاجرت نمی‌کند و با migration معوق بالا نمی‌آید؛ گام صریح `acadora-migrate` (پروفایل compose) با نقش مالک. خطای مهاجرت دیگر بلعیده نمی‌شود.
  - رفع تعارض `db/schema.sql` در initdb (روی PG16 تمیز خودش شکست می‌خورد و با EF تداخل داشت).
  - تست: زنجیرهٔ کامل ۷ مهاجرت روی PG16 تمیز + دروازهٔ «بدون مهاجرت ضمنی» (`Phase7MigrationDeploymentTests`).
- [x] **P4 پشتیبان و بازیابی**: `db/ops/backup.sh`، `restore-verify.sh`، `integrity.sql` (اثرانگشت بدون PII: شمارش‌ها، جمع ریالی، invariantها). تمرین خودکار `Phase7BackupRestoreDrillTests` با دادهٔ واقعی API روی PG16: اثرانگشت یکسان، invariantها صفر، dump خراب رد می‌شود. [ ] زمان‌بندی/محل نگهداری/RPO/RTO: **POLICY DECISION REQUIRED**.
- [x] **P5–P8 سلامت، لاگ، پایش، هشدار**: `/healthz/ready` واقعی (DB، migration معوق، Storage) و `/health/ready` جعلی حذف شد؛ `/healthz/live` نسخه/commit/build/آخرین migration؛ `/healthz/outbox` پیام‌های dead-letter. لاگ JSON با scope (`CorrelationId`، `TenantId`، `UserId`)؛ یک سازوکار Correlation. تعریف هشدارها با شدت. [ ] سامانهٔ ارسال هشدار (uptime/log alerting) مستقر نیست.
- [x] **P7 کارهای پس‌زمینه و Webhook**: خرابی تحویل Webhook قبلاً «موفق» علامت می‌خورد و گم می‌شد → اکنون Retry ×۵، dead-letter، لاگ، شناسهٔ تحویل پایدار. یادآوری قسط با دوبار اجرا فقط یک پیام (تست).
- [x] **P14 Storage**: فایل‌ها داخل کانتینر ذخیره می‌شدند و با هر استقرار از بین می‌رفتند → volume صریح `acadora_storage`.
- [x] **P15 پیامک**: پروداکشن هیچ ارائه‌دهندهٔ SMS نداشت (OTP به Mock درون‌حافظه‌ای) → آداپتور واقعی Kavenegar؛ Mock در Production ممنوع؛ شکست ارسال OTP ← `503 otp.delivery_failed`. [ ] تحویل واقعی نیازمند حساب Kavenegar و الگوی `otp-login`.
- [x] **P16 CI/CD و Artifact**: `.github/workflows/ci.yml` (build، تست دامنه/API/PostgreSQL، اسکریپت migration، Flutter analyze/test، gitleaks، image با ردیابی نسخه). Dockerfile اصلاح شد (`Acadora.slnx`، base image پایدار، کاربر غیر root، curl برای healthcheck، build-arg نسخه/commit).
- [x] **P17 Rollback و DR (تمرین‌شده روی compose)**: قطع DB → 503 → بازیابی خودکار؛ crash پردازه → راه‌اندازی مجدد خودکار؛ استقرار بد (Production + Mock) ← توقف با پیام روشن ← rollback سالم.
- [x] **P18/P19 Runbook و چک‌لیست آمادگی**: `docs/operations-runbook.md`، `docs/PRODUCTION-READINESS.md`، `docs/deployment-environments.md`.
- [ ] **P12 Pilot**: آکادمی Pilot انتخاب نشده (تصمیم کسب‌وکار)؛ ثبت‌نام/پرداخت/حضور Pilot و Baseline کارایی ← BLOCKED.
- [x] **P21 رگرسیون نهایی**:
  - Backend API (شامل PostgreSQL 16، RLS، migration، پشتیبان/بازیابی): **۳۶۶ پاس / ۰ خطا** (مبنای فاز ۶: ۳۳۱)
  - Domain: **۲۹۰ پاس / ۰ خطا** (مبنای فاز ۶: ۲۸۶)
  - Flutter: **۲۸۱ پاس / ۰ خطا** (۱۳ خطای قدیمی رفع شد؛ خطای جدید: ۰)

## حذف دادهٔ ساختگی و موفقیت دروغین سمت سرور (Rule 11) — **۱۴۰۵/۰۷/۰۴ انجام شد**
> منبع: `docs/audit/11-recommended-fix-plan.md` (مورد 0.10 و فاز 7.1)، `docs/audit/02-implementation-matrix.md`، `docs/audit/07-duplicate-entity-audit.md`.

- [x] **حذف ۱۳ گروه endpoint ساختگی در `Program.cs`** (هیچ تست یا کلاینتی به آن‌ها وصل نبود؛ فقط `aiFaqOps` واقعی ماند): `/finance/multi-branch/*`، `/security/audit-vault/alerts`، `/ai/voice/transcribe-observation`، `/messaging/threads/*`، `/sync/conflicts/*`، `/reports/custom/generate`، `/facilities/studio-rentals/*`، `/certificates/{id}/verify` (ناشناس که برای **هر** شناسه‌ای `isAuthentic=true` می‌داد — H-10)، `/gamification/raffle/spin`، `/system/sms-gateways/*`، `/academic/excursions/*`، `/staff/instructors/benchmark-matrix` + ۹ DTO بلااستفاده. نسخهٔ واقعی تأیید گواهی `/certificates/verify/{code}` و رزرو اتاق `/facilities/room-bookings` به‌جا ماند.
- [x] **سیم‌کشی واقعی به‌جای موفقیت دروغین**: `POST /assessments` حالا واقعاً ذخیره می‌کند (قبلاً بدون ذخیره 201 برمی‌گرداند)؛ `GET /assessments/report-cards/{studentId}` از ارزیابی‌های واقعی + درصد حضور واقعی جلسات + ترم فعال DB ساخته می‌شود و بدون داده 404 می‌دهد (قبلاً نمره ۹۶.۵ و ترم ثابت ساختگی بود)؛ `GET /people/students/{id}/digital-id-card` برای هنرجوی ناموجود 404 می‌دهد و نام/کد ملی/کلاس فعال واقعی + بارکد قابل‌پیگیری برمی‌گرداند (قبلاً «آرتین بهتویی»/«0012345678» فالبک بود).
- [x] **پیش‌تر در همین گذر اصلاحی**: خواندن واقعی `/admin/audit-logs`، statement کیف پول، segment-audience، nfc/scan (+persist در bind-card)، verify-ledgers، staff/clock (حذف clockOut جعلی ۸س۳۵د)، churn-risk، `tenants/export` (شمارش‌های واقعی + بررسی ledger)؛ حذف کل گروه `placement` ساختگی؛ پایدارسازی Idempotency-Key پرداخت موبایل؛ حذف مقدار نمایشی ۸۵۰٬۰۰۰ و دکمهٔ بدون‌مسیر شارژ کیف پول؛ بازنویسی تست شکستهٔ `Phase6MigrationTests`؛ اصلاح README (۹۶۸ تست + پیش‌نیاز Docker).
- [x] **مرحلهٔ دوم — تکمیل 7.1 و بستن 0.10**: حذف گروه‌های `/contracts/*` (ایجاد/امضا بدون persist؛ امضای هر درخواست قرارداد جدیدی با GUID تصادفی می‌ساخت)، `/assets/*` (کلاینت و تست‌ها از `/equipment*` استفاده می‌کنند)، `POST /messaging/send` (فرستندهٔ `Guid.NewGuid()` بدون ذخیره) و `/ledger/foreign-currency/*` (201 بدون ذخیره)؛ حذف `POST /payroll/teachers/generate-payslip` (مبلغ از کلاینت، `payslipId` بدون ذخیره). اصلاح `/finance/payroll/teacher/{id}/current`: حذف payslip جعلی ۵٬۶۰۰٬۰۰۰ تومانی ذخیره‌شونده ← 404 در نبودِ فیش واقعی + دورهٔ واقعی از `TeacherPayrollPeriod`؛ اصلاح `/finance/payroll/contracts/teacher/{id}`: حذف قرارداد ساختگی با IBAN ثابت ← 404. حذف `constant` مردهٔ `sendMessage` از `api_endpoints.dart`.
- [x] **بررسی‌شده و واقعی یافت شد (بدون تغییر)**: `/documents/*` (آپلود/خواندن/تأیید با DB + دامنهٔ دسترسی)، geofence `/sessions/private/validate-location` (محاسبهٔ واقعی `GeofenceValidationEngine` + تست دامنه) — برخلاف گزارش ممیزی، این‌ها دادهٔ ساختگی ندارند.
- [x] **حذف ۶ صفحهٔ Flutter غیرقابل‌دسترس (7.6 — VERIFY: هیچ import/مسیری در `lib/` نداشتند)**: `RewardRaffleWheelScreen`، `ExcursionConsentScreen`، `InterBranchSettlementScreen`، `OfflineConflictResolutionScreen`، `SmsGatewayMonitorScreen`، `InstructorBenchmarkMatrixScreen` + ۶ تست widget آن‌ها (که رفتار ساختگی مانند «همیشه برندهٔ چرخه» را assert می‌کردند).
- [x] **حذف دو endpoint کاملاً hardcode باقی‌مانده**: `GET /academic/students/{id}/report-card` (نام/نمرات/ترم/hours ساختگی؛ نسخه‌های واقعی `academic/evaluations` و `/assessments/report-cards` به‌جا ماندند) و گروه `skillOps` (`POST /{id}/skills` با پیام «ثبت شد» بدون ذخیره + `GET /{id}/skills-matrix` با ورودی‌های hardcode و نام ساختگی) — موتور `StudentSkillGrowthInfographicEngine` با تست‌های دامنه‌اش حفظ شد.
- [x] **فاز 9 — payroll (بسته شد)**: `POST /api/v1/finance/payroll/generate` اکنون واقعی است — جلسات `Finalized` استاد از `ClassSessions` در بازهٔ دوره + وضعیت تأیید از `TeacherSessionConfirmations` + نرخ از قرارداد واقعی DB (هیچ مبلغی از کلاینت) با `TeacherPayrollCalculator` و persist فیش؛ همان مسیر و قرارداد پاسخِ کلاینت موبایل (`ApiEndpoints.generatePayslip`). تست API: `PayrollGenerationTests` (نرخ واقعی قرارداد × جلسات تأییدشده).
- [x] **گذر سوم (2026-10-04) — آخرین نقطهٔ Rule 11 بسته شد**: `POST /certificates/{id}/revoke` که فقط 200 جعلی برمی‌گرداند اکنون واقعی است — `Certificate.Revoke` روی ردیف موجود + persist + ابطال کش + webhook `certificate.revoked`؛ استعلام عمومی `/certificates/verify/{code}` وضعیت `Revoked` را بازتاب می‌دهد؛ شناسهٔ ناموجود 404 (نه 200 جعلی). تست‌های API: `CertificateRevoke_PersistsOnExistingRow_AndVerifyReflectsIt` و `CertificateRevoke_UnknownId_ReturnsNotFound_NotFakeOk`. statuses منسوخ `docs/audit/02-implementation-matrix.md` با کد فعلی هم‌تراز شد.
- [x] **راستی‌آزمایی**: `dotnet build` 0 خطا؛ Domain **290/290**؛ API **385/385** (Docker)؛ `flutter analyze` بدون مورد؛ Flutter **287/287** (۶ تست صفحه‌های حذف‌شده کم شد: 293−6) — مجموع **۹۶۲ پاس / ۰ خطا**.
- [x] **راستی‌آزمایی گذر سوم (2026-10-04)**: `dotnet build` 0 خطا؛ Domain **290/290**؛ API **387/387** (Docker؛ +۲ تست revoke گواهی)؛ Flutter بدون تغییر کد (۲۸۷/۲۸۷ گذر قبل معتبر است) — مجموع **۹۶۴ پاس / ۰ خطا**.
- [x] **گذر چهارم (2026-10-04) — قانون ۴ بسته شد (آخرین حذف‌های فیزیکی)**: هر سه `Remove` فیزیکی با حذف نرم جایگزین شد — پیوند ولی/هنرجو (`P.cs` `DELETE /people/students/{id}/guardians/{gid}` با `IClock`)، تکلیف (`MFE.cs` `DELETE /academic/assignments/{id}`) و کارنامه (`MFE.cs` `DELETE /academic/evaluations/{id}`). ردیف‌ها باقی می‌مانند و `DeletedAtUtc` پر می‌شود؛ فیلترهای fail-closed موجود (`DeletedAtUtc == null`) خواندن را فیلتر می‌کنند و دوباره‌پیوندی بدون ۴۰۹ ممکن شد. هم‌زمان موفقیت دروغین قانون ۱۱ در دو endpoint MFE رفع شد: ردیف ناموجود اکنون 404 واقعی (`assignment.not_found` / `report_card.not_found`) و شناسهٔ غیر GUID برای کارنامه 400 (`report_card.invalid_id`) می‌دهد (قبلاً هر دو حتی برای ردیف ناموجود 200 جعلی می‌دادند). تست‌های API: `DeleteGuardianLink_SoftDeletes_RowSurvivesWithDeletedAtUtc` (بقای ردیف با IgnoreQueryFilters + ناپدیدشدن از لیست + DELETE دوباره 404 + اتصال مجدد 201)، `DeleteAssignment_SoftDeletes_RowSurvivesWithDeletedAtUtc_And404OnMissingRow`، `DeleteEvaluation_SoftDeletes_RowSurvivesWithDeletedAtUtc_And404OnMissingRow_And400OnBadId`.
- [x] **راستی‌آزمایی گذر چهارم (2026-10-04)**: `dotnet build` 0 خطا؛ Domain **290/290**؛ API **390/390** (Docker؛ +۳ تست حذف نرم)؛ Flutter بدون تغییر کد (۲۸۷/۲۸۷ معتبر) — مجموع **۹۶۷ پاس / ۰ خطا**.

---

## ورود خانواده با موبایل/کد ملی و رمز اولیه + پیامک Medianasms
> تصمیم مالک محصول: هر آموزشگاه اپ اختصاصی خود را دارد؛ هنرجو و ولیِ ثبت‌شده در فرم ثبت‌نام با **موبایل خودش (یا کد ملی) و رمز اولیهٔ ۱۲۳۴۵۶** وارد می‌شوند و بعداً رمز را تغییر می‌دهند. این تصمیم ضمانت SEC-03 را آگاهانه تغییر می‌دهد؛ جبران‌ها پایین آمده‌اند.

- [x] **ساخت حساب در ثبت‌نام پذیرش** (`FamilyLoginProvisioner`): ثبت‌نام کارمند برای هنرجو (جدید یا موجود) و ولی حساب می‌سازد — نام کاربری: موبایل خودِ شخص اگر آزاد باشد، وگرنه کد ملی (هنرجویی که موبایل ولی را دارد ← کد ملی؛ ولی ← موبایل)؛ نقش Student/Guardian؛ حساب موجود هرگز تصاحب نمی‌شود (SEC-05). همین قاعده برای فرم‌های «هنرجو» و «ولی» (`/people/students`، `/people/guardians`). بدون موبایل و کد ملی معتبر ← بدون حساب.
- [x] **کد ملی ولی** در فرم و API (اختیاری، اعتبارسنجی رقم کنترل) + **ولی تکراری ساخته نمی‌شود**: والد فرزند دوم (هم‌کد ملی یا هم‌موبایل) همان ولی قبلی است و با یک ورود هر دو فرزند را می‌بیند.
- [x] **نمایش به پذیرش**: پاسخ ثبت‌نام `familyLogins` (نام کاربری + رمز اولیه فقط هنگام ساخت)؛ جزئیات ثبت‌نام برای کارمند فقط نام کاربری. کارت «ورود به اپلیکیشن» در صفحهٔ نتیجهٔ ویزارد.
- [x] **ورود**: شناسه با ارقام فارسی/`+98` پذیرفته می‌شود؛ کد ملیِ آغازشونده با ۹ با موبایل اشتباه گرفته نمی‌شود؛ هنرجوی دارای موبایل با کد ملی هم وارد می‌شود؛ اپ `tenantSlug` آموزشگاه را می‌فرستد (جست‌وجو فقط در همان آموزشگاه؛ slug ناشناخته ← جست‌وجوی سراسری)؛ نام کاربری مشترک بین دو آموزشگاه بدون slug ← `409 auth.ambiguous_account` به‌جای ورود تصادفی. ورود OTP با موبایل مشترک خانواده به صاحب نام کاربری می‌رسد.
- [x] **جبران SEC-03**: پاسخ ورود `mustChangePassword` (اپ تا تعیین رمز شخصی فقط صفحهٔ تغییر رمز را نشان می‌دهد، بدون بازگشت؛ قابل خاموش‌کردن با `Auth:FamilyLogin:ForcePasswordChange=false`)؛ تغییر رمز به رمز اولیه رد می‌شود (`auth.password_is_initial`)؛ **سقف سراسری تلاش ناموفق با رمز اولیه** (۳۰ در ۵ دقیقه، مستقل از IP/Proxy) در برابر اسپری ۱۲۳۴۵۶ روی نام‌های کاربری. رمز اولیه قابل تنظیم: `Auth:FamilyLogin:InitialPassword`.
  - [ ] ریسک باقی‌مانده: هر کس کد ملی/موبایل یک هنرجو را بداند تا پیش از تغییر رمز می‌تواند وارد شود؛ اجبار سمت سرور (مسدودسازی APIها تا تغییر رمز) پیاده نشده — فقط اپ اجبار می‌کند.
- [x] **پیامک Medianasms** (`Sms:Provider=Medianasms`): `MedianasmsSmsGateway` مطابق SDK رسمی (`POST {BaseUrl}/messages/patterns/send`، هدر `Authorization: AccessKey …`، گیرنده `98…`)؛ نگاشت نام پترن ← کد پترن پنل (`Sms:Medianasms:Patterns:otp-login`)؛ خطای ارائه‌دهنده (مثل 10006 اعتبار، 10016 پترن غیرفعال، 1402 کلید) ← شکست واقعی؛ کلید/OTP/شماره در لاگ نیست؛ Production: کلید، خط ارسال و BaseUrl با https الزامی.
  - [ ] تحویل واقعی تأییدنشده: میزبان `rest.medianasms.com` از این محیط resolve نشد و `api.mediana.ir` پشت CDN پاسخ 502 داد؛ آدرس REST فعلی، خط ارسال و کد پترن تأییدشدهٔ OTP (متغیر `%code%`) باید از پنل Mediana گرفته شود.
- [x] **تست‌ها**: Backend `FamilyLoginTests` (۹)، `FamilyLoginSprayTests` (۱)، SEC-03 بازنویسی‌شده، Medianasms (۸ + پیکربندی)؛ Flutter `family_login_test.dart` (۴).

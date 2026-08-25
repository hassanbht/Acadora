# BUILD-CHECKLIST — Academy OS

قواعد استفاده:
- به ترتیب برو. تسک‌های `[BLOCKER]` تا تمام نشوند، فاز بعد شروع نمی‌شود.
- هر تسک = یک PR کوچک. اگر تسکی بیش از ۱ روز طول کشید، آن را بشکن و همین‌جا ثبت کن.
- `✅` فقط وقتی: کد + تست + مستند + مرج‌شده.
- تخمین‌ها برای یک توسعه‌دهنده باتجربه با کمک Agent است.

---

## PHASE 0 — Foundation  (هدف: هفته ۱–۳)

### 0.1 تصمیم‌ها و راه‌اندازی
- [ ] P0-001 پاسخ به `docs/12-OPEN-QUESTIONS.md` و قفل کردن Scope **[BLOCKER]**
- [ ] P0-002 انتخاب نام برند، دامنه، package name (`ir.<brand>.academy`)
- [ ] P0-003 ساخت ریپو (mono-repo: `/backend`, `/app`, `/admin`, `/docs`, `/infra`)
- [ ] P0-004 Docker Compose محلی: Postgres 16 + MinIO + Adminer
- [ ] P0-005 اجرای `db/schema.sql` روی Postgres واقعی و رفع خطاهای احتمالی **[BLOCKER]**
- [ ] P0-006 استراتژی مهاجرت: EF Core Migrations یا DbUp/Fluent — یکی را انتخاب و ثابت بمان
- [ ] P0-007 CI: build + test + `dotnet format` + migration check
- [ ] P0-008 قرارداد کدنویسی: `.editorconfig`, analyzer rules, `AGENTS.md`

### 0.2 اسکلت Backend
- [ ] P0-010 Solution و ساختار Modular Monolith (طبق `docs/03`)
- [ ] P0-011 `SharedKernel`: `Result<T>`, `Error`, `Money`, `PhoneNumber`, `PersonName`
- [ ] P0-012 `JalaliDate` + تبدیل/فرمت/پارس + تست‌های مرزی (سال کبیسه، نوروز) **[BLOCKER]**
- [ ] P0-013 `PersianNormalizer` (ی/ک، نیم‌فاصله، ارقام) + تست
- [ ] P0-014 `ITenantContext` + Middleware استخراج Tenant از JWT
- [ ] P0-015 `DbCommandInterceptor` برای `SET LOCAL app.tenant_id` **[BLOCKER]**
- [ ] P0-016 تست خودکار نشت داده بین Tenantها (برای هر جدول) **[BLOCKER]**
- [ ] P0-017 ProblemDetails سراسری + Error Codeهای معنادار (fa/en)
- [ ] P0-018 Serilog + Structured Logging + حذف داده حساس از Log
- [ ] P0-019 Health checks + `/version` + `/app/min-version`
- [ ] P0-020 Outbox: جدول + BackgroundService + Retry + Dead-letter

### 0.3 Auth
- [ ] P0-025 OTP: ارسال، اعتبارسنجی، Rate limit، Lockout
- [ ] P0-026 JWT + Refresh چرخشی + تشخیص Reuse
- [ ] P0-027 Capability-based Authorization + Policy provider
- [ ] P0-028 Seed نقش‌های سیستمی و Capabilityها
- [ ] P0-029 Device registration و binding (`device_id`)
- [ ] P0-030 Audit interceptor روی جداول حساس

### 0.4 زیرساخت‌های مشترک
- [ ] P0-035 File storage abstraction + MinIO/ArvanCloud adapter + presigned URL
- [ ] P0-036 `ISmsProvider` + adapter اول + Sandbox mode
- [ ] P0-037 `IPushProvider` + adapter (Pushe/Najva) + Sandbox
- [ ] P0-038 `IPaymentGateway` + `ManualCashGateway` + `PayPingGateway` + `PayPingSandboxGateway`
- [ ] P0-038a تأیید مستندات PayPing (واحد مبلغ تومان/ریال، Idempotency، Webhook) **[BLOCKER]**
- [ ] P0-038b `tenant_payment_config` با رمزنگاری توکن + تست اتصال + چرخش بدون Downtime
- [ ] P0-039 Job scheduler (Hangfire یا BackgroundService + Quartz)
- [ ] P0-040 Backup روزانه pg_dump + تست بازیابی (مستند شود)

### 0.5 اسکلت Flutter
- [ ] P0-045 پروژه Flutter + ساختار پوشه‌ها + DI (get_it/riverpod) + Router
- [ ] P0-046 Theme و Design System: رنگ، تایپوگرافی (Vazirmatn)، spacing، اجزای پایه
- [ ] P0-047 RTL کامل + l10n (fa اصلی، en آینه) + فرمتر جلالی مشترک
- [ ] P0-048 لایه شبکه: Dio + interceptor توکن + retry + خطای یکنواخت
- [ ] P0-049 Drift setup + اولین مهاجرت محلی
- [ ] P0-050 Shell معماری: `capabilities` → انتخاب Experience + Profile Switcher
- [ ] P0-051 صفحه Login با OTP + مدیریت خطا
- [ ] P0-052 Build اندروید (APK/AAB) + iOS + پایپ‌لاین امضا

---

## PHASE 1 — Wedge MVP  (هدف: هفته ۴–۱۲)

### 1.1 People
- [ ] P1-001 CRUD Person + Student + جستجوی فارسی (trigram) با پاسخ < 200ms
- [ ] P1-002 Guardian و `user_person_link` با capabilityهای مجزا
- [ ] P1-003 Teacher و Staff + پروفایل
- [ ] P1-004 آپلود عکس پروفایل + Thumbnail
- [ ] P1-005 **Import Wizard از Excel/CSV**: mapping، validation، preview، rollback **[BLOCKER برای Pilot]**
- [ ] P1-006 صفحه Merge/Duplicate detection (شماره یا کد ملی تکراری)

### 1.2 Academic & Scheduling
- [ ] P1-010 CRUD Course / Level / Term / Room
- [ ] P1-011 CRUD ClassGroup + PricePlan + AttendancePolicy
- [ ] P1-012 **Session Generator**: از recurrence، با حذف تعطیلات + تولید N جلسه
- [ ] P1-013 Conflict detection (مدرس/اتاق/زبان‌آموز/ظرفیت) + پیام خطای انسانی
- [ ] P1-014 مدیریت تعطیلات + Import تقویم رسمی سال
- [ ] P1-015 لغو/جابه‌جایی جلسه + اثر روی اعتبار جلسات و اعلان
- [ ] P1-016 Enrollment + بررسی ظرفیت + Waitlist ساده
- [ ] P1-017 نمای تقویم هفتگی (شنبه شروع) برای مدیر و مدرس

### 1.3 Attendance ⭐
- [ ] P1-020 API حضور: `GET /sessions/today`, `PUT /sessions/{id}/attendance`, `POST /finalize`
- [ ] P1-021 State machine جلسه + جلوگیری از گذارهای نامعتبر
- [ ] P1-022 اعمال Policy: پیش‌فرض، آستانه تأخیر، تبدیل Late→Absent
- [ ] P1-023 Auto-finalize job + یادآوری به مدرس برای جلسات ثبت‌نشده
- [ ] P1-024 `AttendanceCorrection` + معکوس‌سازی رویداد مالی
- [ ] P1-025 **UI مدرس**: کلاس ۲۰ نفره زیر ۲۰ ثانیه (تست با کرنومتر) **[BLOCKER]**
- [ ] P1-026 Session Journal (تدریس/تکلیف/یادداشت) در همان صفحه
- [ ] P1-027 حضور مهمان/جبرانی در کلاس (`is_makeup_guest`)
- [ ] P1-027a **تأیید جلسه توسط مربی** (`teacher_session_confirmation`) بلافاصله پس از Finalize؛ گیت روی Payroll **[BLOCKER برای P2-019]**
- [ ] P1-028 گزارش درصد حضور هر زبان‌آموز + لیست چاپی ماهانه رسمی (PDF)
- [ ] P1-029 لیست کاری منشی: جلسات بدون ثبت حضور

### 1.4 Offline Sync ⭐
- [ ] P1-035 Drift schema محلی + کش ۷ روز آینده / ۳۰ روز گذشته
- [ ] P1-036 Outbox محلی + صف + backoff + وضعیت در UI
- [ ] P1-037 `POST /sync/commands` با idempotency + `sync_command_log`
- [ ] P1-038 `GET /sync/pull` با cursor
- [ ] P1-039 سیاست تعارض + UI نمایش تعارض به مدرس (بدون merge خودکار)
- [ ] P1-040 تست‌های آفلاین `docs/07` همه سبز **[BLOCKER]**

### 1.5 Finance (سبک)
- [ ] P1-045 StudentAccount + `account_ledger` + محاسبه Balance
- [ ] P1-046 `session_credit_ledger` + مصرف روی `session.finalized` + معکوس روی لغو
- [ ] P1-047 Invoice + Item + شماره‌گذاری (بدون شکاف، thread-safe)
- [ ] P1-048 Payment: نقدی، کارت‌به‌کارت با رسید و تأیید منشی
- [ ] P1-049 اتصال درگاه: create → callback(`paymentId`) → verify سمت سرور → settle idempotent **[BLOCKER]**
- [ ] P1-049a تست Callback تکراری → نتیجه یکسان، بدون ثبت دوباره **[BLOCKER]**
- [ ] P1-049b Job تطبیق روزانه + صفحه «پرداخت‌های نامشخص» در کنسول منشی
- [ ] P1-050 چاپ/PDF رسید پرداخت (فارسی، جلالی، لوگو آموزشگاه)
- [ ] P1-051 گزارش مطالبات معوق با سن‌بندی + گزارش درآمد روزانه
- [ ] P1-052 گزارش پیش‌دریافت (جلسات فروخته‌شده مصرف‌نشده)

### 1.6 Notifications & Automation پایه
- [ ] P1-055 موتور Notification: انتخاب کانال (Push→SMS fallback) + Template
- [ ] P1-056 کیف پول پیامک هر Tenant + ثبت هزینه هر پیام
- [ ] P1-057 اعلان‌های پایه: یادآوری کلاس، غیبت، تأخیر، لغو کلاس، سررسید قسط، اتمام بسته
- [ ] P1-058 تنظیمات اعلان به تفکیک والد (چه چیزی، چه کانالی، ساعت سکوت شبانه)
- [ ] P1-059 صفحه پیش‌نمایش و تست ارسال برای مدیر
- [ ] P1-060 محافظ ضد ارسال انبوه اشتباه: سقف ارسال + تأیید دو مرحله‌ای بالای N گیرنده **[BLOCKER]**

### 1.7 اپ‌ها
- [ ] P1-065 اپ مدرس: امروز / کلاس‌ها / حضور / ژورنال / آفلاین
- [ ] P1-066 اپ والد: برنامه فرزند، حضور و غیاب، بدهی و پرداخت، اعلان‌ها، چند فرزند
- [ ] P1-067 اپ زبان‌آموز بزرگسال (همان Shell با capability متفاوت)
- [ ] P1-068 **کنسول منشی (Web)**: `Ctrl+K` جستجو، پروفایل ۳۶۰ درجه، ثبت پرداخت، ثبت‌نام سریع
- [ ] P1-069 داشبورد مدیر: درآمد، بدهی، حضور امروز، کلاس‌های بدون ثبت، هشدارها
- [ ] P1-070 Force update + صفحه «نسخه جدید»

### 1.8 آماده‌سازی انتشار
- [ ] P1-075 Demo Tenant با داده واقعی‌نما (`db/seed.sql`)
- [ ] P1-076 تست بار: ۵۰ کلاس همزمان ساعت ۱۸:۰۰، ۵۰۰ کاربر
- [ ] P1-077 تست امنیت: IDOR، نشت Tenant، Rate limit، آپلود فایل مخرب
- [ ] P1-078 راهنمای کاربر: ۵ ویدیوی ۲ دقیقه‌ای (منشی، مدرس، والد)
- [ ] P1-079 انتشار در کافه‌بازار + APK مستقیم + TestFlight
- [ ] P1-080 Runbook: استقرار، بازیابی، رفع خطاهای رایج
- [ ] P1-081 Sentry self-hosted + آلارم خطا
- [ ] P1-082 استقرار Pilot اول 🎉 **[MILESTONE]**

---

## PHASE 2 — Digital Operations  (ماه ۴–۷)

### 2.1 Forms & Workflow
- [ ] P2-001 مدل FormTemplate (JSONB) + نسخه‌بندی
- [ ] P2-002 Renderer فرم در Flutter (همه انواع فیلد + شرط نمایش)
- [ ] P2-003 Form Builder برای مدیر (Web)
- [ ] P2-004 FormSubmission + اعتبارسنجی سمت سرور از روی Schema
- [ ] P2-005 WorkflowDefinition + موتور اجرا + Assignment + SLA + Escalation
- [ ] P2-006 صندوق کارتابل (Inbox) برای هر نقش
- [ ] P2-007 امضای تصویری + hash + audit + رندر PDF نهایی
- [ ] P2-008 ۱۳ Template آماده (`docs/06`)

### 2.2 Documents
- [ ] P2-010 Document Center برای هر شخص + آپلود از موبایل با دوربین
- [ ] P2-011 تأیید مدرک توسط منشی + وضعیت
- [ ] P2-012 Job انقضای مدرک + اعلان + ایجاد درخواست

### 2.3 Finance پیشرفته
- [ ] P2-015 اقساط + یادآوری خودکار + جریمه دیرکرد (اختیاری)
- [ ] P2-016 تخفیف‌ها: کد، خواهر-برادر، پیش‌پرداخت، درصدی/مبلغی
- [ ] P2-017 چک و سفته + چرخه وصول/برگشت
- [ ] P2-018 کیف پول زبان‌آموز + شارژ + استرداد
- [ ] P2-019 **Teacher Payroll**: محاسبه فقط از جلسات `Finalized + Confirmed`، تعدیل، تأیید، فیش PDF ⭐
- [ ] P2-019a گزارش «جلسات معلق حقوق» (Finalize شده ولی تأیید مربی ندارد) + تأیید دستی Audit-شده
- [ ] P2-020 استرداد (Refund) با Workflow
- [ ] P2-021 مدیریت هزینه (`expense` + `expense_category`) با عکس فاکتور
- [ ] P2-022 داشبورد سود به تفکیک رشته/دوره ⭐ + قانون تسهیم هزینه مشترک قابل‌تنظیم
- [ ] P2-023 نرخ استفاده از ظرفیت اتاق/سیستم (Utilization) در داشبورد مدیر

### 2.4 B2C و خودسرویس
- [ ] P2-025 صفحه عمومی آموزشگاه + لیست دوره‌ها + ثبت‌نام آنلاین
- [ ] P2-026 قرارداد دیجیتال + رضایت والد + پرداخت آنلاین در همان جریان
- [ ] P2-027 درخواست غیبت / جبرانی / تغییر کلاس / گواهی از اپ
- [ ] P2-028 Makeup Credit کامل + رزرو جلسه جبرانی
- [ ] P2-029 Waitlist با اعلان خودکار
- [ ] P2-029a **Follow-up خودکار روی ثبت‌نام نیمه‌تمام** با محافظ ضد اسپم (سقف تعداد پیام، توقف پس از عدم پاسخ)
- [ ] P2-029b **Referral**: کد معرفی به‌ازای خانواده + پاداش دوطرفه از طریق `account_ledger`
- [ ] P2-029c **Events/Workshops**: `academy_event` + `event_registration` + پرداخت
- [ ] P2-029d **گالری عمومی/نمایشگاه آنلاین**: انتشار فقط با تأیید مربی + `media_consent_scope IN (AcademyChannels, Public)`
- [ ] P2-029e **گواهی دیجیتال** + صفحه عمومی `/verify/{code}` ⭐
- [ ] P2-029f **Feedback خصوصی مربی** (چند معیار) — نتیجه فقط برای مدیر
- [ ] P2-029g **NPS** ساده (۰ تا ۱۰) پس از پایان دوره
- [ ] P2-029h **Segmentation اعلان‌ها**: فیلتر گیرنده بر اساس رشته/بدهی/شعبه/نقش
- [ ] P2-029i پایه CRM: ثبت `lead` + `lead_activity` (Pipeline بصری کامل در P3)

### 2.5 Attendance پیشرفته
- [ ] P2-032 QR پویا (TOTP) + Device binding + ضدتقلب
- [ ] P2-033 Kiosk Mode روی تبلت (همان اپ) + AccessEvent
- [ ] P2-034 اعلان ورود/خروج به والد
- [ ] P2-035 Child Pickup: افراد مجاز + تأیید هنگام خروج
- [ ] P2-036 حضور و غیاب کارکنان و مدرسان → ساعت کاری

### 2.6 Automation & Assessment
- [ ] P2-040 Automation Engine (WHEN/CONDITION/ACTION) + Templateهای آماده + Enable/Disable
- [ ] P2-041 آزمون تعیین سطح سبک (بانک سؤال، نمره خودکار، پیشنهاد سطح)
- [ ] P2-042 کارنامه و گزارش پیشرفت (حضور + نمره + یادداشت مدرس) → PDF
- [ ] P2-043 گواهی پایان دوره + QR استعلام عمومی ⭐
- [ ] P2-044 Feature Flag به‌ازای Tenant + اتصال به پلن‌ها
- [ ] P2-045 Export کامل داده Tenant

---

## PHASE 3 — Growth  (ماه ۸–۱۴)

- [ ] P3-001 CRM: Lead، Pipeline، Activity، منبع لید، قیف تبدیل
- [ ] P3-002 لندینگ و فرم لید + اتصال به کمپین اینستاگرام (UTM)
- [ ] P3-003 B2B2C: Organization، قرارداد، کارمندان، پرداخت سهمی، گزارش سازمانی
- [ ] P3-004 NFC/RFID + یکپارچگی با دستگاه‌های حضور و غیاب رایج
- [ ] P3-005 White-label: رنگ، لوگو، دامنه، خط پیامک
- [ ] P3-006 Referral و Loyalty
- [ ] P3-007 Analytics: Retention، Churn Risk (Rule-based)، بار کاری مدرس
- [ ] P3-008 Multi-branch پیشرفته + انتقال بین شعب
- [ ] P3-009 API عمومی + Webhook
- [ ] P3-010 امضای الکترونیکی رسمی (اتصال به زیرساخت PKI)

---

## کارهای همیشگی (هر Sprint)

- [ ] بازبینی امنیت وابستگی‌ها (`dotnet list package --vulnerable`, `flutter pub outdated`)
- [ ] تست بازیابی از بکاپ
- [ ] بازبینی هزینه پیامک و کندترین کوئری‌ها (`pg_stat_statements`)
- [ ] یک جلسه بازخورد با Design Partner
- [ ] به‌روزرسانی `docs/` و همین چک‌لیست

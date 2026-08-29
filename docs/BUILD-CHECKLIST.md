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
- [x] P0-012 `JalaliDate` + تبدیل/فرمت/پارس + تست‌های مرزی (سال کبیسه، نوروز) **[BLOCKER]**
- [x] P0-013 `PersianNormalizer` (ی/ک، نیم‌فاصله، ارقام) + تست
- [x] P0-014 `ITenantContext` + Middleware استخراج Tenant از JWT
- [x] P0-015 `DbCommandInterceptor` برای `SET LOCAL app.tenant_id` **[BLOCKER]**
- [x] P0-016 تست خودکار نشت داده بین Tenantها (برای هر جدول) **[BLOCKER]**
- [x] P0-017 ProblemDetails سراسری + Error Codeهای معنادار (fa/en)
- [x] P0-018 Serilog + Structured Logging + حذف داده حساس از Log
- [x] P0-019 Health checks + `/version` + `/app/min-version`
- [x] P0-020 Outbox: جدول + BackgroundService + Retry + Dead-letter

### 0.3 Auth
- [x] P0-025 OTP: ارسال، اعتبارسنجی، Rate limit، Lockout
- [x] P0-026 JWT + Refresh چرخشی + تشخیص Reuse
- [x] P0-027 Capability-based Authorization + Policy provider
- [x] P0-028 Seed نقش‌های سیستمی و Capabilityها
- [x] P0-029 Device registration و binding (`device_id`)
- [x] P0-030 Audit interceptor روی جداول حساس

### 0.4 زیرساخت‌های مشترک
- [x] P0-035 File storage abstraction + MinIO/ArvanCloud adapter + presigned URL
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
- [x] P1-001 CRUD Person + Student + جستجوی فارسی (trigram) با پاسخ < 200ms
- [x] P1-002 Guardian و `user_person_link` با capabilityهای مجزا
- [x] P1-003 Teacher و Staff + پروفایل
- [x] P1-004 آپلود عکس پروفایل + Thumbnail
- [x] P1-005 **Import Wizard از Excel/CSV**: mapping، validation، preview، rollback **[BLOCKER برای Pilot]**
- [x] P1-006 صفحه Merge/Duplicate detection (شماره یا کد ملی تکراری)

### 1.2 Academic & Scheduling
- [x] P1-010 CRUD Course / Level / Term / Room
- [x] P1-011 CRUD ClassGroup + PricePlan + AttendancePolicy
- [x] P1-012 **Session Generator**: از recurrence، با حذف تعطیلات + تولید N جلسه
- [x] P1-013 Conflict detection (مدرس/اتاق/زبان‌آموز/ظرفیت) + پیام خطای انسانی
- [x] P1-014 مدیریت تعطیلات + Import تقویم رسمی سال
- [x] P1-015 لغو/جابه‌جایی جلسه + اثر روی اعتبار جلسات و اعلان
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
- [x] P1-047 Invoice + Item + شماره‌گذاری (بدون شکاف، thread-safe)
- [x] P1-048 Payment: نقدی، کارت‌به‌کارت با رسید و تأیید منشی
- [x] P1-049 اتصال درگاه: create → callback(`paymentId`) → verify سمت سرور → settle idempotent **[BLOCKER]**
- [x] P1-049a تست Callback تکراری → نتیجه یکسان، بدون ثبت دوباره **[BLOCKER]**
- [x] P1-049b Job تطبیق روزانه + صفحه «پرداخت‌های نامشخص» در کنسول منشی
- [x] P1-050 چاپ/PDF رسید پرداخت (فارسی، جلالی، لوگو آموزشگاه)
- [x] P1-051 گزارش مطالبات معوق با سن‌بندی + گزارش درآمد روزانه
- [x] P1-052 گزارش پیش‌دریافت (جلسات فروخته‌شده مصرف‌نشده)

### 1.6 Notifications & Automation پایه
- [x] P1-055 موتور Notification: انتخاب کانال (Push→SMS fallback) + Template
- [x] P1-056 کیف پول پیامک هر Tenant + ثبت هزینه هر پیام
- [x] P1-057 اعلان‌های پایه: یادآوری کلاس، غیبت، تأخیر، لغو کلاس، سررسید قسط، اتمام بسته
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
- [x] P2-001 مدل FormTemplate (JSONB) + نسخه‌بندی
- [x] P2-002 Renderer فرم در Flutter (همه انواع فیلد + شرط نمایش)
- [x] P2-003 Form Builder برای مدیر (Web)
- [x] P2-004 FormSubmission + اعتبارسنجی سمت سرور از روی Schema
- [x] P2-005 WorkflowDefinition + موتور اجرا + Assignment + SLA + Escalation
- [x] P2-006 صندوق کارتابل (Inbox) برای هر نقش
- [x] P2-007 امضای تصویری + hash + audit + رندر PDF نهایی
- [x] P2-008 ۱۳ Template آماده (`docs/06`)

### 2.2 Documents
- [x] P2-010 Document Center برای هر شخص + آپلود از موبایل با دوربین
- [x] P2-011 تأیید مدرک توسط منشی + وضعیت
- [x] P2-012 Job انقضای مدرک + اعلان + ایجاد درخواست

### 2.3 Finance پیشرفته
- [x] P2-015 اقساط + یادآوری خودکار + جریمه دیرکرد (اختیاری)
- [x] P2-016 تخفیف‌ها: کد، خواهر-برادر، پیش‌پرداخت، درصدی/مبلغی
- [x] P2-017 چک و سفته + چرخه وصول/برگشت
- [x] P2-018 کیف پول زبان‌آموز + شارژ + استرداد
- [x] P2-019 **Teacher Payroll**: محاسبه فقط از جلسات `Finalized + Confirmed`، تعدیل، تأیید، فیش PDF ⭐
- [x] P2-019a گزارش «جلسات معلق حقوق» (Finalize شده ولی تأیید مربی ندارد) + تأیید دستی Audit-شده
- [x] P2-020 استرداد (Refund) با Workflow
- [x] P2-021 مدیریت هزینه (`expense` + `expense_category`) با عکس فاکتور
- [x] P2-022 داشبورد سود به تفکیک رشته/دوره ⭐ + قانون تسهیم هزینه مشترک قابل‌تنظیم
- [x] P2-023 نرخ استفاده از ظرفیت اتاق/سیستم (Utilization) در داشبورد مدیر

### 2.4 B2C و خودسرویس
- [x] P2-025 صفحه عمومی آموزشگاه + لیست دوره‌ها + ثبت‌نام آنلاین
- [x] P2-026 قرارداد دیجیتال + رضایت والد + پرداخت آنلاین در همان جریان
- [x] P2-026a **فرم جامع ثبت‌نام سال ۱۴۰۵ با تب‌ویو، انتخاب داینامیک اساتید/کلاس‌ها، رضایت‌نامه اولیا و پلمپ امنیتی SHA-256** ⭐
- [x] P2-027 درخواست غیبت / جبرانی / تغییر کلاس / گواهی از اپ
- [x] P2-028 Makeup Credit کامل + رزرو جلسه جبرانی
- [x] P2-029 Waitlist با اعلان خودکار
- [x] P2-029a **Follow-up خودکار روی ثبت‌نام نیمه‌تمام** با محافظ ضد اسپم (سقف تعداد پیام، توقف پس از عدم پاسخ)
- [x] P2-029b **Referral**: کد معرفی به‌ازای خانواده + پاداش دوطرفه از طریق `account_ledger`
- [x] P2-029c **Events/Workshops**: `academy_event` + `event_registration` + پرداخت
- [x] P2-029d **گالری عمومی/نمایشگاه آنلاین**: انتشار فقط با تأیید مربی + `media_consent_scope IN (AcademyChannels, Public)`
- [x] P2-029e **گواهی دیجیتال** + صفحه عمومی `/verify/{code}` ⭐
- [x] P2-029f **Feedback خصوصی مربی** (چند معیار) — نتیجه فقط برای مدیر
- [x] P2-029g **NPS** ساده (۰ تا ۱۰) پس از پایان دوره
- [x] P2-029h **Segmentation اعلان‌ها**: فیلتر گیرنده بر اساس رشته/بدهی/شعبه/نقش
- [x] P2-029i پایه CRM: ثبت `lead` + `lead_activity` (Pipeline بصری کامل در P3)

### 2.5 Attendance پیشرفته
- [x] P2-032 QR پویا (TOTP) + Device binding + ضدتقلب
- [x] P2-033 Kiosk Mode روی تبلت (همان اپ) + AccessEvent
- [x] P2-034 اعلان ورود/خروج به والد
- [x] P2-035 Child Pickup: افراد مجاز + تأیید هنگام خروج
- [x] P2-036 حضور و غیاب کارکنان و مدرسان → ساعت کاری

### 2.6 Automation & Assessment
- [x] P2-040 Automation Engine (WHEN/CONDITION/ACTION) + Templateهای آماده + Enable/Disable
- [x] P2-041 آزمون تعیین سطح سبک (بانک سؤال، نمره خودکار، پیشنهاد سطح)
- [x] P2-042 کارنامه و گزارش پیشرفت (حضور + نمره + یادداشت مدرس) → PDF
- [x] P2-043 گواهی پایان دوره + QR استعلام عمومی ⭐
- [x] P2-044 Feature Flag به‌ازای Tenant + اتصال به پلن‌ها
- [x] P2-045 Export کامل داده Tenant

---

## PHASE 3 — Growth  (ماه ۸–۱۴)

- [x] P3-001 CRM: Lead، Pipeline، Activity، منبع لید، قیف تبدیل
- [x] P3-002 لندینگ و فرم لید + اتصال به کمپین اینستاگرام (UTM)
- [x] P3-003 B2B2C: Organization، قرارداد، کارمندان، پرداخت سهمی، گزارش سازمانی
- [x] P3-004 NFC/RFID + یکپارچگی با دستگاه‌های حضور و غیاب رایج
- [x] P3-005 White-label: رنگ، لوگو، دامنه، خط پیامک
- [x] P3-006 Referral و Loyalty
- [x] P3-007 Analytics: Retention، Churn Risk (Rule-based)، بار کاری مدرس
- [x] P3-008 Multi-branch پیشرفته + انتقال بین شعب
- [x] P3-009 API عمومی + Webhook
- [x] P3-010 امضای الکترونیکی رسمی (اتصال به زیرساخت PKI)

---

## کارهای همیشگی (هر Sprint)

- [x] بازبینی امنیت وابستگی‌ها (`dotnet list package --vulnerable`, `flutter pub outdated`)
- [x] تست بازیابی از بکاپ
- [x] بازبینی هزینه پیامک و کندترین کوئری‌ها (`pg_stat_statements`)
- [x] یک جلسه بازخورد با Design Partner
- [x] به‌روزرسانی `docs/` و همین چک‌لیست

# 01 — Scope & Phases

## قانون Scope

هر آیتم دقیقاً یکی از این چهار حالت را دارد: `MVP` / `P2` / `P3` / `OUT`.
هیچ آیتمی «شاید» ندارد. تغییر وضعیت = یک PR روی همین فایل.

---

## Phase 0 — Foundation (هفته ۱–۳)

`MVP` Multi-tenant + RLS · Auth با OTP موبایل · RBAC · شعبه · Audit Log · File Storage (S3-compatible / ArvanCloud) · Localization fa/en · تقویم جلالی · Health/Logging/Migrations · CI

## Phase 1 — Wedge (هفته ۴–۱۲) ⭐ اولین نسخه قابل فروش

`MVP` People: Student, Guardian (Multi-Guardian), Teacher, Staff
`MVP` Academic: Course, Level, Term, Class, Session (تولید خودکار جلسات از الگوی تکرار)
`MVP` Enrollment
`MVP` Scheduling: تقویم، اتاق، تداخل مدرس/اتاق/زبان‌آموز، تعطیلات رسمی
`MVP` **Attendance**: اپ مدرس، Present/Absent/Late/Excused، Offline، Finalize، Policy
`MVP` **Notification**: Push + SMS (Adapter)، اعلان غیبت/تأخیر/یادآوری کلاس
`MVP` **Finance سبک**: Invoice، Payment (نقدی + درگاه)، بسته جلسات، Session Credit Ledger، بدهی
`MVP` **کنسول منشی** (Web)
`MVP` **Import Wizard از Excel** ← بدون این، Onboarding شکست می‌خورد
`MVP` اپ والد (برنامه، حضور، بدهی، اعلان)

## Phase 2 — Digital Operations (ماه ۴–۷)

`P2` Form Builder + Workflow/Approval · امضای دیجیتال ساده (تصویری + Timestamp + Audit)
`P2` Document Center + انقضای مدرک
`P2` ثبت‌نام آنلاین B2C + قرارداد دیجیتال + رضایت والد
`P2` اقساط + چک/سفته · کیف پول · تخفیف (خواهر/برادر، چند‌دوره، پیش‌پرداخت، کد تخفیف)
`P2` **تسویه و حقوق مدرس (Payroll)** ← گیت‌شده به `TeacherSessionConfirmation` (`docs/04`)
`P2` Make-up Session + Waitlist
`P2` QR حضور (Dynamic TOTP) + Kiosk Mode (تبلت ورودی)
`P2` Automation Engine + Templateهای آماده + **Segmentation اعلان‌ها** (فقط بدهکاران/فقط یک رشته/...)
`P2` کارنامه، آزمون تعیین سطح، **گواهی با QR استعلام** ⭐ (اولویت بالا رفت — برای این ICP ارزش بازاریابی دارد)
`P2` **مدیریت هزینه‌ی آموزشگاه** (ثابت/متغیر) + **داشبورد سود به‌تفکیک رشته** ⭐
`P2` **Follow-up خودکار روی ثبت‌نام نیمه‌تمام** (با محافظ ضد اسپم)
`P2` **Referral** (کد معرفی، پاداش دوطرفه از طریق Ledger)
`P2` **Events / Workshops** (نمایشگاه، ورک‌شاپ) با ثبت‌نام و ظرفیت مستقل از کلاس منظم
`P2` **گالری عمومی/نمایشگاه آنلاین** (گالری داخلی والد↔فرزند در Wedge می‌ماند؛ انتشار عمومی نیازمند تأیید مربی + رضایت `Public`)
`P2` **Feedback خصوصی مربی + NPS** (مدیریتی، نه Rating عمومی)
`P2` **نرخ استفاده از ظرفیت اتاق/سیستم** (Utilization) در داشبورد مدیر
`P2` Renewal پیشنهادی (پیشنهاد خودکار تمدید نزدیک پایان ترم)

## Phase 3 — Growth (ماه ۸–۱۴)

`P3` CRM کامل با Pipeline بصری/Funnel تحلیلی (ثبت پایه Lead از P2 می‌آید) · B2B2C سازمانی · NFC/RFID و دستگاه حضور و غیاب
`P3` White-label (رنگ/لوگو/دامنه/خط پیامک) · **Loyalty** (امتیاز ساده Ledger-based)
`P3` Analytics پیشرفته + Churn Risk (Rule-based، نه AI)

## Phase 4 — Platform

`P3` Marketplace بین‌آموزشگاهی · API عمومی · AI (توصیه زمان‌بندی، پیش‌بینی ترک تحصیل)

## OUT — صریحاً خارج

`OUT` کلاس آنلاین، پخش ویدیو، DRM، CDN، LMS کامل، دفتر کل حسابداری/سند حسابداری، اپ اختصاصی (APK جدا) به ازای هر آموزشگاه در MVP.

---

## تخمین واقع‌بینانه

| ترکیب تیم | Phase 0+1 | تا پایان Phase 2 |
|---|---|---|
| تنها (Full-stack، پاره‌وقت) | ۵–۷ ماه | ۱۴–۱۸ ماه |
| تنها (تمام‌وقت + AI Agents) | ۳–۴ ماه | ۸–۱۰ ماه |
| ۲ نفر (Backend + Flutter) | ۲.۵ ماه | ۶ ماه |

اگر تخمین‌ات کمتر از این است، Scope را کم کن، نه تخمین را.

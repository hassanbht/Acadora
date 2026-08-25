# Academy OS — Project Brain

> پلتفرم یکپارچه مدیریت، دیجیتال‌سازی و اتوماسیون آموزشگاه (بازار ایران)

این ریپو «مغز پروژه» است: قبل از نوشتن هر خط کد، منبع حقیقت (source of truth) برای دامنه، معماری، اسکیمای دیتابیس، قراردادهای تیم و چک‌لیست ساخت.

## نقشه فایل‌ها

| فایل | چیست |
|---|---|
| `docs/00-PRODUCT-VISION.md` | تعریف محصول، Positioning، Wedge استراتژی |
| `docs/01-SCOPE-AND-PHASES.md` | چه چیزی در کدام فاز — و چه چیزی صریحاً خارج از Scope است |
| `docs/02-DOMAIN-MODEL.md` | Bounded Contextها، Aggregateها، Domain Events |
| `docs/03-ARCHITECTURE.md` | Backend/Frontend/Infra، تصمیم‌های فنی با دلیل |
| `docs/04-ATTENDANCE-SPEC.md` | ⭐ قلب محصول — مشخصات کامل حضور و غیاب |
| `docs/05-FINANCE-SPEC.md` | مالی، Session Credit Ledger، اقساط، تسویه مدرس |
| `docs/06-FORMS-WORKFLOW-SPEC.md` | Form Builder + Workflow Engine |
| `docs/07-OFFLINE-SYNC-SPEC.md` | Outbox/Command Sync برای اپ مدرس |
| `docs/08-IRAN-CONTEXT.md` | تقویم جلالی، پرداخت، پیامک، مجوزها، حقوقی |
| `docs/09-SECURITY-MULTITENANCY.md` | RLS، RBAC، Audit، حریم خصوصی |
| `docs/10-IMPROVEMENTS.md` | ⭐ ۲۱ پیشنهاد بهبود روی طرح اولیه |
| `docs/11-GO-TO-MARKET.md` | Pilot، قیمت‌گذاری، Onboarding |
| `docs/12-OPEN-QUESTIONS.md` | سؤالات باز باقی‌مانده (Q1/Q7 پاسخ داده شد) |
| `docs/13-ICP-KIDS-CREATIVE.md` | ⭐ ICP قفل‌شده و ۹ تفاوت بنیادی آن |
| `db/schema.sql` | DDL هسته PostgreSQL |
| `db/seed.sql` | داده نمونه برای توسعه |
| `WEDGE-12-WEEKS.md` | ⭐ **برنامه اجرایی فعلی** — ۱۲ هفته تا Pilot |
| `BUILD-CHECKLIST.md` | بک‌لاگ کامل، ۱۴۵ تسک قابل تیک‌زدن |
| `.claude/skills/*` | Skillهای Agent برای Claude Code / OpenCode |
| `agents/AGENTS.md` | تعریف تیم چند-Agent و مرزهایشان |

## ترتیب خواندن (بار اول)

1. `docs/13-ICP-KIDS-CREATIVE.md` — مشتری هدف و ۹ تفاوت آن
2. `docs/02-DOMAIN-MODEL.md` — ERD، Aggregateها، ۱۵ Invariant
3. `db/schema.sql` — پیاده‌سازی همان مدل
4. `WEDGE-12-WEEKS.md` — شروع به ساخت
5. `docs/12-OPEN-QUESTIONS.md` — سؤالات باقی‌مانده

## قوانین ثابت پروژه (هرگز نقض نشود)

1. هیچ Query بدون `tenant_id` — در سطح DB با RLS اجباری می‌شود، نه فقط EF Filter.
2. همه زمان‌ها در DB به `timestamptz` و UTC. تبدیل جلالی فقط در لایه Presentation.
3. پول = `numeric(18,0)` بر حسب **ریال**، هرگز float. نمایش به تومان در UI.
4. حذف فیزیکی ممنوع — `deleted_at` + Audit.
5. هر تغییر مالی و هر Finalize حضور و غیاب → رکورد Append-only در Ledger/Audit.
6. شماره موبایل = هویت اصلی. یک شماره می‌تواند چند Profile داشته باشد.
7. `Person ≠ User` و `BillingAccount ≠ Student`. کودک می‌تواند هیچ User نداشته باشد.
8. هیچ اثر یا عکس کودکی بدون `media_consent_scope` مجاز منتشر نمی‌شود.
9. هیچ Feature جدیدی بدون آپدیت `BUILD-CHECKLIST.md` و این ریپو مرج نمی‌شود.

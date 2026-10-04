# Acadora (Academy OS) — Golden Master Release (v1.0.0)

> پلتفرم جامع، چندمستأجری و ماژولار مدیریت، آموزش و اتوماسیون مالی آموزشگاه‌های تخصصی کودکان و نوجوانان (بازار ایران)

سیستم **Acadora (آکادورا)** بر پایه اصول معماری Modular Monolith، رویکرد دامنه-محور (DDD)، لایه‌بندی عمودی (Vertical Slice) و استاندارد‌های امنیتی پیشرفته طراحی شده و با **۹۶۸ آزمون خودکار** (۲۹۰ دامنه + ۳۸۵ API + ۲۹۳ موبایل) تائید گردیده است. اجرای کامل تست‌های API **نیازمند Docker Desktop روشن** است (۲۴ تست روی Testcontainers/PostgreSQL اجرا می‌شوند).

---

## قوانین ۱۰ گانه شکست‌ناپذیر سیستم (The 10 Unbreakable Invariants)

1. **هیچ کوئری بدون `tenant_id`**: اعمال Row Level Security (RLS) در PostgreSQL و Global Query Filters در EF Core.
2. **پول = `numeric(18,0)` بر حسب ریال**: استفاده انحصاری از Value Object پول (`Money`) و حذف کامل انواع اعشاری شناور.
3. **زمان = `timestamptz` UTC**: ذخیره زمان به صورت UTC در دیتابیس؛ تبدیل جلالی فقط در لایه Presentation با تزریق `IClock`.
4. **حذف فیزیکی ممنوع**: حذف منطقی با `deleted_at_utc` همراه با Audit Log کامل.
5. **Ledgerها فقط-افزودنی‌اند (Append-Only)**: دفاتر کل `account_ledger` و `session_credit_ledger` فاقد UPDATE هستند و با ورودی معکوس اصلاح می‌شوند.
6. **رویداد مالی فقط از `session.finalized`**: کسر اعتبار جلسه فقط پس از ثبت تأییدیه استاد (`TeacherSessionConfirmation`) مجاز است.
7. **عدم Merge خودکار داده‌های مالی در Sync آفلاین**: در هنگام تعارض، تصمیم‌گیری به کاربر واگذار می‌شود.
8. **الزام Idempotency**: تمامی درخواست‌های POST مالی دارای `Idempotency-Key` بوده و تراکنش تکراری ثبت نمی‌شود.
9. **حفظ حریم خصوصی در لاگ**: ماسک خودکار OTP، توکن، کدملی و شماره کارت.
10. **به‌روزرسانی مستندات و چک‌لیست**: تطابق کامل مستندات فنی و آزمون‌های خودکار در تمام فازهای توسعه.

---

## معماری و ساختار مخزن (Repository Structure)

```
Acadora/
├── .github/workflows/ci.yml         # پایپ‌لاین CI/CD گیت‌هاب اکشنز (.NET 10 & Flutter)
├── db/                              # اسکریپت‌های DDL و RLS دیتابیس PostgreSQL
│   └── schema.sql
├── docker-compose.yml               # اورکستراسیون Production با Postgres 16، Redis 7 و API
├── src/
│   ├── backend/                     # معماری Modular Monolith در ASP.NET Core (.NET 10)
│   │   ├── Acadora.SharedKernel/    # اشیاء پایه، Money VO، نتیجه Result<T> و IClock
│   │   ├── Acadora.Modules.Core/    # مدیریت اشخاص، نقش‌ها، احراز هویت و RLS Guard
│   │   ├── Acadora.Modules.Academic/# کاتالوگ دوره‌ها، کلاس‌ها، حضور و غیاب، گیمیفیکیشن و مدارک
│   │   ├── Acadora.Modules.Finance/ # فاکتورها، اقساط، چک صیادی، حقوق اساتید و دفاتر کل
│   │   ├── Acadora.Infrastructure/  # نگاشت‌های EF Core، صف Outbox، پشتیبان‌گیری و بنچ‌مارک
│   │   ├── Acadora.Api/             # Minimal API Endpoints، FluentValidation و پروب‌های سلامت
│   │   └── Dockerfile               # بیلد چندمرحله‌ای سبک کانتینری
│   └── mobile/
│       └── acadora_mobile/          # اپلیکیشن چندپوسته فلاتر (والدین، هنرجو، استاد، پرسنل، کیوسک)
└── tests/
    └── backend/                     # ۶۷۵+ تست دامنه و اینتگریشن بک‌اند (+۲۹۳ تست فلاتر در mobile)
```

---

## راهنمای راه‌اندازی و اجرای سریع (Quick Start)

### ۱. اجرای استک کامل با Docker Compose:
```bash
docker-compose up -d --build
```

### ۲. بررسی وضعیت سلامت سرویس‌ها (Live Health Probes):
- پروب زنده بودن وب‌سرور: `GET http://localhost:8080/healthz/live`
- پروب اتصال به دیتابیس: `GET http://localhost:8080/healthz/ready`
- پروب صف پیام‌های Outbox: `GET http://localhost:8080/healthz/outbox`

### ۳. اجرای کلیه آزمون‌های سیستم:
```powershell
# پیش‌نیاز: Docker Desktop باید روشن باشد (۲۴ تست API از Testcontainers/PostgreSQL استفاده می‌کنند)

# اجرای تست‌های بک‌اند (290 Domain + 385 API = 675 Tests)
cd tests/backend
dotnet test --nologo

# اجرای تست‌های کلاینت موبایل (293 Tests)
cd ../../src/mobile/acadora_mobile
flutter test
```

---

## وضعیت آزمون‌ها (968/968 Passed)

| بخش | تست‌های پاس‌شده | درصد موفقیت |
|---|---|---|
| Domain Tests (Acadora.Domain.Tests) | **290 / 290** | 100% Green |
| API & Integration Tests (Acadora.Api.Tests، شامل ۲۴ تست Testcontainers) | **385 / 385** | 100% Green |
| Flutter Tests (ویجت‌ها، کنترلرها و تجربه‌های چندپوسته) | **293 / 293** | 100% Green |
| **مجموع کل آزمون‌های سیستم** | **968 / 968** | **100% Green** |


# 03 — Architecture

## Stack (تصمیم نهایی، با دلیل)

| لایه | انتخاب | چرا |
|---|---|---|
| Backend | ASP.NET Core (.NET 10), C# | تخصص موجود تیم؛ EF Core بالغ؛ Hosting ارزان روی Linux |
| DB | PostgreSQL 16+ | JSONB برای Form Builder، RLS برای Multi-tenant، هزینه، Full-text فارسی |
| Cache/Queue | Redis (اختیاری در MVP) | Rate limit، QR TOTP، SignalR backplane |
| Mobile/Desktop | Flutter (یک Codebase) | تخصص موجود؛ Student/Parent/Teacher/Kiosk |
| Admin Web | Flutter Web **یا** Blazor/React | ← تصمیم باز، `docs/12` سؤال ۴ |
| Local DB (اپ مدرس) | **Drift** | آفلاین اجباری؛ تخصص موجود |
| Storage | S3-compatible (ArvanCloud / MinIO) | داده داخل ایران |
| Realtime | SignalR | اعلان لحظه‌ای منشی/والد |

## سبک معماری

```
Modular Monolith + Clean Architecture + Vertical Slice + Selective CQRS
```
- **Modular Monolith** نه Microservice. با تیم کوچک، Microservice = خودکشی.
- هر ماژول: `Academy.Modules.Attendance/{Domain, Application, Infrastructure, Endpoints}`
- **Selective CQRS**: فقط Query سنگین (داشبورد، گزارش، جستجو) مدل خواندنی جدا دارد.
  `CreateStudent` نیازی به Command/Handler/Validator/Behavior ندارد — MediatR را همه‌جا نریز.
- ارتباط بین ماژول‌ها: Event (Outbox) یا Interface عمومی — نه DbContext مشترک.

```
src/
├── Academy.Api/                 (Host, Minimal API, Auth, Swagger)
├── Academy.SharedKernel/        (Result, Money, JalaliDate, TenantContext, Errors)
├── Academy.Modules.Platform/
├── Academy.Modules.People/
├── Academy.Modules.Academic/
├── Academy.Modules.Scheduling/
├── Academy.Modules.Attendance/
├── Academy.Modules.Finance/
├── Academy.Modules.DigitalOps/
├── Academy.Modules.Comms/
└── Academy.Infrastructure/      (EF, Storage, Sms, Payment adapters, Outbox)

app/  (Flutter)
├── lib/core/            (di, network, storage, theme, l10n, jalali)
├── lib/data/            (drift db, dtos, repositories, sync)
├── lib/features/
│   ├── auth/  attendance/  schedule/  finance/  documents/  notifications/
└── lib/experiences/     (student_shell, parent_shell, teacher_shell, kiosk_shell)
```

## یک Codebase، چند Experience (Flutter)

پس از Login، سرور `capabilities[]` برمی‌گرداند و اپ Shell مناسب را می‌سازد.
اگر یک User هم والد باشد هم مدرس → Profile Switcher در بالای صفحه.

```dart
// نه: if (user.isTeacher)
// بله:
if (session.can(Capability.attendanceFinalize)) { ... }
```

## API

- REST + `/api/v1`، JSON، خطا با RFC7807 ProblemDetails
- Auth: JWT کوتاه‌مدت (۱۵ دقیقه) + Refresh Token چرخشی، Login با OTP پیامکی
- هر پاسخ لیستی: Cursor Pagination (نه Offset — داده زیاد می‌شود)
- Idempotency: هدر `Idempotency-Key` روی همه POSTهای مالی و Sync
- نسخه‌بندی موبایل: هدر `X-App-Version` + endpoint `/v1/app/min-version` برای Force Update

## Deployment

```
Docker Compose (MVP)  →  Postgres + API + MinIO + Nginx + Backup sidecar
هاست: داخل ایران (ابر آروان / پارس‌پک) به‌دلیل الزام داده و پینگ درگاه بانکی
CI: GitHub Actions یا Gitea Actions (خودمیزبان) — build, test, migration check, apk/ipa
```

Backup: `pg_dump` روزانه + WAL archiving + تست بازیابی ماهانه (تسک در چک‌لیست).

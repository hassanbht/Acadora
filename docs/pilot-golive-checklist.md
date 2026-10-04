# چک‌لیست راه‌اندازی آموزشگاه Pilot (Go-Live)

> مسیر رسمی: Pilot = محیط **Production** با یک tenant ([deployment-environments.md](deployment-environments.md)).
> رویه‌های عملیاتی کامل (deploy، بکاپ، رول‌بک، چرخش اسرار) در [operations-runbook.md](operations-runbook.md) است؛ این سند فقط
> گام‌های «از صفر تا ورود اولین کاربر» را با مقادیر واقعی جمع می‌کند.
> seed دمو در Production هرگز اجرا نمی‌شود — آموزشگاه فقط از مسیر Onboarding ساخته می‌شود (با ورود OTP مالک).

---

## گام ۱ — آماده‌سازی سرور و فایل `.env`

```bash
cp .env.example .env
# هر secret را تولید کنید (حداقل ۳۲ کاراکتر تصادفی):
python -c "import secrets;print(secrets.token_urlsafe(48))"
```

مقادیر `.env` برای Pilot:

| متغیر | مقدار |
|---|---|
| `ACADORA_ENVIRONMENT` | `Production` |
| `POSTGRES_PASSWORD` / `APP_DB_PASSWORD` | دو رمز جدا (مالک DB فقط برای migrate/بکاپ؛ API با `acadora_app` بدون BYPASSRLS) |
| `JWT_KEY` / `STORAGE_SIGNING_SECRET` / `QR_SECRET` / `PAYMENT_ENCRYPTION_KEY` | تصادفی ≥۳۲ کاراکتر؛ `PAYMENT_ENCRYPTION_KEY` را در مخزن اسرار هم نگه دارید (گم‌شدنش اعتبار درگاه‌های ذخیره‌شده را می‌سوزاند) |
| `PUBLIC_BASE_URL` | آدرس https واقعی (برای بازگشت درگاه پرداخت) |
| `SMS_PROVIDER` | `Medianasms` (یا `Kavenegar`) — **در Production مقدار `Mock` رد می‌شود** |
| `MEDIANASMS_API_KEY` / `MEDIANASMS_ORIGINATOR` / `MEDIANASMS_PATTERN_OTP_LOGIN` | کلید پنل، خط ارسال، کد پترن تأییدشده (متغیر پترن `%code%`) — **فعلاً می‌تواند خالی بماند؛ قبل از گام ۵ پر شود** |
| `FIREBASE_CREDENTIALS_PATH` | اختیاری؛ خالی = push خاموش |
| `CORS_ALLOWED_ORIGIN` | دامنهٔ وب ادمین |

نسخهٔ بدون CI/CD — build محلی با ردیابی release (runbook §2 گام ۰):

```bash
export ACADORA_VERSION=0.7.0 ACADORA_GIT_COMMIT=$(git rev-parse HEAD) \
       ACADORA_BUILD_NUMBER=manual-$(date -u +%Y%m%d%H%M) \
       ACADORA_BUILD_TIME_UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)
docker compose build acadora-api
```

## گام ۲ — دیتابیس + migrate-only (بدون seed)

```bash
C="docker compose"          # در صورت جدایی .env: اضافه کنید --env-file /path/.env
$C up -d acadora-db
$C exec acadora-db pg_isready -U acadora_admin -d acadora_production
$C --profile migrate run --rm acadora-migrate    # مهاجرت صریح؛ خروجی غیر صفر = توقف (runbook §4)
```

- در Production سیدو دادهٔ نمایشی هرگز اجرا نمی‌شود؛ جداول خالی شروع می‌شوند.
- اگر API را بدون migrate اجرا کنید، با پیام «N pending database migration(s)» شروع نمی‌شود (رفتار عمدی).

## گام ۳ — اجرای API و تأیید سلامت

```bash
$C up -d acadora-api
API=http://127.0.0.1:8080
curl -fsS $API/healthz/live     # version/commit/latestMigration = همین release
curl -fsS $API/healthz/ready    # 200 + database Connected + migrations UpToDate + dbRoleBypassesRls false
curl -fsS $API/healthz/outbox   # deadLetteredOutboxMessages 0
curl -s -o /dev/null -w '%{http_code}\n' $API/api/v1/finance/invoices   # 401 (احراز هویت فعال)
curl -s -o /dev/null -w '%{http_code}\n' $API/swagger/v1/swagger.json   # 404 در Production
docker logs --since 10m acadora-api 2>&1 | grep -E '"LogLevel":"(Error|Critical)"' | head
```

## گام ۴ — ثبت آموزشگاه Pilot (Onboarding)

```bash
curl -fsS -X POST $API/api/v1/platform/tenants/onboard \
  -H 'Content-Type: application/json' \
  -d '{
    "name": "نام واقعی آموزشگاه",
    "slug": "pilot-academy-slug",
    "ownerFullName": "نام و نام‌خانوادگی مالک",
    "ownerMobile": "09xxxxxxxxx",
    "ownerEmail": "owner@example.ir"
  }'
```

- قواعد: `slug` فقط حروف کوچک انگلیسی/عدد/خط‌تیره (تا ۶۴)؛ `ownerMobile` الزامی؛ ایمیل‌ها اختیاری ولی اگر داده شوند معتبر باشند.
- پاسخ ۲۰۱: `tenantId`، `centralBranchId`، `ownerPersonId`، `seededRolesCount: 8` — **tenantId و slug را یادداشت کنید.**
- محدودیت نرخ: حداکثر ۳ درخواست در ساعت برای هر شماره مالک (`onboarding.rate_limited`).
- همان slug در اپ موبایل برای ورود خانواده ارسال می‌شود (`tenantSlug`)؛ اسلاگ ناشناخته ← جست‌وجوی سراسری.

## گام ۵ — ورود مالک با OTP (نیازمند پیکربندی SMS)

بدون تحویل واقعی SMS ورود ممکن نیست (OTP تنها مسیر bootstrap مالک است). پس **قبل از این گام، گام ۶ را کامل کنید.**

```bash
curl -fsS -X POST $API/api/v1/auth/send-otp   -H 'Content-Type: application/json' -d '{"phoneNumber":"09xxxxxxxxx"}'
# کد روی موبایل مالک می‌رسد:
curl -fsS -X POST $API/api/v1/auth/verify-otp -H 'Content-Type: application/json' -d '{"phoneNumber":"09xxxxxxxxx","code":"12345"}'
```

- نقش پاسخ باید `AcademyOwner` با دسترسی کامل (شامل `academy.settings`) باشد — همین مسیر در
  `PlatformOnboardingDeviceBindingAndAuditTests` پوشش داده شده است.
- **تمرین خشک قبل از رسیدن خط ارسال (اختیاری):** یک محیط Staging موقت با `ACADORA_ENVIRONMENT=Staging` و
  `SMS_PROVIDER=Mock` بالا بیاورید — آنجا Mock مجاز است و می‌توانید onboarding و سلامت سرویس را تمرین کنید
  (در Production Mock رد می‌شود؛ تمرین را با DB دومی و جدا انجام دهید).

## گام ۶ — پیکربندی SMS Pilot (بعداً توسط مالک)

در `.env` مقدارها را بگذارید و سرویس را بازراه‌اندازی کنید:

```bash
SMS_PROVIDER=Medianasms
MEDIANASMS_API_KEY=<کلید دسترسی پنل>
MEDIANASMS_ORIGINATOR=<خط ارسال>
MEDIANASMS_BASE_URL=https://<میزبان REST فعلی پنل Mediana>   # الزاماً https
MEDIANASMS_PATTERN_OTP_LOGIN=<کد پترن تأییدشدهٔ OTP با متغیر %code%>
$C up -d acadora-api
```

تست: گام ۵ را تکرار کنید — این بار کد واقعاً به موبایل مالک می‌رسد. شکست تحویل ← خطای
`otp.delivery_failed` و آلارم HIGH (runbook §17).

## گام ۷ — دودآزمایی واقعی با حساب‌های Pilot

چک‌لیست کامل در [PRODUCTION-READINESS.md](PRODUCTION-READINESS.md) §Smoke؛ خلاصه:

ورود پرسنل (OTP) · جست‌وجوی هنرجو · ثبت‌نام (quote → create → invoice) · وضعیت پرداخت ·
نمایش ثبت‌نام در Student 360 · ثبت حضور برای کلاس تخصیص‌یافته · **مدرس نمی‌تواند کلاس غیر خودش را باز کند** ·
**ولی فقط فرزندان پیوندشده را می‌بیند** · ورود خانواده با موبایل/کد ملی + رمز اولیه `123456` ←
اجبار تغییر رمز (`mustChangePassword`) · لاگ‌ها بدون Error غیرمنتظره.

> نکته: حذف پیوند ولی/تکلیف/کارنامه اکنون حذف نرم است (قانون ۴ — گذر چهارم ممیزی)؛ اگر در دودآزمایی
> حذف کردید، ردیف در DB باقی می‌ماند و از رابط کاربری ناپدید می‌شود — رفتار صحیح همین است.

## گام ۸ — درگاه پرداخت tenant (اختیاری روز اول)

مالک/مدیر با دسترسی finance: `POST /api/v1/finance/gateways/config` (SizPay یا PayPing با اعتبار **live**) و سپس
`POST /api/v1/finance/gateways/test`. اعتبارها با `PAYMENT_ENCRYPTION_KEY` رمز می‌شوند و هرگز در پاسخ GET برنمی‌گردند
جزئیات: runbook §13.

## گام ۹ — بکاپ زمان‌بندی‌شده

```bash
$C exec acadora-db sh /backup/scripts/backup.sh        # یک‌بار دستی: خروجی .dump/.sha256/.integrity.txt
```

زمان‌بندی روزانه + انتقال نسخهٔ پشتیبان به محل خارج از سرور + تست دوره‌ای بازگردانی
(`restore-verify.sh`) — بر اساس §7 runbook. **سیاست نگهداری: تصمیم مالک.**

---

## چک‌لیست نهایی

- [ ] `.env` کامل با secretهای تصادفی (گام ۱)
- [ ] `acadora-migrate` با موفقیت؛ `latestMigration` باینری = دیتابیس (گام ۲)
- [ ] هر چهار healthz سبز؛ 401 روی endpoint محافظت‌شده؛ Swagger 404 (گام ۳)
- [ ] 201 از Onboarding؛ tenantId و slug ثبت شد؛ ۸ نقش seed شد (گام ۴)
- [ ] SMS پیکربندی شد؛ ورود OTP مالک واقعی موفق؛ نقش `AcademyOwner` (گام‌های ۵–۶)
- [ ] دودآزمایی §Smoke کامل با حساب‌های واقعی Pilot (گام ۷)
- [ ] درگاه live tenant + تست موفق (گام ۸ — اختیاری روز اول)
- [ ] بکاپ دستی موفق + زمان‌بندی فعال (گام ۹)

بعد از این چک‌لیست، Pilot عملاً روی همان زیرساخت Production و با همان ضمانت‌های امنیتی (RLS، بدون seed،
بدون Swagger، Mock ممنوع) کار می‌کند؛ برای آموزشگاه دوم به بعد، فقط گام ۴ تا ۸ تکرار می‌شود.

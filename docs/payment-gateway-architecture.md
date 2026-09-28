# Payment Gateway Architecture — Multi-Tenant Payments & SizPay Integration

## ۱. مرور کلی معماری (Architecture Overview)

معماری پرداخت در سامانه آکادورا (Acadora) بر مبنای اصل **«جداسازی درگاه پرداخت از منطق تجاری و تسویه مالی»** پیاده‌سازی شده است:

```
Tenant (آموزشگاه)
       ↓
TenantPaymentConfig (اعتبارنامه رمزنگاری‌شده اختصاصی آموزشگاه)
       ↓
IPaymentGateway Provider Adapter (SizPay / PayPing / Sandbox)
       ↓
Shared OnlinePaymentService Pipeline (سرویس مشترک)
       ↓
Row-Locked Idempotent Settlement (تسویه قطعی و بدون تکرار)
       ↓
Account Ledger + Invoice State + Registration Approved + Enrollment
```

در این مدل:
1. ارائه‌دهنده درگاه پرداخت (Provider) صرفاً یک آداپتر تعویض‌پذیر است.
2. انتخاب درگاه و اعتبارنامه منحصراً در سمت سرور و بر اساس کانتکست آموزشگاه (`TenantId`) فاکتور انجام می‌شود.
3. کلاینت (Flutter یا وب) هیچ دخل و تصرفی در انتخاب اعتبارنامه، تغییر مبالغ، یا اعلام وضعیت موفقیت ندارد.

---

## ۲. انتساب و ذخیره‌سازی اعتبارنامه‌های اختصاصی آموزشگاه (Tenant Gateway Configuration & BYOG)

بر اساس سند `docs/14-PAYMENT-PAYPING.md` و نیازمندی‌های فاز ۵، هر آموزشگاه می‌تواند درگاه مستقیم خود را متصل کند (Bring Your Own Gateway - BYOG).

### مدل موجودیت `TenantPaymentConfig`
- **جدول:** `tenant_payment_config`
- **فیلدها:**
  - `TenantId`: شناسه آموزشگاه (دارای ایندکس یکتا ترکیبی با `Provider`)
  - `Provider`: نوع درگاه (`PaymentProvider.PayPing = 1`, `PaymentProvider.SizPay = 4`, `Sandbox = 3`)
  - `EncryptedCredentials`: داده‌های اتصال رمزنگاری‌شده با الگوریتم **AES-256-GCM**
  - `CredentialHint`: ماسک نمایشی امن (مثلاً `••••5678`) جهت نمایش وضعیت به مدیر در کنسول
  - `IsActive`: وضعیت فعال/غیرفعال بودن درگاه
  - `IsSandbox`: مشخص‌کننده محیط تستی یا پروداکشن
  - `LastVerifiedAtUtc` / `LastError`: رهگیری سلامت اتصال

### محرمانگی کلیدها و `IPaymentCredentialProtector`
- کلیدهای خام درگاه (مانند `MerchantID`، `TerminalID`، `SignKey` یا `ApiKey`) هرگز به صورت متن خام در دیتابیس ذخیره نمی‌شوند.
- اینترفیس `IPaymentCredentialProtector` وظیفه رمزنگاری با استاندارد Authenticated Encryption (AES-256-GCM همراه با Nonce 96-بیتی و Auth Tag 128-بیتی) را بر عهده دارد.
- هیچ متد API، لاگ سرور، لاگ خطا، یا خروجی DTO مجاز به بازگرداندن کلید خام نیست و تنها `CredentialHint` نمایش داده می‌شود.
- **فاز ۷ — مدیریت کلید اصلی:** کلید `PaymentGateway:EncryptionKey` (در compose: `PAYMENT_ENCRYPTION_KEY`) الزامی است و مقدار پیش‌فرض ندارد. تا پیش از فاز ۷، نبودِ کلید بی‌صدا به یک رشتهٔ ثابتِ commit‌شده در ریپو برمی‌گشت و docker-compose هم این کلید را تنظیم نمی‌کرد. بنابراین هر اعتبارنامه‌ای که در آن استقرارها ذخیره شده، عملاً با کلیدی عمومی رمز شده است. چرخش کلید: `PaymentGateway:PreviousEncryptionKey` فقط برای رمزگشایی پذیرفته می‌شود، هر ذخیرهٔ مجدد با کلید جدید رمز می‌شود (`docs/operations-runbook.md` §15).

---

## ۳. آداپتورهای درگاه (Gateway Adapters)

### ۳.۱ درگاه سیزپی (SizPay REST Integration)
پیاده‌سازی سیزپی منطبق با آخرین مستند فنی سیزپی (`sizPayDocsRest_030531.pdf`) انجام شده است:
- **درخواست توکن (`/api/Payment/GetToken`):**
  - شامل اطلاعات ترمینال، مرجع یکتا (`InvoiceNo`)، شناسه سفارش (`OrderId = attempt.Id`)، مبلغ ریالی (`Amount`) و آدرس بازگشت (`ReturnUrl`).
  - اطلاعات تکمیلی در ساختار `AppExtraInfo` شامل عنوان پرداخت (`PayTitle`) و کد ملی پرداخت‌کننده (`PayerNCode`) جهت انطباق با شاپرک ارسال می‌شود.
- **انتقال به درگاه شاپرک (`/Route/Payment`):**
  - در صورتی که آموزشگاه دارای `SignKey` اختصاصی باشد، امضای دیجیتال امن (`SignData`) با ترکیب الگوریتم‌های AES-256-CBC (با PKCS7 Padding) و هش HMAC-SHA256 تولید شده و فرم HTML به صورت اتوماتیک (`Auto-submit POST`) سابمیت می‌گردد.
- **تأییدیه نهایی سرور-به-سرور (`/api/Payment/Confirm`):**
  - پس از بازگشت کاربر، متد `Confirm` با شناسه سفارش و توکن معتبر از سرور به سرور سیزپی فراخوانی شده و انطباق وضعیت `ResCod == "0"` یا `"00"` اعتبارسنجی می‌شود.

### ۳.۲ درگاه پی‌پینگ (PayPing)
- ایجاد کد پرداخت از طریق API رسمی پی‌پینگ با تبدیل خودکار واحد پول (تبدیل ریال استاندارد سیستم به تومان پی‌پینگ و بالعکس).
- هدایت به صفحه درگاه با کد پرداخت و استعلام وضعیت با `refId` و اعتبارسنجی قطعی مبلغ پرداختی در متد `VerifyAsync`.

### ۳.۳ درگاه سندباکس (Sandbox Gateway)
- صرفاً برای محیط تست محلی و تست‌های یکپارچگی خودکار.
- کنترل خطای شبیه‌سازی‌شده از طریق کد اختصاصی `SANDBOX-DECLINED`.

---

## ۴. چرخه حیات پرداخت آنلاین (Payment Initiation & Settlement Pipeline)

### مرحله ۱: آغاز پرداخت (`InitiateAsync`)
1. دریافت فاکتور و اعتبارسنجی عدم تسویه، عدم لغو، و بررسی مانده بدهی (`AmountDue`).
2. بررسی و ممانعت از ایجاد تلاش‌های هم‌زمان (Concurrent Attempts) برای یک فاکتور در صورتی که تلاش قبلی منقضی نشده باشد.
3. واکشی پیکربندی اختصاصی درگاه برای همان Tenant (`TenantPaymentConfig`). در صورت عدم تنظیم درگاه، پرداخت آغاز نمی‌شود و خطای تجاری صریح بازمی‌گردد.
4. ایجاد رکورد `PaymentAttempt` در وضعیت `Initiated` در دیتابیس **پیش از هرگونه تماس با درگاه خارجی**.
5. دریافت توکن/کد هدایت از درگاه و ذخیره آن روی `PaymentAttempt`.

### مرحله ۲: بازگشت از درگاه و هندلینگ Callback
1. فراخوانی اندپوینت Callback توسط درگاه با متدهای POST یا GET.
2. اعتبارسنجی شناسه تلاش پرداخت (`attemptId`) و محافظت در برابر Callbackهای جعلی (Forged Callback): اگر `OrderId` بازگشتی از درگاه با شناسه Attempt مطابقت نداشته باشد، درخواست به عنوان نامعتبر رد می‌شود.
3. بازیابی امن Tenant و اعتبارنامه‌های رمزنگاری‌شده همان Tenant از دیتابیس بر مبنای `PaymentAttempt.TenantId`.

### مرحله ۳: اعتبارسنجی سرور-به-سرور و تسویه اتمیک (`VerifyPaymentAttemptAsync`)
1. فراخوانی متد `VerifyWithGatewayAsync` و بررسی صحت تراکنش با سرور درگاه.
2. **قفل ردیف فاکتور (Row Lock):** اعمال تراکنش ایزوله با قفل دیتابیس بر روی ردیف `invoice` جهت جلوگیری از Race Condition و پرداخت‌های مضاعف.
3. **بررسی عدم پرداخت مضاعف (Overpayment Protection):** اطمینان از اینکه مجموع پرداخت‌ها از مانده فاکتور فراتر نرود.
4. **ثبت غیرقابل تغییر در دفتر کل (Append-Only Ledger):** ایجاد رکورد تراکنش تسویه‌شده `PaymentTransaction` و افزودن سند حسابداری بستانکار به دفتر کل (`account_ledger`).
5. به‌روزرسانی مانده فاکتور (`PaidAmount`, `Status = Paid`).
6. در صورتی که فاکتور متصل به یک درخواست ثبت‌نام (`Registration`) باشد:
   - تغییر وضعیت ثبت‌نام به `Approved`.
   - ایجاد ثبت‌نام نهایی کلاسی (`Enrollment`) با متد دامنه `Enrollment.CreateFromApprovedRegistration`.

---

## ۵. استرداد وجه (Refund)
- استرداد صرفاً از طریق اندپوینت رسمی `/api/v1/finance/refunds` و با هدر `Idempotency-Key` و مجوز دسترسی `finance.refund` انجام می‌شود.
- بررسی دقیق سقف مبلغ استرداد در برابر خالص پرداختی (`PaidAmount - RefundedAmount`).
- ثبت سند معکوس در دفتر کل (`account_ledger`) بدون دستکاری یا حذف فیزیکی رکوردهای پرداخت قبلی (Append-only).

---

## ۶. جریان کلاینت B2C و همگام‌سازی اپلیکیشن (App Resume & Status Verification)
- کلاینت فلاتر از طریق اندپوینت معتبر سرور (`GET /api/v1/payments/status`) وضعیت قطعی تراکنش را استعلام می‌نماید.
- هیچ پارامتر بازگشتی در مرورگر یا URL بازگشتی به عنوان مدرک موفقیت پرداخت پذیرفته نمی‌شود.
- هنگام بازگشت کاربر از مرورگر به محیط اپلیکیشن (Foreground Resume)، برنامه به صورت خودکار وضعیت آخرین تلاش پرداخت را از سرور واکشی می‌کند.

## ۷. جداسازی محیط پرداخت (فاز ۷)

`Payments/PaymentEnvironmentPolicy.cs` هم هنگام ذخیرهٔ پیکربندی درگاه (`409`) و هم هنگام هر آغاز پرداخت (`503`) اعمال می‌شود:

| محیط | پیکربندی Sandbox مستأجر | پیکربندی واقعی (Live) |
|---|---|---|
| Development / Testing | مجاز | مجاز |
| Staging و هر محیط غیرمحلی غیر از Production | مجاز | ممنوع (`payment.live_config_outside_production`) مگر `PaymentGateway:AllowLiveTransactions=true` |
| Production | ممنوع (`payment.sandbox_config_in_production`) | مجاز |

- درگاه سندباکس محلی فقط در Development/Testing در دسترس است (بدون تغییر).
- **آزمون واقعی سیزپی: `BLOCKED — external terminal access required`.** تست‌های سرور جعلی به‌عنوان مدرک پذیرفته نمی‌شوند و تراکنش واقعی سیزپی تا گذراندن آزمون ترمینال واقعی محدود می‌ماند.
- رفتار هنگام قطعی درگاه (تست فاز ۷): اگر درگاه هنگام آغاز در دسترس نباشد، تسویه‌ای انجام نمی‌شود و تلاش بعدی ممکن است. اگر Confirm به timeout بخورد، تسویه‌ای انجام نمی‌شود و callbackهای تأخیری بعد از بازگشت درگاه **دقیقاً یک بار** تسویه می‌کنند.

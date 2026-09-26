# 14 — پرداخت: مدل BYOG با PayPing

**تصمیم قفل شد:** هر آموزشگاه درگاه خودش را دارد (Bring Your Own Gateway) و از طریق PayPing درگاه می‌گیرد.


> **Phase 4 & 5 (2026-09-26):** the online payment flow is shared by every gateway (`src/backend/Acadora.Api/Payments/OnlinePaymentService.cs`). **SizPay** was added next to PayPing, fully compliant with the latest REST specification (`sizPayDocsRest_030531.pdf`).
> - **Configuration & BYOG (Phase 5 Completed):** Tenant-specific gateway credentials via `tenant_payment_config` and `TenantPaymentConfig`. Credentials are encrypted with AES-256-GCM (`IPaymentCredentialProtector`) and safely masked (`CredentialHint`). Each tenant manages their own gateway.
> - **Trust model:** the result is always the server-to-server verification. Callback fields are never trusted.
> - **Architecture Reference:** See `docs/payment-gateway-architecture.md` for full end-to-end details.

---

## ۱. چرا این تصمیم درست است

```
پول:  والد ──► PayPing ──► حساب بانکی خودِ آموزشگاه
                              (هرگز از حساب شما عبور نمی‌کند)
```
- شما هرگز «واسط پرداخت» نمی‌شوید → نیازی به مجوز PSP، شرکت، یا نماد اعتماد برای تسویه ندارید
- ریسک حقوقی و مالیاتی وجوه دیگران روی شما نیست
- اختلاف مالی بین والد و آموزشگاه، مشکل شما نیست
- تسویه، کارمزد و مالیات مسئولیت خود آموزشگاه است

هزینه‌اش: Onboarding سخت‌تر می‌شود (هر آموزشگاه باید توکن خودش را بگیرد و وارد کند). این هزینه ارزشش را دارد.

---

## ۲. اثر معماری: اعتبارنامه به‌ازای Tenant

این مهم‌ترین نکته فنی این تصمیم است. توکن PayPing **متعلق به آموزشگاه است، نه شما.**

```sql
tenant_payment_config
  tenant_id, provider='PayPing',
  credential_encrypted bytea,       -- AES-GCM، کلید در KMS/فایل محافظت‌شده
  credential_hint text,             -- "••••3f9a" فقط برای نمایش
  merchant_display_name,
  is_active, is_sandbox,
  connected_at, last_verified_at, last_error
```

قواعد:
- توکن **هرگز** در Log، پاسخ API، Sentry، یا خروجی Export ظاهر نمی‌شود
- در UI فقط `credential_hint` دیده می‌شود؛ ویرایش = جایگزینی کامل، نه نمایش
- دکمه «تست اتصال» → یک تراکنش صوری کوچک یا فراخوانی سبک، ثبت در `last_verified_at`
- چرخش توکن باید بدون Downtime کار کند (توکن جدید ذخیره، تست، سپس فعال)
- اگر `is_active = false` یا توکن نامعتبر شد → درگاه در UI منشی غیرفعال شود با پیام روشن، نه خطای ۵۰۰

---

## ۳. مسیریابی Callback (جایی که پیاده‌سازی‌ها معمولاً می‌شکنند)

چون چند Tenant داریم، آدرس بازگشت باید Tenant را مشخص کند و **نباید** به داده Callback اعتماد شود.

```
returnUrl = https://api.<domain>/v1/payments/callback/{paymentId}
```
- `paymentId` یک UUID تصادفی است که خودمان قبل از شروع تراکنش ساخته‌ایم
- از روی `paymentId` هم Tenant و هم مبلغ و هم فاکتور را از دیتابیس درمی‌آوریم
- **مبلغ تأیید همیشه از دیتابیس خوانده می‌شود، هرگز از پارامتر بازگشتی**
- هیچ‌وقت `tenant_id` را در URL یا Query نگذار

## ۴. جریان پرداخت (Idempotent)

```
1. منشی/والد → POST /v1/invoices/{id}/pay      (Idempotency-Key اجباری)
2. سرور: Payment(status=Pending, id=paymentId) ساخته می‌شود  ← قبل از تماس با PayPing
3. سرور → PayPing: create payment، returnUrl شامل paymentId
4. ذخیره کد/مرجع بازگشتی روی Payment
5. کاربر → صفحه درگاه → بازگشت به callback
6. سرور → PayPing: verify (مبلغ از DB)
7. موفق → Payment=Succeeded + AccountLedger + رویداد finance.payment.succeeded
   (کل مرحله ۷ در یک تراکنش با Outbox)
8. تکرار Callback → همان نتیجه، بدون ثبت دوباره  ← تست اجباری
```

قواعد سخت:
- Verify **همیشه سمت سرور**؛ صرفِ بازگشت کاربر به صفحه موفقیت هیچ اثبات نیست
- اگر Verify شکست خورد اما پول کسر شده بود → `Payment=Pending` بماند و وارد صف تطبیق شود، **نه Failed**
- `clientRefId` = `paymentId` تا خود PayPing هم دوبار‌ثبت را رد کند

## ۵. صف تطبیق (Reconciliation) — از روز اول

```
Job روزانه: هر Payment با status=Pending و سن > 30 دقیقه
    → استعلام وضعیت از PayPing
    → Succeeded / Failed / Unknown(به منشی نشان بده)
```
بدون این، هر قطعی شبکه یک والد عصبانی و یک تماس تلفنی می‌سازد. صفحه «پرداخت‌های نامشخص» در کنسول منشی لازم است.

## ۶. نکات فنی PayPing که باید **قبل از کدنویسی** تأیید کنی

⚠️ اطلاعات من از API این سرویس ممکن است قدیمی یا نادقیق باشد و دسترسی به مستندات ندارم. قبل از پیاده‌سازی، این موارد را از `docs.payping.io` بررسی کن و همین‌جا ثبت کن:

- [ ] **واحد مبلغ: تومان است یا ریال؟** ← بحرانی‌ترین مورد. ما داخلی ریال ذخیره می‌کنیم؛ اگر PayPing تومان بگیرد، تبدیل باید در **یک نقطه‌ی واحد** داخل Adapter انجام شود و تست داشته باشد. یک اشتباه اینجا یعنی ۱۰ برابر یا یک‌دهم مبلغ.
- [ ] نسخه فعلی API و آدرس پایه
- [ ] نحوه احراز هویت (Bearer Token؟) و طول عمر توکن
- [ ] فیلد شناسه یکتای سمت مشتری برای Idempotency (`clientRefId` یا معادلش)
- [ ] فرمت دقیق Verify و اینکه ناسازگاری مبلغ چه خطایی برمی‌گرداند
- [ ] آیا Webhook دارد یا فقط Return URL؟ (Webhook بسیار بهتر است)
- [ ] استرداد (Refund) از طریق API ممکن است یا فقط دستی؟
- [ ] سقف مبلغ هر تراکنش و محدودیت حساب حقیقی در برابر حقوقی
- [ ] کارمزد و مدل تسویه (اثر روی گزارش درآمد آموزشگاه)
- [ ] محیط تست/Sandbox دارد؟

## ۷. Adapter

```csharp
public sealed class PayPingGateway : IPaymentGateway
{
    public string Name => "PayPing";
    // Token از tenant_payment_config خوانده و رمزگشایی می‌شود — هرگز از appsettings
    public Task<PaymentIntent> CreateAsync(Money amount, string callbackUrl, PaymentMeta meta, CancellationToken ct);
    public Task<PaymentVerification> VerifyAsync(string reference, Money amount, CancellationToken ct);
    public Task<RefundResult> RefundAsync(string transactionId, Money amount, CancellationToken ct);
    public Task<GatewayHealth> TestConnectionAsync(CancellationToken ct);
}
```
- `Money` همیشه ریال است. تبدیل به واحد PayPing فقط داخل این کلاس، در یک متد خصوصی، با تست واحد.
- Timeout کوتاه + Retry فقط روی خطای شبکه، **هرگز روی Create** (ریسک تراکنش دوقلو)
- `PayPingSandboxGateway` برای تست و Demo Tenant

## ۸. روش‌های پرداخت دیگر که همچنان لازم‌اند

درگاه تنها راه نیست. برای این ICP این‌ها را دست‌کم نگیر:

| روش | چرا |
|---|---|
| `Cash` | والد موقع تحویل کودک، نقدی می‌دهد |
| `CardToCard` | آپلود رسید + تأیید منشی + شماره پیگیری |
| `Wallet` | شارژ خانواده، مصرف تدریجی |

در گزارش درآمد، تفکیک این‌ها لازم است چون فقط درگاه، تسویه بانکی دارد.

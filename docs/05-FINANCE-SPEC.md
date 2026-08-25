# 05 — Finance Spec

## قواعد بنیادی

1. واحد ذخیره: **ریال**، نوع `numeric(18,0)`. نمایش: تومان. هرگز float.
2. حساب زبان‌آموز = **Ledger فقط-افزودنی**. Balance هرگز مستقیم Update نمی‌شود؛ محاسبه یا Materialize می‌شود.
3. هر عملیات مالی `idempotency_key` دارد.
4. حذف تراکنش ممنوع → فقط `ReversalEntry`.

## مدل‌های شهریه (PricePlan — الگوی Strategy)

| مدل | توضیح |
|---|---|
| `FixedTerm` | شهریه ثابت یک ترم |
| `Monthly` | ماهانه |
| `PerSession` | به‌ازای هر جلسه حاضر |
| `SessionPackage` | بسته N جلسه‌ای با انقضا |
| `Hourly` | ساعتی (کلاس خصوصی) |

## Session Credit Ledger (پیشنهاد بهبود مهم)

به‌جای `remaining_sessions--` که در اختلافات غیرقابل دفاع است:

```
session_credit_ledger
  enrollment_id, delta(+/-), reason, session_id?, balance_after, created_at, created_by
```
مثال:
```
+10  PackagePurchased      → 10
 -1  SessionFinalized #412 →  9
 +1  SessionCancelledByAcademy #415 → 10
 -1  MakeupConsumed #430   →  9
```
هر عدد روی صفحه‌ی والد قابل ردیابی است. این تفاوت بین «نرم‌افزار» و «اسباب‌بازی» است.

## Invoice / Installment

```
Invoice(status: Draft|Issued|PartiallyPaid|Paid|Overdue|Cancelled|Refunded)
  └── InvoiceItem(description, qty, unitPrice, discount, tax?)
  └── InstallmentPlan → Installment(dueDate, amount, status)
```
- تخفیف‌ها: درصدی/مبلغی، خواهر-برادر، پیش‌پرداخت، کد تخفیف، کارمند سازمان
- بدهی معوق → رویداد `finance.invoice.overdue` → Automation → پیامک با لینک پرداخت

## درگاه پرداخت — Abstraction

```csharp
public interface IPaymentGateway {
    Task<PaymentIntent> CreateAsync(Money amount, string callbackUrl, PaymentMeta meta, CancellationToken ct);
    Task<PaymentVerification> VerifyAsync(string authority, Money amount, CancellationToken ct);
    Task<RefundResult> RefundAsync(string transactionId, Money amount, CancellationToken ct);
    string Name { get; }
}
```
Adapterها: `ZarinPalGateway`, `IdPayGateway`, `NextPayGateway`, `SamanGateway`, `ManualCashGateway`, `CardToCardGateway` (با تأیید دستی منشی + شماره پیگیری).

⚠️ **Card-to-Card و نقدی را جدی بگیر.** بخش بزرگی از پرداخت‌ها در آموزشگاه‌های ایران این‌طور است. یک جریان «ثبت پرداخت دستی + آپلود رسید + تأیید منشی» بساز.

## چک و سفته (P2)

```
Cheque { number, bankName, dueDate, amount, holder, status: InHand|Deposited|Cleared|Bounced|Returned }
```
چک برگشتی → تعلیق Enrollment طبق Policy + اعلان.

## تسویه مدرس / Payroll (⭐ در سند اولیه غایب بود)

مدل‌های پرداخت مدرس:
```
PerSession | PerHour | PerStudentPerSession | PercentageOfRevenue | FixedMonthly
```
```
TeacherPayoutPeriod (ماهانه)
  └── PayoutLine(sessionId, minutes, rate, amount, status)
  └── Adjustment(bonus, deduction, tax, insurance)
```
ورودی محاسبه = جلسات `AttendanceFinalized`. یعنی حضور و غیاب هم درآمد و هم هزینه را می‌سازد → دلیل دیگری که چرا Attendance هسته است.

**این ماژول دلیل امضای قرارداد است.** مدیر آموزشگاه هر ماه ۲ روز صرف محاسبه حقوق مدرسان می‌کند.

⚠️ **گیت تأیید مربی:** محاسبه فقط روی جلساتی انجام می‌شود که `TeacherSessionConfirmation` دارند (`04-ATTENDANCE-SPEC.md`). جلسه‌ی بدون تأیید در `PayoutCalculator` نادیده گرفته می‌شود و در گزارش «جلسات معلق حقوق» ظاهر می‌شود — نه این‌که به‌اشتباه پرداخت شود.

مدل `PercentageOfRevenue` با دقت بیشتر:
```
payout = revenue_share_pct × Σ(tuition_per_session for finalized+confirmed sessions in period)
```
`tuition_per_session` از تقسیم قیمت پکیج بر تعداد جلسات به‌دست می‌آید، نه از قیمت کل دوره — وگرنه لغو/جبرانی محاسبه را خراب می‌کند.

## مدیریت هزینه‌های آموزشگاه (Expense) — P2

نه حسابداری کامل؛ فقط ثبت ساده برای محاسبه‌ی سود عملیاتی.

```
Expense { category: Fixed|Variable, subCategory: Rent|Salary|Internet|Insurance|Utility|
                                                   Material|Equipment|Repair|Other,
          amount, date, branch_id?, receipt_file_id?, note, created_by }
```
دسته‌بندی باید از قبل تعریف‌شده و قابل‌تنظیم باشد (نه متن آزاد) تا گزارش سود معنا داشته باشد.

## داشبورد سود به تفکیک رشته/دوره — P2 ⭐

```
سود(رشته) = درآمد(رشته) − هزینه‌ی نسبت‌داده‌شده به رشته
```
- درآمد رشته: مجموع `invoice_item` هایی که به `enrollment` های آن `course` وصل‌اند
- هزینه‌ی نسبت‌داده‌شده: هزینه‌های مستقیم (مثلاً مواد مصرفی کلاس نقاشی) + سهمی از هزینه‌های مشترک (اجاره/حقوق منشی) به نسبت تعداد کلاس یا ساعت استفاده از اتاق — این تسهیم باید در تنظیمات آموزشگاه قابل تعریف باشد، نه هاردکد
- خروجی: جدول «رشته / درآمد / هزینه / سود» + نرخ استفاده از ظرفیت هر اتاق (Utilization) از همان داده Session

این گزارش برای مدیر آموزشگاه چندرشته‌ای (نقاشی/کامپیوتر/انیمیشن) از هر گزارش حسابداری کامل مفیدتر است.

## گزارش‌های مالی MVP

درآمد روزانه/ماهانه · مطالبات معوق (سن‌بندی: ۰-۳۰، ۳۱-۶۰، ۶۰+) · پیش‌دریافت (بسته‌های مصرف‌نشده = بدهی واقعی شما) · درآمد به تفکیک شعبه/دوره/مدرس · تسویه مدرسان · سود عملیاتی به تفکیک رشته (P2) · جلسات معلق حقوق (بدون تأیید مربی).

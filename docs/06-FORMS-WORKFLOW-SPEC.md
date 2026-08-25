# 06 — Forms & Workflow Engine (Phase 2)

## چرا Form + Workflow و نه فقط Form

فرم بدون گردش کار = PDF گران‌قیمت. ارزش در «درخواست انصراف → بررسی منشی → محاسبه مالی → تأیید مدیر → استرداد» است.

## FormTemplate (JSONB در Postgres)

```json
{
  "key": "withdrawal_request",
  "version": 3,
  "title": {"fa": "درخواست انصراف", "en": "Withdrawal Request"},
  "fields": [
    {"key":"reason","type":"select","required":true,
     "options":[{"value":"moving","label":{"fa":"نقل مکان"}}]},
    {"key":"details","type":"textarea","showIf":"reason == 'other'"},
    {"key":"id_card","type":"file","accept":["image/*","application/pdf"],"maxMb":5},
    {"key":"signature","type":"signature","required":true}
  ],
  "workflow": "withdrawal_v1"
}
```
انواع فیلد: `text, textarea, number, date(jalali), select, multiselect, checkbox, radio, file, signature, phone, nationalId, iban, section, computed`

**Versioning اجباری:** یک Submission همیشه به `template_version` اشاره می‌کند. اگر فرم تغییر کرد، فرم‌های قدیمی نباید بشکنند.

## WorkflowDefinition

```json
{
  "key": "withdrawal_v1",
  "steps": [
    {"key":"reception","assignee":{"role":"Reception"},"actions":["approve","reject","request_info"],"slaHours":24},
    {"key":"finance","assignee":{"role":"Finance"},"actions":["calculate","approve"],"onEnter":"finance.calculate_refund"},
    {"key":"manager","assignee":{"role":"Manager"},"actions":["approve","reject"],"condition":"refundAmount > 5000000"},
    {"key":"execute","type":"system","action":"finance.issue_refund"}
  ],
  "onComplete":["notify.student","enrollment.withdraw"]
}
```
- Escalation: اگر SLA گذشت → اعلان به سرپرست
- هر گذار در `workflow_history` ثبت می‌شود (چه کسی، کی، چه دلیلی)

## Templateهای آماده (باید در محصول باشند، نه اینکه مشتری بسازد)

ثبت‌نام · رضایت والد · اطلاعات پزشکی · مجوز تحویل کودک · درخواست غیبت · درخواست جبرانی · انصراف و استرداد · تغییر کلاس · درخواست گواهی · شکایت · نظرسنجی پایان ترم · استخدام مدرس · درخواست مرخصی کارکنان.

## امضای دیجیتال (MVP-realistic)

MVP = امضای تصویری روی صفحه + `signed_at` + `signer_user_id` + `ip` + `device` + `document_hash (SHA-256)` + ثبت در Audit، سپس رندر PDF نهایی و ذخیره‌ی immutable.

⚠️ این **امضای الکترونیکی رسمی (PKI/گواهی مرکز میان‌اسناد)** نیست. در UI ادعای «قانونی» نکن؛ بنویس «تأیید و امضای الکترونیکی». اتصال به زیرساخت رسمی → Phase 3.

## Document Center

```
Document { ownerPersonId, type, fileKey, version, issuedAt, expiresAt, status, verifiedBy }
```
- Job روزانه: مدارک منقضی‌شونده تا ۳۰ روز → اعلان + ایجاد Task
- انواع: کارت ملی، شناسنامه، عکس، قرارداد، رضایت‌نامه، مدرک پزشکی، گواهی دوره، رسید

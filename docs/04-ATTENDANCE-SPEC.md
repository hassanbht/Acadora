# 04 — Attendance Spec ⭐ (قلب محصول)

## اصل حاکم

> سیستم **پیشنهاد** می‌دهد، انسان **نهایی** می‌کند، و نهایی‌سازی **رویداد مالی** تولید می‌کند.

هیچ‌وقت QR یا NFC مستقیماً وضعیت نهایی حضور را ننویسد. همیشه یک وضعیت پیشنهادی می‌سازد که مدرس (یا Policy پس از X دقیقه) آن را Finalize می‌کند. دلیل: اختلاف مالی. اگر جلسه‌ای اشتباه کسر شود، اعتماد مشتری از بین می‌رود.

## وضعیت‌ها

```
Pending | Present | Late | Absent | Excused | LeftEarly | Cancelled
```

## سه منبع سیگنال

| منبع | تولید می‌کند | اعتماد |
|---|---|---|
| مدرس در اپ | وضعیت نهایی | ✅ قطعی |
| Access (QR کیوسک / NFC / دستگاه) | `AccessEvent` → پیشنهاد | متوسط |
| QR پویا در کلاس (اپ زبان‌آموز) | پیشنهاد + Device binding | متوسط |

## جریان اصلی (مدرس)

```
باز کردن اپ → لیست کلاس‌های امروز → کلاس ۱۸:۰۰
    ↓
همه پیش‌فرض Present (قابل تنظیم در Policy)
    ↓
مدرس فقط استثناها را می‌زند
    ↓
[ثبت نهایی]  ← یک دکمه، حتی آفلاین
```

هدف UX: **کلاس ۲۰ نفره زیر ۲۰ ثانیه.** اگر بیشتر شد، طراحی غلط است.

## QR پویا — ضدتقلب

```
token = HMAC(sessionSecret, floor(unixTime / 15))   # TTL = 15s، rotate هر 15 ثانیه
```
اعتبارسنجی سرور:
1. توکن معتبر و در پنجره زمانی (±۱ Rotation)
2. زبان‌آموز در این Session ثبت‌نام دارد
3. `deviceId` با Device ثبت‌شده زبان‌آموز یکی است (اولین بار Bind می‌شود)
4. حداکثر یک اسکن موفق در هر Session
5. اختیاری: Geofence با شعاع ۲۰۰ متر (قابل خاموش کردن — GPS داخل ساختمان بد است)

⚠️ Geofence را پیش‌فرض **خاموش** بگذار. باعث تیکت پشتیبانی می‌شود.

## Policy (per Tenant / Course / ClassGroup)

```yaml
default_status: Present
late_threshold_minutes: 15
absent_threshold_minutes: 30        # بعد از این، Late به Absent تبدیل می‌شود
auto_finalize_after_minutes: 120    # اگر مدرس ثبت نکرد
allow_teacher_edit_hours: 48
consume_credit_on:  [Present, Late]
excused_consumes_credit: false
excuse_deadline_hours: 24           # اطلاع قبلی برای موجه شدن
max_makeups_per_package: 2
absence_alert_to_guardian: true
consecutive_absence_alert: 3
```

## Building Check-in ≠ Class Attendance

```
AccessEvent { personId, branchId, direction: In|Out, method, deviceId, at }
```
کاربردها:
- اعلان والد: «آریا ساعت ۱۷:۰۴ وارد آموزشگاه شد.»
- پیشنهاد وضعیت کلاس
- گزارش حضور کارکنان/مدرسان (ساعت کاری → Payroll)
- Child Pickup: هنگام خروج کودک، شخص تحویل‌گیرنده ثبت و تأیید شود

## Makeup (جبرانی)

```
درخواست غیبت زبان‌آموز → بررسی Policy (مهلت؟ سهمیه؟)
    → MakeupCredit(status=Available, expiresAt=+60d)
    → نمایش جلسات جبرانی واجد شرایط (کلاس هم‌سطح، ظرفیت آزاد)
    → رزرو → حضور در جلسه مهمان → مصرف Credit
```
`MakeupCredit` باید انقضا داشته باشد وگرنه بدهی بی‌پایان می‌شود.

## اصلاح پس از Finalize

هرگز رکورد را Update نکن. `AttendanceCorrection` بساز:
```
{ recordId, oldStatus, newStatus, reason, correctedBy, correctedAt }
```
و رویداد مالی معکوس تولید کن (`finance.credit.reverted`).

## تفکیک حضور مربی از حضور هنرجو ⭐ (اضافه‌شده، در Wedge)

دو مفهوم مجزا که نباید با هم قاطی شوند:

```
Student Attendance   → هر هنرجو Present/Late/Absent/Excused است
Teacher Session Confirmation → آیا خودِ جلسه اصلاً برگزار شده؟
```

بلافاصله بعد از این‌که مربی حضور و غیاب هنرجویان را Finalize کرد، از او یک تأیید کوچک اضافه گرفته می‌شود:

```
جلسه برگزار شد؟          [بله]
تعداد هنرجوی حاضر:        14   (خودکار پر می‌شود، قابل اصلاح)
توضیح کوتاه (اختیاری):    ...
```

```
TeacherSessionConfirmation
  session_id, teacher_person_id, confirmed(bool),
  student_count, note, confirmed_at
```

### قانون سخت — دروازه‌ی حقوق ⭐

> **`PayoutCalculator` هرگز برای جلسه‌ای که `TeacherSessionConfirmation` ندارد، مبلغ کامل محاسبه نمی‌کند.**

اگر جلسه Finalize شد ولی مربی تأیید نکرد (مثلاً یادش رفت):
- جلسه در وضعیت `PendingTeacherConfirmation` برای Payroll می‌ماند
- منشی/مدیر می‌تواند دستی تأیید کند (با یادداشت دلیل) — اما این یک عملِ Audit-شده است، نه پیش‌فرض خاموش
- بدون تأیید (خودکار یا دستی)، آن جلسه در `teacher_payout_line` ظاهر نمی‌شود و در گزارش «جلسات معلق حقوق» دیده می‌شود

این یک لایه‌ی کنترل مالی است: مربی نمی‌تواند جلسه‌ای که برگزار نشده را طلبکار شود، و مدیر نمی‌تواند بدون رد پا رد کند.

## گزارش‌های الزامی

- لیست حضور و غیاب ماهانه قابل چاپ (فرمت رسمی، جای مهر و امضا) ← الزام بازرسی آموزشگاه‌ها
- درصد حضور هر زبان‌آموز در ترم (ورودی کارنامه و شرط صدور گواهی)
- No-show rate هر کلاس / هر مدرس
- جلسات بدون ثبت حضور (لیست کار منشی)

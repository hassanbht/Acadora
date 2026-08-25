# 02 — Domain Model & ERD (نسخه قفل‌شده برای ICP کودک/هنری)

> این سند منبع حقیقت مدل دامنه است. `db/schema.sql` باید همیشه بازتاب همین باشد.
> تفاوت‌های ناشی از ICP در `docs/13-ICP-KIDS-CREATIVE.md` توضیح داده شده.

---

## ۱. Bounded Contexts

```
Platform    → Tenant, Branch, AppUser, Role, AuditLog, StoredFile, Outbox, Holiday
People   ⭐ → Family, Person, Student, Guardian, Teacher, Staff,
              UserPersonLink, PickupAuthorization, MedicalInfo, MediaConsent
Academic    → Course, CourseLevel, Term, ClassGroup, Session, Enrollment
Facility    → Room, Workstation, SeatAssignment
Attendance⭐ → AttendanceRecord, AttendanceCorrection, AccessEvent, MakeupCredit, SafetyAlert
Portfolio ⭐ → StudentWork, WorkFile, SessionJournal
Finance  ⭐ → BillingAccount, AccountLedger, SessionCreditLedger, Invoice, InvoiceItem,
              Payment, Installment, Discount, Product, TeacherPayout
DigitalOps  → FormTemplate, FormSubmission, Workflow, Signature, Document   (فاز ۲)
Comms       → NotificationTemplate, Message, AutomationRule
CRM         → Lead, Activity                                              (فاز ۳)
```

قانون: ارتباط بین Contextها فقط با **Domain Event از طریق Outbox** یا Interface عمومی. هیچ JOIN مستقیمی بین جداول دو Context در کد Application.

---

## ۲. ERD هسته (Wedge)

```mermaid
erDiagram
    TENANT ||--o{ BRANCH : has
    TENANT ||--o{ FAMILY : has
    FAMILY ||--o{ PERSON : members
    FAMILY ||--|| BILLING_ACCOUNT : "pays through"

    PERSON ||--o| STUDENT : "is a"
    PERSON ||--o| TEACHER : "is a"
    PERSON ||--o| STAFF : "is a"
    PERSON ||--o{ USER_PERSON_LINK : "acted on by"
    APP_USER ||--o{ USER_PERSON_LINK : "acts for"
    STUDENT ||--o| MEDICAL_INFO : has
    STUDENT ||--o{ PICKUP_AUTHORIZATION : "may be collected by"
    PERSON ||--o{ PICKUP_AUTHORIZATION : "authorized as"

    COURSE ||--o{ COURSE_LEVEL : contains
    COURSE_LEVEL ||--o{ CLASS_GROUP : "instantiated as"
    TERM ||--o{ CLASS_GROUP : groups
    BRANCH ||--o{ ROOM : has
    ROOM ||--o{ WORKSTATION : has
    ROOM ||--o{ CLASS_GROUP : hosts
    TEACHER ||--o{ CLASS_GROUP : teaches

    CLASS_GROUP ||--o{ SESSION : generates
    CLASS_GROUP ||--o{ ENROLLMENT : "enrolls"
    STUDENT ||--o{ ENROLLMENT : has
    ENROLLMENT ||--o{ SESSION_CREDIT_LEDGER : "credits tracked in"
    ENROLLMENT ||--o{ MAKEUP_CREDIT : earns
    ENROLLMENT ||--o| SEAT_ASSIGNMENT : "seated at"
    WORKSTATION ||--o{ SEAT_ASSIGNMENT : "assigned in"

    SESSION ||--o{ ATTENDANCE_RECORD : contains
    SESSION ||--o| SESSION_JOURNAL : "documented by"
    SESSION ||--o{ STUDENT_WORK : produces
    ATTENDANCE_RECORD ||--o{ ATTENDANCE_CORRECTION : "corrected by"
    STUDENT ||--o{ ATTENDANCE_RECORD : "marked in"
    STUDENT ||--o{ STUDENT_WORK : creates
    STUDENT_WORK ||--o{ WORK_FILE : has

    PERSON ||--o{ ACCESS_EVENT : "checks in"
    ACCESS_EVENT }o--o| PERSON : "collected by"
    ACCESS_EVENT ||--o{ SAFETY_ALERT : "may raise"
    ATTENDANCE_RECORD ||--o{ SAFETY_ALERT : "may raise"

    BILLING_ACCOUNT ||--o{ ACCOUNT_LEDGER : records
    BILLING_ACCOUNT ||--o{ INVOICE : receives
    INVOICE ||--o{ INVOICE_ITEM : contains
    INVOICE ||--o{ INSTALLMENT : "split into"
    INVOICE ||--o{ PAYMENT : "settled by"
    PRODUCT ||--o{ INVOICE_ITEM : "sold as"
    ENROLLMENT ||--o{ INVOICE_ITEM : "billed as"
    TEACHER ||--o{ TEACHER_PAYOUT_LINE : earns
    SESSION ||--o| TEACHER_PAYOUT_LINE : "generates"
```

---

## ۳. Aggregate Rootها و مرزها

| Aggregate | شامل | Invariantهای اجباری |
|---|---|---|
| `Family` | Person[]، BillingAccount | حداقل یک والد با `is_primary_contact = true` |
| `Person` | MedicalInfo, MediaConsent, PickupAuthorization[] | حذف فیزیکی ممنوع |
| `ClassGroup` | Session[]، SeatAssignment[] | `active_enrollments ≤ min(capacity, usable_workstations)` |
| `Session` | AttendanceRecord[]، SessionJournal، StudentWork[] | پس از `Finalized` فقط `AttendanceCorrection` |
| `Enrollment` | SessionCreditLedger[]، MakeupCredit[] | یک Enrollment فعال به ازای (student, class_group) |
| `BillingAccount` | AccountLedger[]، Invoice[] | `balance == آخرین balance_after` همیشه |
| `StudentWork` | WorkFile[] | انتشار فقط اگر `media_consent_scope` اجازه دهد |

### چرا `BillingAccount` و نه `StudentAccount`

```
BillingAccount { owner_type: Family | Student | Organization, owner_id }
```
- کودک و نوجوان → مالک `Family` (یک فاکتور برای دو خواهر و برادر، یک کیف پول، یک تخفیف)
- هنرجوی بزرگسال → مالک `Student`
- شرکت طرف قرارداد (فاز ۳) → مالک `Organization` — بدون تغییر مدل

این یک تصمیم یک‌طرفه است؛ بعداً تغییرش گران است. الان درست انجامش بده.

---

## ۴. State Machineها

### 4.1 Session

```
Scheduled ──► Started ──► AttendanceOpen ──► AttendanceFinalized ──► Closed
    │                                              │
    ├─► CancelledByTeacher   (Policy: اعتبار برگردد؟)
    ├─► CancelledByAcademy   (اعتبار همیشه برمی‌گردد + MakeupCredit)
    └─► Rescheduled ──► (Session جدید)
                                                   └─► Corrected (فقط Audit؛ status ثابت می‌ماند)
```
- فقط گذار به `AttendanceFinalized` رویداد مالی می‌سازد.
- هر گذار خارج از این نمودار → `Error.Conflict("session.invalid_transition")`، نه Exception.

### 4.2 Enrollment (با Trial، مخصوص این ICP)

```
Lead ─► TrialRequested ─► TrialScheduled ─► TrialAttended ─┬─► Confirmed ─► Active ─┬─► Completed ─► Renewed
                                                            │                        ├─► Suspended (بدهی)
                                            └─► TrialDeclined                        └─► Withdrawn
                             Waitlisted ─────────────────────┘
```
متریک کلیدی این ICP: **نرخ تبدیل `TrialAttended → Confirmed`**. باید روی داشبورد باشد.

### 4.3 AttendanceRecord

```
Pending ─┬─► Present ─┬─► LeftEarly
         ├─► Late ────┘
         ├─► Absent  (بدون اطلاع → SafetyAlert)
         ├─► Excused (با اطلاع قبل از مهلت → MakeupCredit)
         └─► Cancelled (جلسه لغو شد)
```

### 4.4 StudentWork

```
Draft ─► ReadyForReview ─► Approved ─┬─► SharedWithGuardian
                                     └─► PublishedToChannels  (فقط اگر MediaConsent اجازه دهد)
```

---

## ۵. Invariantهای شکست‌ناپذیر (هر کدام باید تست داشته باشد)

| # | Invariant | محل اجرا |
|---|---|---|
| I-1 | هر رکورد Tenant-scoped `tenant_id` دارد و RLS آن را اجبار می‌کند | DB + Interceptor |
| I-2 | `Person ≠ User`؛ کودک می‌تواند هیچ User نداشته باشد | Domain |
| I-3 | یک `AppUser` می‌تواند به چند `Person` وصل باشد با Capability مجزا | Domain |
| I-4 | `AccessEvent` هرگز مستقیماً `AttendanceRecord` نمی‌سازد؛ فقط پیشنهاد | Application |
| I-5 | مصرف اعتبار جلسه فقط از `attendance.session.finalized` | Application |
| I-6 | `session_credit_ledger` و `account_ledger` فقط-افزودنی؛ معکوس با ردیف جبرانی | DB grants + Review |
| I-7 | رکورد Finalized شده هرگز Update نمی‌شود؛ `attendance_correction` + رویداد معکوس | Domain |
| I-8 | `MakeupCredit` همیشه `expires_at` دارد | DB NOT NULL |
| I-9 | انتشار `StudentWork` بدون `media_consent_scope` مجاز، ممنوع | Domain + تست |
| I-10 | `active_enrollments ≤ min(capacity, usable_workstations)` | Domain + تست |
| I-11 | تداخل اتاق/مربی با `EXCLUDE USING gist` در DB جلوگیری می‌شود | DB |
| I-12 | پول = `numeric(18,0)` ریال؛ float ممنوع | DB + Money VO |
| I-13 | `billing_account.balance` همیشه = آخرین `balance_after` | Job تطبیق + تست |
| I-14 | حذف فیزیکی ممنوع؛ فقط `deleted_at` | Review |
| I-15 | هر POST مالی و Sync نیازمند `Idempotency-Key` | Middleware |
| I-16 | `PayoutCalculator` جلسه‌ی بدون `TeacherSessionConfirmation` را نادیده می‌گیرد؛ محاسبه نمی‌کند | Application + تست |
| I-17 | گالری/رشد قابلیت‌های خاص‌رشته (Gallery، Pickup، Certificate، Workstation) پشت `tenant.feature_flags` هستند، نه فرض هاردکد در UI | Application + Review |

---

## ۶. Domain Events (قرارداد دقیق)

نام‌گذاری: `context.entity.past_tense_verb`. Payload فقط **افزایشی** تغییر می‌کند؛ حذف فیلد = Breaking.

```
# Attendance
attendance.session.finalized        { sessionId, classGroupId, records[], finalizedBy, at }
attendance.student.marked_absent    { studentId, sessionId, isExcused, hadPriorNotice }
attendance.student.marked_late      { studentId, sessionId, minutesLate }
attendance.correction.applied       { recordId, oldStatus, newStatus, reason, by }

# Safety ⭐ (مخصوص این ICP)
safety.child.absent_without_notice  { studentId, sessionId, guardianUserIds[] }
safety.child.in_building_not_in_class { studentId, branchId, checkedInAt }
access.person.checked_in            { personId, branchId, method, at }
access.child.picked_up              { studentId, pickedUpByPersonId, at, verifiedBy }

# Portfolio ⭐
portfolio.work.created              { workId, studentId, sessionId, type }
portfolio.work.shared_with_guardian { workId, studentId, guardianUserIds[] }

# Finance
finance.credit.consumed             { enrollmentId, sessionId, delta, balanceAfter }
finance.credit.reverted             { enrollmentId, sessionId, delta, reason }
finance.invoice.issued              { invoiceId, billingAccountId, total }
finance.invoice.overdue             { invoiceId, daysOverdue, amount }
finance.payment.succeeded           { paymentId, invoiceId, amount, method }

# Academic
academic.trial.attended             { studentId, sessionId }
academic.enrollment.confirmed       { studentId, classGroupId, enrollmentId }
academic.package.nearly_exhausted   { enrollmentId, remaining }
academic.enrollment.completed       { enrollmentId, attendanceRate }
```

مصرف‌کننده‌ها: Notification Engine، Automation Engine، Analytics، Payroll.
حمل‌کننده: جدول `outbox_message` + `BackgroundService`. بدون RabbitMQ در MVP.

---

## ۷. سه ادغام اشتباهی که باید از آن‌ها پرهیز کرد

```
1)  AccessEvent (ورود ساختمان)   ≠   AttendanceRecord (حضور در کلاس)
2)  Person (موجودیت انسانی)      ≠   AppUser (هویت ورود)
3)  BillingAccount (کیست پرداخت‌کننده) ≠ Student (کیست دریافت‌کننده خدمت)
```
هر سه در سیستم‌های موجود ایرانی ادغام شده‌اند و دقیقاً همان‌جا شکست می‌خورند.

---

## ۸. Value Objectها (SharedKernel)

```csharp
Money(long Rials)              // + - * ، هرگز تقسیم بدون rounding policy صریح
PhoneNumber(string E164)       // پارس 0912… / +98912… / 98912…
PersonName(First, Last)        // + Normalized برای جستجو
JalaliDate                     // تبدیل، فرمت، محاسبه سن
AgeRange(Min, Max)             // برای CourseLevel و تطبیق سنی
TimeRange(Start, End)          // تشخیص تداخل
CapabilitySet(string[])        // مجوزها
```

## ۹. سرویس‌های دامنه (نه در Aggregate)

| سرویس | مسئولیت |
|---|---|
| `SessionGenerator` | تولید جلسات از `recurrence` با حذف تعطیلات و نوروز |
| `ConflictDetector` | تداخل مربی/اتاق/سیستم/هنرجو/ظرفیت |
| `AttendancePolicyEngine` | اعمال آستانه تأخیر، پیش‌فرض، auto-finalize |
| `CreditCalculator` | تصمیم مصرف/برگشت اعتبار طبق Policy |
| `SafetyMonitor` ⭐ | تولید هشدارهای ایمنی کودک (بخش ۳ سند ۱۳) |
| `InvoiceBuilder` | ساخت فاکتور خانواده از چند Enrollment + Product |
| `PayoutCalculator` | محاسبه دستمزد مربی از جلسات Finalize شده |

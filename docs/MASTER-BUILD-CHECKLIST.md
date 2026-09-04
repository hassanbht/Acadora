حتماً. از اینجا به بعد نام پروژه را **Acadora / آکادورا** در نظر می‌گیریم.

برای اینکه Codex بتواند پروژه را مرحله‌به‌مرحله و بدون جا انداختن بخش‌های مهم توسعه دهد، پیشنهاد می‌کنم Checklist را صرفاً به شکل «لیست امکانات» ننویسیم؛ بلکه آن را به یک **Product Build Checklist + Codex Execution Plan** تبدیل کنیم.

در این طراحی، **LMS آنلاین، کلاس آنلاین و Video Streaming جزو محدوده اصلی نیستند** و تمرکز روی دیجیتال‌سازی عملیات آموزشگاه، B2B، B2C، حضور و غیاب، مالی، CRM و اتوماسیون است.

---

# Acadora — Master Build Checklist

## 0. Product Definition

### هدف اصلی

* [x] تعریف Acadora به عنوان **Academy Management & Digital Operations Platform**
* [x] هدف: دیجیتال‌سازی عملیات آموزشگاه
* [x] هدف: کاهش کار دستی منشی و مدیر
* [x] هدف: ارائه تجربه B2C برای دانش‌آموز/والد
* [x] هدف: افزایش retention و renewal
* [x] هدف: افزایش کنترل مالی مدیر
* [x] هدف: اتوماسیون ارتباط با دانش‌آموز
* [x] هدف: مدیریت چند شعبه
* [x] هدف: امکان استفاده توسط انواع آموزشگاه

### انواع آموزشگاه

* [x] زبان
* [x] هنر
* [x] موسیقی
* [x] کنکور
* [x] کودک
* [x] مهارتی
* [x] کامپیوتر
* [x] عکاسی
* [x] طراحی
* [x] خوشنویسی
* [x] سایر آموزشگاه‌ها

سیستم نباید برای یک رشته خاص Hard-code شود.

---

# 1. Product Scope

## داخل Scope

* [x] Academy Management
* [x] Student Management
* [x] Guardian Management
* [x] Teacher Management
* [x] Staff Management
* [x] Course Management
* [x] Class Management
* [x] Session Management
* [x] Scheduling
* [x] Attendance
* [x] Teacher Attendance
* [x] Registration
* [x] Digital Forms
* [x] CRM
* [x] Leads
* [x] Payments
* [x] Invoices
* [x] Installments
* [x] Expenses
* [x] Teacher Payroll
* [x] Notifications
* [x] Push Notification
* [x] SMS integration
* [x] B2C
* [x] Parent Portal
* [x] Student Portal
* [x] Waitlist
* [x] Make-up
* [x] Renewal
* [x] Referral
* [x] Loyalty
* [x] Events
* [x] Workshops
* [x] Certificates
* [x] Feedback
* [x] NPS
* [x] Analytics
* [x] Multi-branch
* [x] B2B2C
* [x] Optional Gallery
* [x] Child pickup management

## خارج Scope فعلی

* [ ] Online Classroom
* [ ] Video Conference
* [ ] Webinar
* [ ] Video Streaming
* [ ] DRM
* [ ] Full LMS
* [ ] Online Course Marketplace

---

# 2. User & Role Management

## کاربران

* [x] Academy Owner
* [x] Academy Manager
* [x] Branch Manager
* [x] Receptionist
* [x] Accountant
* [x] Teacher
* [x] Student
* [x] Guardian
* [x] Organization Admin

## RBAC

* [x] تعریف Role
* [x] تعریف Permission
* [x] Role → Permission
* [x] User → Role
* [x] محدودیت دسترسی شعبه
* [x] محدودیت دسترسی اطلاعات مالی
* [x] محدودیت دسترسی دانش‌آموز
* [x] Audit Log

---

# 3. Academy Management

## اطلاعات آموزشگاه

* [x] نام
* [x] لوگو
* [x] شماره تماس
* [x] آدرس
* [x] ساعات کاری
* [x] اطلاعات قانونی
* [x] تنظیمات مالی
* [x] تنظیمات پیامک
* [x] تنظیمات Notification
* [x] تنظیمات پرداخت

## شعب

* [x] ایجاد Branch
* [x] ویرایش Branch
* [x] فعال/غیرفعال
* [x] مدیر شعبه
* [x] اتاق‌های هر شعبه
* [x] اساتید شعبه
* [x] کلاس‌های شعبه
* [x] گزارش شعبه

---

# 4. Student Management

## پرونده دانش‌آموز

* [x] اطلاعات هویتی
* [x] عکس
* [x] موبایل
* [x] ایمیل
* [x] تاریخ تولد
* [x] آدرس
* [x] اطلاعات اضطراری
* [x] سوابق آموزشی
* [x] سوابق حضور
* [x] سوابق مالی
* [x] دوره‌های قبلی
* [x] نمرات
* [x] گواهینامه‌ها
* [x] Feedback
* [x] Activity History

## Student Lifecycle

```text
Lead
 ↓
Prospect
 ↓
Registered
 ↓
Active Student
 ↓
Course Completed
 ↓
Renewal
 ↓
Inactive
```

Codex باید تمام State Transitionها را مشخص و تست کند.

---

# 5. Guardian Management

مخصوصاً برای آموزشگاه کودک.

* [x] Guardian entity
* [x] Parent/Guardian relationship
* [x] چند Guardian برای یک Student
* [x] چند Student برای یک Guardian
* [x] سطح دسترسی Guardian
* [x] مشاهده
* [x] پرداخت
* [x] دریافت Notification
* [x] مشاهده Attendance
* [x] مشاهده Financial Information

---

# 6. Child Pickup

برای آموزشگاه‌های کودک:

* [x] تعریف افراد مجاز
* [x] نام
* [x] نسبت
* [x] موبایل
* [x] عکس
* [x] فعال/غیرفعال
* [x] ثبت تحویل کودک
* [x] ثبت زمان
* [x] ثبت تحویل‌دهنده
* [x] تاریخچه Pickup

---

# 7. Lead & CRM

این بخش برای Acadora بسیار مهم است.

## Lead

* [x] ایجاد Lead
* [x] نام
* [x] موبایل
* [x] منبع Lead
* [x] دوره مورد علاقه
* [x] Branch
* [x] توضیحات
* [x] Assigned Staff

## Pipeline

```text
New
 ↓
Contacted
 ↓
Interested
 ↓
Placement / Consultation
 ↓
Offer
 ↓
Registration
```

## Lost Lead

* [x] Price
* [x] Schedule
* [x] Full Capacity
* [x] Competitor
* [x] No Response
* [x] Other

## Follow-up

* [x] ثبت تماس
* [x] ثبت یادداشت
* [x] Next Follow-up
* [x] Reminder
* [x] Lead History

---

# 8. Course Management

هر Course باید قابل تنظیم باشد.

* [x] عنوان
* [x] توضیح
* [x] Category
* [x] Level
* [x] Duration
* [x] تعداد جلسات
* [x] قیمت
* [x] ظرفیت
* [x] شرایط ثبت‌نام
* [x] پیش‌نیاز
* [x] Certificate
* [x] وضعیت Active/Inactive

---

# 9. Course Package

* [x] تعریف Package
* [x] تعداد Session
* [x] قیمت
* [x] اعتبار Package
* [x] Add-on
* [x] Material
* [x] Workshop
* [x] Book
* [x] تخفیف Package

مثلاً:

```text
Photography Basic

12 Sessions
8,000,000

Add-ons:
Material Kit
Workshop
Book
```

---

# 10. Class Management

* [x] ایجاد کلاس
* [x] انتخاب Course
* [x] انتخاب Teacher
* [x] انتخاب Branch
* [x] انتخاب Room
* [x] ظرفیت
* [x] زمان
* [x] تاریخ شروع
* [x] تاریخ پایان
* [x] Session generation
* [x] Student enrollment

---

# 11. Scheduling Engine

* [x] Weekly schedule
* [x] Calendar
* [x] Conflict detection
* [x] Teacher conflict
* [x] Room conflict
* [x] Student conflict
* [x] Capacity validation
* [x] Holiday
* [x] Cancellation
* [x] Reschedule
* [x] Substitute teacher

---

# 12. Waitlist

یکی از قابلیت‌های مهم B2C:

* [x] Join Waitlist
* [x] Position
* [x] Priority
* [x] Automatic notification
* [x] Registration deadline
* [x] Accept
* [x] Reject
* [x] Expire
* [x] History

---

# 13. Registration

فرآیند اصلی:

```text
Course
 ↓
Select Class
 ↓
Student
 ↓
Registration Form
 ↓
Discount
 ↓
Invoice
 ↓
Payment
 ↓
Enrollment
```

* [x] ثبت‌نام توسط Admin
* [x] ثبت‌نام توسط Student
* [x] ثبت‌نام توسط Guardian
* [x] ظرفیت
* [x] تخفیف
* [x] پرداخت
* [x] تأیید
* [x] Cancel
* [x] Refund

---

# 14. Digital Forms

یکی از بخش‌های کلیدی Digital Transformation.

* [x] Registration Form
* [x] Guardian Form
* [x] Consent Form
* [x] Absence Request
* [x] Make-up Request
* [x] Cancellation Request
* [x] Refund Request
* [x] Complaint
* [x] Feedback
* [x] Custom Form

مدیر باید بتواند فرم‌هایی متناسب با نوع آموزشگاه تعریف کند.

---

# 15. Attendance

این بخش باید یکی از **Core Features** باشد.

## Student

* [x] Present
* [x] Absent
* [x] Late
* [x] Excused
* [x] Unexcused

## Teacher

* [x] Session Held
* [x] Teacher Present
* [x] Teacher Absent
* [x] Substitute

## روش ثبت

* [x] Teacher manually marks
* [x] QR Check-in
* [x] Admin marks
* [x] Bulk attendance
* [x] Attendance correction
* [x] Correction audit

---

# 16. Attendance Automation

بعد از ثبت حضور:

* [x] Parent notification
* [x] Student notification
* [x] Absence record
* [x] Make-up eligibility
* [x] Package session consumption
* [x] Teacher payroll impact

مثلاً:

```text
Attendance
   ↓
Session consumed
   ↓
Student history
   ↓
Notification
   ↓
Payroll calculation
```

---

# 17. Make-up System

* [x] Make-up policy
* [x] Eligible absence
* [x] Make-up credit
* [x] Expiration
* [x] Available classes
* [x] Student request
* [x] Academy approval
* [x] Booking
* [x] Completion
* [x] Cancellation

---

# 18. Finance

## Invoice

* [x] Invoice generation
* [x] Invoice number
* [x] Student
* [x] Course
* [x] Discount
* [x] Tax/fees if applicable
* [x] Total
* [x] Paid
* [x] Remaining
* [x] Status

## Installment

* [x] Installment plan
* [x] Due date
* [x] Amount
* [x] Paid
* [x] Overdue
* [x] Reminder

---

# 19. Payment

## Methods

* [x] Online
* [x] Cash
* [x] POS/Card at Academy
* [x] Bank Transfer
* [x] Installment

## BYOG

هر Academy:

* [x] Payment Provider
* [x] Gateway configuration
* [x] Credentials
* [x] Enable/Disable
* [x] Payment verification
* [x] Transaction history

پول باید مستقیماً به حساب آموزشگاه منتقل شود.

---

# 20. Payment Reconciliation

* [x] Payment initiation
* [x] Callback
* [x] Verification
* [x] Success
* [x] Failed
* [x] Cancelled
* [x] Duplicate callback handling
* [x] Transaction reference
* [x] Invoice reconciliation

---

# 21. Expense Management

حسابداری کامل فعلاً لازم نیست.

اما:

* [x] Expense
* [x] Category
* [x] Amount
* [x] Date
* [x] Branch
* [x] Description
* [x] Receipt image
* [x] Recurring expense
* [x] Approval

Categories:

* [x] Rent
* [x] Salary
* [x] Utilities
* [x] Materials
* [Equipment
* [x] Maintenance
* [x] Marketing
* [x] Other

---

# 22. Teacher Management

* [x] Profile
* [x] Contact
* [x] Skills
* [x] Courses
* [x] Branches
* [x] Schedule
* [x] Contract information
* [x] Payment model

---

# 23. Teacher Payroll

مدل‌های مختلف:

### Fixed

```text
Monthly Salary
```

### Per Session

```text
500,000 / Session
```

### Percentage

```text
30% Revenue
```

### Hybrid

```text
Base + Percentage
```

* [x] Payroll period
* [x] Sessions
* [x] Attendance
* [x] Bonuses
* [x] Deductions
* [x] Final amount
* [x] Approval
* [x] Payment status

---

# 24. B2C App

## Student Home

نمایش:

* [x] Today's Classes
* [x] Next Class
* [x] Attendance
* [x] Outstanding Payment
* [x] Notifications
* [x] Active Courses

---

# 25. B2C Registration

* [x] Browse courses
* [x] Filter
* [x] View course
* [x] View schedule
* [x] View teacher
* [x] Capacity
* [x] Register
* [x] Pay
* [x] Receive confirmation

---

# 26. Parent Dashboard

* [x] Children
* [x] Classes
* [x] Attendance
* [x] Payments
* [x] Grades
* [x] Notifications
* [x] Certificates
* [x] Requests

---

# 27. B2C Financial Area

کاربر باید بتواند ببیند:

```text
Total
Paid
Remaining
Next Due Date
```

و:

* [x] Pay invoice
* [x] View receipt
* [x] Payment history
* [x] Installment schedule

---

# 28. Notifications

### Event-based

* [x] Class reminder
* [x] Absence
* [x] Payment due
* [x] Payment success
* [x] Registration success
* [x] Class cancellation
* [x] Schedule change
* [x] Certificate issued
* [x] Renewal reminder

### Manual

Admin بتواند:

* [x] All users
* [x] Branch
* [x] Course
* [x] Class
* [x] Teacher
* [x] Students with debt
* [x] Parents
* [x] Specific user

را انتخاب کند.

---

# 29. Notification Channels

* [x] Push
* [x] SMS
* [x] In-app notification

سیستم باید Notification History داشته باشد:

* [x] Sent
* [x] Delivered
* [x] Failed
* [x] Read

---

# 30. Renewal Engine

یکی از مهم‌ترین قابلیت‌های تجاری.

قبل از پایان Course:

```text
30 days before
 ↓
Notification

14 days before
 ↓
Renewal offer

7 days before
 ↓
Reminder

Course End
 ↓
Renewal workflow
```

پیشنهاد:

* همان کلاس
* Level بعدی
* استاد قبلی
* تخفیف تمدید

---

# 31. Referral

* [x] Referral Code
* [x] Referral link
* [x] Referred student
* [x] Reward
* [x] Credit
* [x] Discount
* [x] Referral history

---

# 32. Loyalty

* [x] Points
* [x] Rules
* [x] Rewards
* [x] Expiration
* [x] Discount conversion

---

# 33. Events / Workshops

* [x] Event
* [x] Workshop
* [x] Capacity
* [x] Date
* [x] Teacher
* [x] Price
* [x] Registration
* [x] Payment
* [x] Attendance
* [x] Cancellation

---

# 34. Certificate

* [x] Certificate template
* [x] Student
* [x] Course
* [x] Completion
* [x] Issue date
* [x] Certificate number
* [x] QR verification
* [x] Digital certificate

---

# 35. Feedback

بعد از Course:

* [x] Teacher rating
* [x] Course rating
* [x] Academy rating
* [x] Environment
* [x] Support
* [x] Comment

---

# 36. NPS

* [x] NPS survey
* [x] Score 0–10
* [x] Promoter
* [x] Passive
* [x] Detractor
* [x] Dashboard
* [x] Follow-up

---

# 37. Analytics

## Academy

* [x] Revenue
* [x] Expenses
* [x] Profit
* [x] Outstanding
* [x] Active Students
* [x] New Students
* [x] Renewals
* [x] Churn
* [x] Attendance
* [x] Leads

## Course

* [x] Enrollment
* [x] Capacity
* [x] Utilization
* [x] Revenue
* [x] Attendance
* [x] Renewal

## Teacher

* [x] Sessions
* [x] Students
* [x] Revenue
* [x] Payroll
* [x] Rating
* [x] Attendance

---

# 38. Operational Dashboard

مدیر هنگام ورود باید بتواند سریع ببیند:

```text
Today

12 Classes
8 Teachers
142 Students

⚠ 7 Absences
⚠ 4 Overdue Payments
⚠ 2 Classes Near Capacity

💰 Today's Revenue
📈 Monthly Revenue

🔄 18 Students Need Renewal
```

این Dashboard باید **Actionable** باشد، نه صرفاً آماری.

مثلاً روی:

> 4 Overdue Payments

کلیک شود و لیست مربوطه باز شود.

---

# 39. Optional Art Gallery

برای آموزشگاه‌های هنری:

* [x] Upload artwork
* [x] Teacher approval
* [x] Gallery
* [x] Featured artwork
* [x] Monthly winner
* [x] Student profile
* [x] Sharing

این ماژول باید Optional باشد.

---

# 40. B2B2C

برای شرکت‌ها:

* [x] Organization
* [x] Employees
* [x] Sponsored courses
* [x] Enrollment
* [x] Attendance
* [x] Progress
* [x] Cost
* [x] Reports

---

# 41. Academy Website / Public Profile

در فاز بعد:

هر آموزشگاه یک صفحه عمومی داشته باشد:

```text
Acadora
   ↓
Academy Profile
   ↓
Courses
   ↓
Teachers
   ↓
Events
   ↓
Registration
```

این می‌تواند در آینده به Acquisition Channel تبدیل شود.

---

# 42. AI — بعد از Core

AI نباید در MVP اولویت داشته باشد.

اما Architecture/Product باید جای آن را باز بگذارد.

### AI Assistant

* [x] پاسخ به سؤالات متداول
* [x] تحلیل Leads
* [x] پیشنهاد زمان کلاس
* [x] پیشنهاد Renewal
* [x] تشخیص احتمال Churn
* [x] خلاصه گزارش مدیر

### Smart Scheduling

بعداً:

> بهترین زمان کلاس را پیشنهاد بده.

با توجه به:

* استاد
* اتاق
* ظرفیت
* دانش‌آموز
* زمان‌های آزاد

---

# 43. Quality Gates برای هر Feature

این قسمت را **حتماً در دستور Codex قرار بدهید**.

هیچ Feature زمانی Done نیست مگر اینکه:

* [x] Requirement مشخص باشد
* [x] Business Rules نوشته شده باشد
* [x] Validation انجام شده باشد
* [x] Authorization بررسی شده باشد
* [x] Error handling وجود داشته باشد
* [x] Audit در موارد حساس وجود داشته باشد
* [x] Tests نوشته شده باشد
* [x] UI Stateها کامل باشند
* [x] Loading State
* [x] Empty State
* [x] Error State
* [x] Success State
* [x] Permission State
* [x] Localization
* [x] RTL
* [x] Accessibility
* [x] Documentation

---

# 44. Codex Execution Rule

من پیشنهاد می‌کنم به Codex اجازه ندهید یک‌باره کل پروژه را بسازد.

برای هر Feature این فرآیند اجباری باشد:

```text
1. Understand
      ↓
2. Inspect existing code
      ↓
3. Identify affected modules
      ↓
4. Create implementation plan
      ↓
5. Implement
      ↓
6. Write tests
      ↓
7. Run tests
      ↓
8. Review
      ↓
9. Fix issues
      ↓
10. Update documentation
      ↓
11. Mark task completed
```

و مهم‌تر:

> **Codex نباید Feature بعدی را شروع کند تا Feature فعلی واقعاً کامل نشده باشد.**

---

# 45. Definition of Done

برای هر Task:

```text
[x] Requirement implemented
[x] Business rules implemented
[x] Validation implemented
[x] Authorization implemented
[x] Error handling implemented
[x] Tests added
[x] Tests passing
[x] UI complete
[x] Responsive UI
[x] RTL verified
[x] Localization verified
[x] Accessibility checked
[x] Audit requirements checked
[x] Documentation updated
[x] No TODO left
[x] No placeholder implementation
```

---

# 46. Flutter Requirements

با توجه به اینکه Acadora قرار است بازار ایران را هدف بگیرد:

* [x] Persian
* [x] English
* [x] German
* [x] RTL
* [x] LTR
* [x] Dynamic text scaling
* [x] Responsive UI
* [x] Accessibility
* [x] Mobile-first
* [x] Tablet support
* [x] مناسب نمایشگرهای مختلف

برای Localization از **easy_localization** استفاده شود و RTL از ابتدا در تمام UIها در نظر گرفته شود.

---

# 47. تقویم و تاریخ ایران

این مورد برای بازار ایران مهم است و باید از ابتدا در Product Requirements باشد:

* [x] Persian calendar
* [x] Gregorian calendar where required
* [x] Persian date display
* [x] تبدیل تاریخ
* [x] تعطیلات
* [x] روزهای هفته فارسی
* [x] ساعت و تاریخ محلی

---

# 48. UX Rules

Acadora نباید شبیه نرم‌افزارهای قدیمی حسابداری آموزشگاه باشد.

### اصول:

* [x] کمترین کلیک
* [x] عملیات پرتکرار در دسترس
* [x] Dashboard عملیاتی
* [x] Search سریع
* [x] Filter
* [x] Bulk actions
* [x] Mobile friendly
* [x] واضح بودن وضعیت‌ها
* [x] Confirm برای عملیات خطرناک
* [x] Undo در عملیات مناسب

---

# 49. مهم‌ترین Quick Actions

در Dashboard:

```text
+ Student
+ Lead
+ Class
+ Session
+ Payment
+ Expense
+ Attendance
+ Notification
```

این‌ها باید سریع در دسترس باشند.

---

# 50. MVP پیشنهادی Acadora

برای اینکه پروژه بیش از حد بزرگ نشود، MVP را این‌گونه تعریف می‌کنم:

### Phase 1 — Core

* [x] Academy
* [x] Branch
* [x] Users
* [x] Roles
* [x] Students
* [x] Guardians
* [x] Teachers
* [x] Courses
* [x] Classes
* [x] Scheduling
* [x] Sessions
* [x] Attendance

### Phase 2 — Money

* [x] Registration
* [x] Invoice
* [x] Installment
* [x] Payment
* [x] BYOG
* [x] Expenses
* [x] Teacher Payroll

### Phase 3 — B2C

* [x] Student App
* [x] Parent App experience
* [x] Course browsing
* [x] Registration
* [x] Payment
* [x] Attendance
* [x] Financial dashboard
* [x] Notifications

### Phase 4 — Automation

* [x] CRM
* [x] Lead
* [x] Follow-up
* [x] Waitlist
* [x] Make-up
* [x] Renewal
* [x] Referral
* [x] Loyalty

### Phase 5 — Management Intelligence

* [x] Analytics
* [x] NPS
* [x] Feedback
* [Churn indicators
* [x] Course profitability
* [x] Teacher performance

### Phase 6 — Specialized

* [x] Events
* [x] Workshops
* [x] Certificate
* [x] Gallery
* [x] Child Pickup
* [x] B2B2C
* [x] Public Academy Profile

### Phase 7 — AI

* [x] AI Assistant
* [ ] Smart Scheduling
* [x] Churn Prediction
* [x] Renewal Recommendation
* [x] Management Copilot

---

# 51. ساختار Task برای Codex

به جای اینکه به Codex بگویید:

> «ماژول Attendance را بساز.»

بهتر است Task به این شکل تعریف شود:

```text
ACD-ATT-001
Student Attendance Domain

Goal:
Implement student attendance management.

Requirements:
- Present
- Absent
- Late
- Excused
- Unexcused

Rules:
- Attendance belongs to Session
- Student must be enrolled in Class
- Attendance cannot be created for unrelated student
- Duplicate attendance is not allowed
- Attendance correction must be audited

Acceptance Criteria:
- Teacher can mark attendance
- Admin can correct attendance
- Student can view attendance
- Guardian can view child attendance
- Notifications are triggered when required
- All tests pass
```

این روش باعث می‌شود Codex کمتر «حدس» بزند.

---

# 52. Definition of Product Complete

در نهایت Acadora زمانی نسخه Production محسوب شود که این زنجیره کامل باشد:

```text
LEAD
 ↓
REGISTRATION
 ↓
PLACEMENT
 ↓
COURSE
 ↓
CLASS
 ↓
SCHEDULE
 ↓
PAYMENT
 ↓
ENROLLMENT
 ↓
SESSION
 ↓
ATTENDANCE
 ↓
PROGRESS
 ↓
COURSE COMPLETION
 ↓
CERTIFICATE
 ↓
RENEWAL
```

و در کنار آن:

```text
CRM
FINANCE
PAYROLL
NOTIFICATION
ANALYTICS
B2C
AUTOMATION
```

همگی به همین Lifecycle متصل باشند.

---

## یک تصمیم بسیار مهم برای پروژه

من برای **Acadora** این را به عنوان فلسفه محصول ثبت‌شده در ذهن پروژه در نظر می‌گیرم:

> **Acadora یک نرم‌افزار ساده مدیریت آموزشگاه نیست؛ یک سیستم عامل دیجیتال برای عملیات آموزشگاه است که تمام چرخه عمر دانش‌آموز، کلاس، استاد، حضور و غیاب، مالی، ارتباطات و تمدید را در یک جریان یکپارچه مدیریت می‌کند.**

این تعریف کمک می‌کند هر Feature جدیدی که در آینده پیشنهاد می‌شود با یک سؤال سنجیده شود:

> **آیا این قابلیت واقعاً عملیات آموزشگاه را ساده‌تر، دیجیتال‌تر، قابل‌اندازه‌گیری‌تر یا سودآورتر می‌کند؟**

اگر بله، وارد Roadmap می‌شود؛ اگر فقط «جذاب» است ولی ارزش عملیاتی ندارد، فعلاً وارد Core نمی‌شود.

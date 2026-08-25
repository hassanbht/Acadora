حتماً. از اینجا به بعد نام پروژه را **Acadora / آکادورا** در نظر می‌گیریم.

برای اینکه Codex بتواند پروژه را مرحله‌به‌مرحله و بدون جا انداختن بخش‌های مهم توسعه دهد، پیشنهاد می‌کنم Checklist را صرفاً به شکل «لیست امکانات» ننویسیم؛ بلکه آن را به یک **Product Build Checklist + Codex Execution Plan** تبدیل کنیم.

در این طراحی، **LMS آنلاین، کلاس آنلاین و Video Streaming جزو محدوده اصلی نیستند** و تمرکز روی دیجیتال‌سازی عملیات آموزشگاه، B2B، B2C، حضور و غیاب، مالی، CRM و اتوماسیون است.

---

# Acadora — Master Build Checklist

## 0. Product Definition

### هدف اصلی

* [ ] تعریف Acadora به عنوان **Academy Management & Digital Operations Platform**
* [ ] هدف: دیجیتال‌سازی عملیات آموزشگاه
* [ ] هدف: کاهش کار دستی منشی و مدیر
* [ ] هدف: ارائه تجربه B2C برای دانش‌آموز/والد
* [ ] هدف: افزایش retention و renewal
* [ ] هدف: افزایش کنترل مالی مدیر
* [ ] هدف: اتوماسیون ارتباط با دانش‌آموز
* [ ] هدف: مدیریت چند شعبه
* [ ] هدف: امکان استفاده توسط انواع آموزشگاه

### انواع آموزشگاه

* [ ] زبان
* [ ] هنر
* [ ] موسیقی
* [ ] کنکور
* [ ] کودک
* [ ] مهارتی
* [ ] کامپیوتر
* [ ] عکاسی
* [ ] طراحی
* [ ] خوشنویسی
* [ ] سایر آموزشگاه‌ها

سیستم نباید برای یک رشته خاص Hard-code شود.

---

# 1. Product Scope

## داخل Scope

* [ ] Academy Management
* [ ] Student Management
* [ ] Guardian Management
* [ ] Teacher Management
* [ ] Staff Management
* [ ] Course Management
* [ ] Class Management
* [ ] Session Management
* [ ] Scheduling
* [ ] Attendance
* [ ] Teacher Attendance
* [ ] Registration
* [ ] Digital Forms
* [ ] CRM
* [ ] Leads
* [ ] Payments
* [ ] Invoices
* [ ] Installments
* [ ] Expenses
* [ ] Teacher Payroll
* [ ] Notifications
* [ ] Push Notification
* [ ] SMS integration
* [ ] B2C
* [ ] Parent Portal
* [ ] Student Portal
* [ ] Waitlist
* [ ] Make-up
* [ ] Renewal
* [ ] Referral
* [ ] Loyalty
* [ ] Events
* [ ] Workshops
* [ ] Certificates
* [ ] Feedback
* [ ] NPS
* [ ] Analytics
* [ ] Multi-branch
* [ ] B2B2C
* [ ] Optional Gallery
* [ ] Child pickup management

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

* [ ] Academy Owner
* [ ] Academy Manager
* [ ] Branch Manager
* [ ] Receptionist
* [ ] Accountant
* [ ] Teacher
* [ ] Student
* [ ] Guardian
* [ ] Organization Admin

## RBAC

* [ ] تعریف Role
* [ ] تعریف Permission
* [ ] Role → Permission
* [ ] User → Role
* [ ] محدودیت دسترسی شعبه
* [ ] محدودیت دسترسی اطلاعات مالی
* [ ] محدودیت دسترسی دانش‌آموز
* [ ] Audit Log

---

# 3. Academy Management

## اطلاعات آموزشگاه

* [ ] نام
* [ ] لوگو
* [ ] شماره تماس
* [ ] آدرس
* [ ] ساعات کاری
* [ ] اطلاعات قانونی
* [ ] تنظیمات مالی
* [ ] تنظیمات پیامک
* [ ] تنظیمات Notification
* [ ] تنظیمات پرداخت

## شعب

* [ ] ایجاد Branch
* [ ] ویرایش Branch
* [ ] فعال/غیرفعال
* [ ] مدیر شعبه
* [ ] اتاق‌های هر شعبه
* [ ] اساتید شعبه
* [ ] کلاس‌های شعبه
* [ ] گزارش شعبه

---

# 4. Student Management

## پرونده دانش‌آموز

* [ ] اطلاعات هویتی
* [ ] عکس
* [ ] موبایل
* [ ] ایمیل
* [ ] تاریخ تولد
* [ ] آدرس
* [ ] اطلاعات اضطراری
* [ ] سوابق آموزشی
* [ ] سوابق حضور
* [ ] سوابق مالی
* [ ] دوره‌های قبلی
* [ ] نمرات
* [ ] گواهینامه‌ها
* [ ] Feedback
* [ ] Activity History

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

* [ ] Guardian entity
* [ ] Parent/Guardian relationship
* [ ] چند Guardian برای یک Student
* [ ] چند Student برای یک Guardian
* [ ] سطح دسترسی Guardian
* [ ] مشاهده
* [ ] پرداخت
* [ ] دریافت Notification
* [ ] مشاهده Attendance
* [ ] مشاهده Financial Information

---

# 6. Child Pickup

برای آموزشگاه‌های کودک:

* [ ] تعریف افراد مجاز
* [ ] نام
* [ ] نسبت
* [ ] موبایل
* [ ] عکس
* [ ] فعال/غیرفعال
* [ ] ثبت تحویل کودک
* [ ] ثبت زمان
* [ ] ثبت تحویل‌دهنده
* [ ] تاریخچه Pickup

---

# 7. Lead & CRM

این بخش برای Acadora بسیار مهم است.

## Lead

* [ ] ایجاد Lead
* [ ] نام
* [ ] موبایل
* [ ] منبع Lead
* [ ] دوره مورد علاقه
* [ ] Branch
* [ ] توضیحات
* [ ] Assigned Staff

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

* [ ] Price
* [ ] Schedule
* [ ] Full Capacity
* [ ] Competitor
* [ ] No Response
* [ ] Other

## Follow-up

* [ ] ثبت تماس
* [ ] ثبت یادداشت
* [ ] Next Follow-up
* [ ] Reminder
* [ ] Lead History

---

# 8. Course Management

هر Course باید قابل تنظیم باشد.

* [ ] عنوان
* [ ] توضیح
* [ ] Category
* [ ] Level
* [ ] Duration
* [ ] تعداد جلسات
* [ ] قیمت
* [ ] ظرفیت
* [ ] شرایط ثبت‌نام
* [ ] پیش‌نیاز
* [ ] Certificate
* [ ] وضعیت Active/Inactive

---

# 9. Course Package

* [ ] تعریف Package
* [ ] تعداد Session
* [ ] قیمت
* [ ] اعتبار Package
* [ ] Add-on
* [ ] Material
* [ ] Workshop
* [ ] Book
* [ ] تخفیف Package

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

* [ ] ایجاد کلاس
* [ ] انتخاب Course
* [ ] انتخاب Teacher
* [ ] انتخاب Branch
* [ ] انتخاب Room
* [ ] ظرفیت
* [ ] زمان
* [ ] تاریخ شروع
* [ ] تاریخ پایان
* [ ] Session generation
* [ ] Student enrollment

---

# 11. Scheduling Engine

* [ ] Weekly schedule
* [ ] Calendar
* [ ] Conflict detection
* [ ] Teacher conflict
* [ ] Room conflict
* [ ] Student conflict
* [ ] Capacity validation
* [ ] Holiday
* [ ] Cancellation
* [ ] Reschedule
* [ ] Substitute teacher

---

# 12. Waitlist

یکی از قابلیت‌های مهم B2C:

* [ ] Join Waitlist
* [ ] Position
* [ ] Priority
* [ ] Automatic notification
* [ ] Registration deadline
* [ ] Accept
* [ ] Reject
* [ ] Expire
* [ ] History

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

* [ ] ثبت‌نام توسط Admin
* [ ] ثبت‌نام توسط Student
* [ ] ثبت‌نام توسط Guardian
* [ ] ظرفیت
* [ ] تخفیف
* [ ] پرداخت
* [ ] تأیید
* [ ] Cancel
* [ ] Refund

---

# 14. Digital Forms

یکی از بخش‌های کلیدی Digital Transformation.

* [ ] Registration Form
* [ ] Guardian Form
* [ ] Consent Form
* [ ] Absence Request
* [ ] Make-up Request
* [ ] Cancellation Request
* [ ] Refund Request
* [ ] Complaint
* [ ] Feedback
* [ ] Custom Form

مدیر باید بتواند فرم‌هایی متناسب با نوع آموزشگاه تعریف کند.

---

# 15. Attendance

این بخش باید یکی از **Core Features** باشد.

## Student

* [ ] Present
* [ ] Absent
* [ ] Late
* [ ] Excused
* [ ] Unexcused

## Teacher

* [ ] Session Held
* [ ] Teacher Present
* [ ] Teacher Absent
* [ ] Substitute

## روش ثبت

* [ ] Teacher manually marks
* [ ] QR Check-in
* [ ] Admin marks
* [ ] Bulk attendance
* [ ] Attendance correction
* [ ] Correction audit

---

# 16. Attendance Automation

بعد از ثبت حضور:

* [ ] Parent notification
* [ ] Student notification
* [ ] Absence record
* [ ] Make-up eligibility
* [ ] Package session consumption
* [ ] Teacher payroll impact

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

* [ ] Make-up policy
* [ ] Eligible absence
* [ ] Make-up credit
* [ ] Expiration
* [ ] Available classes
* [ ] Student request
* [ ] Academy approval
* [ ] Booking
* [ ] Completion
* [ ] Cancellation

---

# 18. Finance

## Invoice

* [ ] Invoice generation
* [ ] Invoice number
* [ ] Student
* [ ] Course
* [ ] Discount
* [ ] Tax/fees if applicable
* [ ] Total
* [ ] Paid
* [ ] Remaining
* [ ] Status

## Installment

* [ ] Installment plan
* [ ] Due date
* [ ] Amount
* [ ] Paid
* [ ] Overdue
* [ ] Reminder

---

# 19. Payment

## Methods

* [ ] Online
* [ ] Cash
* [ ] POS/Card at Academy
* [ ] Bank Transfer
* [ ] Installment

## BYOG

هر Academy:

* [ ] Payment Provider
* [ ] Gateway configuration
* [ ] Credentials
* [ ] Enable/Disable
* [ ] Payment verification
* [ ] Transaction history

پول باید مستقیماً به حساب آموزشگاه منتقل شود.

---

# 20. Payment Reconciliation

* [ ] Payment initiation
* [ ] Callback
* [ ] Verification
* [ ] Success
* [ ] Failed
* [ ] Cancelled
* [ ] Duplicate callback handling
* [ ] Transaction reference
* [ ] Invoice reconciliation

---

# 21. Expense Management

حسابداری کامل فعلاً لازم نیست.

اما:

* [ ] Expense
* [ ] Category
* [ ] Amount
* [ ] Date
* [ ] Branch
* [ ] Description
* [ ] Receipt image
* [ ] Recurring expense
* [ ] Approval

Categories:

* [ ] Rent
* [ ] Salary
* [ ] Utilities
* [ ] Materials
* [Equipment
* [ ] Maintenance
* [ ] Marketing
* [ ] Other

---

# 22. Teacher Management

* [ ] Profile
* [ ] Contact
* [ ] Skills
* [ ] Courses
* [ ] Branches
* [ ] Schedule
* [ ] Contract information
* [ ] Payment model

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

* [ ] Payroll period
* [ ] Sessions
* [ ] Attendance
* [ ] Bonuses
* [ ] Deductions
* [ ] Final amount
* [ ] Approval
* [ ] Payment status

---

# 24. B2C App

## Student Home

نمایش:

* [ ] Today's Classes
* [ ] Next Class
* [ ] Attendance
* [ ] Outstanding Payment
* [ ] Notifications
* [ ] Active Courses

---

# 25. B2C Registration

* [ ] Browse courses
* [ ] Filter
* [ ] View course
* [ ] View schedule
* [ ] View teacher
* [ ] Capacity
* [ ] Register
* [ ] Pay
* [ ] Receive confirmation

---

# 26. Parent Dashboard

* [ ] Children
* [ ] Classes
* [ ] Attendance
* [ ] Payments
* [ ] Grades
* [ ] Notifications
* [ ] Certificates
* [ ] Requests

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

* [ ] Pay invoice
* [ ] View receipt
* [ ] Payment history
* [ ] Installment schedule

---

# 28. Notifications

### Event-based

* [ ] Class reminder
* [ ] Absence
* [ ] Payment due
* [ ] Payment success
* [ ] Registration success
* [ ] Class cancellation
* [ ] Schedule change
* [ ] Certificate issued
* [ ] Renewal reminder

### Manual

Admin بتواند:

* [ ] All users
* [ ] Branch
* [ ] Course
* [ ] Class
* [ ] Teacher
* [ ] Students with debt
* [ ] Parents
* [ ] Specific user

را انتخاب کند.

---

# 29. Notification Channels

* [ ] Push
* [ ] SMS
* [ ] In-app notification

سیستم باید Notification History داشته باشد:

* [ ] Sent
* [ ] Delivered
* [ ] Failed
* [ ] Read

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

* [ ] Referral Code
* [ ] Referral link
* [ ] Referred student
* [ ] Reward
* [ ] Credit
* [ ] Discount
* [ ] Referral history

---

# 32. Loyalty

* [ ] Points
* [ ] Rules
* [ ] Rewards
* [ ] Expiration
* [ ] Discount conversion

---

# 33. Events / Workshops

* [ ] Event
* [ ] Workshop
* [ ] Capacity
* [ ] Date
* [ ] Teacher
* [ ] Price
* [ ] Registration
* [ ] Payment
* [ ] Attendance
* [ ] Cancellation

---

# 34. Certificate

* [ ] Certificate template
* [ ] Student
* [ ] Course
* [ ] Completion
* [ ] Issue date
* [ ] Certificate number
* [ ] QR verification
* [ ] Digital certificate

---

# 35. Feedback

بعد از Course:

* [ ] Teacher rating
* [ ] Course rating
* [ ] Academy rating
* [ ] Environment
* [ ] Support
* [ ] Comment

---

# 36. NPS

* [ ] NPS survey
* [ ] Score 0–10
* [ ] Promoter
* [ ] Passive
* [ ] Detractor
* [ ] Dashboard
* [ ] Follow-up

---

# 37. Analytics

## Academy

* [ ] Revenue
* [ ] Expenses
* [ ] Profit
* [ ] Outstanding
* [ ] Active Students
* [ ] New Students
* [ ] Renewals
* [ ] Churn
* [ ] Attendance
* [ ] Leads

## Course

* [ ] Enrollment
* [ ] Capacity
* [ ] Utilization
* [ ] Revenue
* [ ] Attendance
* [ ] Renewal

## Teacher

* [ ] Sessions
* [ ] Students
* [ ] Revenue
* [ ] Payroll
* [ ] Rating
* [ ] Attendance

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

* [ ] Upload artwork
* [ ] Teacher approval
* [ ] Gallery
* [ ] Featured artwork
* [ ] Monthly winner
* [ ] Student profile
* [ ] Sharing

این ماژول باید Optional باشد.

---

# 40. B2B2C

برای شرکت‌ها:

* [ ] Organization
* [ ] Employees
* [ ] Sponsored courses
* [ ] Enrollment
* [ ] Attendance
* [ ] Progress
* [ ] Cost
* [ ] Reports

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

* [ ] پاسخ به سؤالات متداول
* [ ] تحلیل Leads
* [ ] پیشنهاد زمان کلاس
* [ ] پیشنهاد Renewal
* [ ] تشخیص احتمال Churn
* [ ] خلاصه گزارش مدیر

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

* [ ] Requirement مشخص باشد
* [ ] Business Rules نوشته شده باشد
* [ ] Validation انجام شده باشد
* [ ] Authorization بررسی شده باشد
* [ ] Error handling وجود داشته باشد
* [ ] Audit در موارد حساس وجود داشته باشد
* [ ] Tests نوشته شده باشد
* [ ] UI Stateها کامل باشند
* [ ] Loading State
* [ ] Empty State
* [ ] Error State
* [ ] Success State
* [ ] Permission State
* [ ] Localization
* [ ] RTL
* [ ] Accessibility
* [ ] Documentation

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
[ ] Requirement implemented
[ ] Business rules implemented
[ ] Validation implemented
[ ] Authorization implemented
[ ] Error handling implemented
[ ] Tests added
[ ] Tests passing
[ ] UI complete
[ ] Responsive UI
[ ] RTL verified
[ ] Localization verified
[ ] Accessibility checked
[ ] Audit requirements checked
[ ] Documentation updated
[ ] No TODO left
[ ] No placeholder implementation
```

---

# 46. Flutter Requirements

با توجه به اینکه Acadora قرار است بازار ایران را هدف بگیرد:

* [ ] Persian
* [ ] English
* [ ] German
* [ ] RTL
* [ ] LTR
* [ ] Dynamic text scaling
* [ ] Responsive UI
* [ ] Accessibility
* [ ] Mobile-first
* [ ] Tablet support
* [ ] مناسب نمایشگرهای مختلف

برای Localization از **easy_localization** استفاده شود و RTL از ابتدا در تمام UIها در نظر گرفته شود.

---

# 47. تقویم و تاریخ ایران

این مورد برای بازار ایران مهم است و باید از ابتدا در Product Requirements باشد:

* [ ] Persian calendar
* [ ] Gregorian calendar where required
* [ ] Persian date display
* [ ] تبدیل تاریخ
* [ ] تعطیلات
* [ ] روزهای هفته فارسی
* [ ] ساعت و تاریخ محلی

---

# 48. UX Rules

Acadora نباید شبیه نرم‌افزارهای قدیمی حسابداری آموزشگاه باشد.

### اصول:

* [ ] کمترین کلیک
* [ ] عملیات پرتکرار در دسترس
* [ ] Dashboard عملیاتی
* [ ] Search سریع
* [ ] Filter
* [ ] Bulk actions
* [ ] Mobile friendly
* [ ] واضح بودن وضعیت‌ها
* [ ] Confirm برای عملیات خطرناک
* [ ] Undo در عملیات مناسب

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

* [ ] Academy
* [ ] Branch
* [ ] Users
* [ ] Roles
* [ ] Students
* [ ] Guardians
* [ ] Teachers
* [ ] Courses
* [ ] Classes
* [ ] Scheduling
* [ ] Sessions
* [ ] Attendance

### Phase 2 — Money

* [ ] Registration
* [ ] Invoice
* [ ] Installment
* [ ] Payment
* [ ] BYOG
* [ ] Expenses
* [ ] Teacher Payroll

### Phase 3 — B2C

* [ ] Student App
* [ ] Parent App experience
* [ ] Course browsing
* [ ] Registration
* [ ] Payment
* [ ] Attendance
* [ ] Financial dashboard
* [ ] Notifications

### Phase 4 — Automation

* [ ] CRM
* [ ] Lead
* [ ] Follow-up
* [ ] Waitlist
* [ ] Make-up
* [ ] Renewal
* [ ] Referral
* [ ] Loyalty

### Phase 5 — Management Intelligence

* [ ] Analytics
* [ ] NPS
* [ ] Feedback
* [Churn indicators
* [ ] Course profitability
* [ ] Teacher performance

### Phase 6 — Specialized

* [ ] Events
* [ ] Workshops
* [ ] Certificate
* [ ] Gallery
* [ ] Child Pickup
* [ ] B2B2C
* [ ] Public Academy Profile

### Phase 7 — AI

* [ ] AI Assistant
* [ ] Smart Scheduling
* [ ] Churn Prediction
* [ ] Renewal Recommendation
* [ ] Management Copilot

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

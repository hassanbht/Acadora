# Acadora – Data & Form Specification

**Version:** 1.0  
**Product:** Acadora  
**Market:** Iran  
**Product Type:** Academy Management ERP + B2C Student/Guardian Platform  
**Primary Focus:** Academy Management, Enrollment, Scheduling, Attendance, Financial Operations, Digitalization  
**Out of Scope:** Online Learning / LMS / Video Streaming

---

# 1. Purpose

This document defines the functional data model and UI form specifications for Acadora.

The purpose is to ensure that all developers, AI coding agents, Codex tasks, backend APIs, Flutter screens, and database models use the same terminology and business rules.

This document defines:

- Entities
- Relationships
- Create Forms
- Edit Forms
- Detail Screens
- List Screens
- Required Fields
- Validation Rules
- Business Rules
- Status Transitions
- Search and Filters
- Acceptance Criteria

---

# 2. Product Scope

Acadora is a comprehensive academy management platform designed for the Iranian market.

The system supports:

- Academy management
- Multiple branches
- Educational departments
- Course catalog
- Course offerings
- Classes and groups
- Teachers
- Students
- Guardians
- Registration
- Enrollment
- Scheduling
- Sessions
- Attendance
- Student financial management
- Installments
- Discounts
- Notifications
- Waitlists
- Placement assessments
- Lead management
- Digital process automation

The following features are explicitly outside the initial scope:

- Video learning platform
- Recorded course streaming
- Online classroom infrastructure
- LMS content authoring
- Video DRM

---

# 3. Global Form Standards

All forms in Acadora must follow the same UX rules.

---

## 3.1 Required Field Indicator

Required fields must be visually marked.

Example:

```text
First Name *
Last Name *
Mobile Number *
```

The application must prevent submission when required fields are missing.

---

## 3.2 Create vs Edit

Create forms must contain only the minimum required fields.

Edit forms may contain additional fields.

Example:

### Student Create

```text
First Name *
Last Name *
Mobile Number
```

### Student Edit

```text
Personal Information
Contact Information
Address
Identity Information
Guardians
Emergency Contacts
Documents
Custom Fields
```

---

## 3.3 Unsaved Changes

If a user modifies a form and attempts to leave:

```text
You have unsaved changes.
Do you want to discard them?
```

Actions:

```text
Cancel
Discard Changes
Save
```

---

## 3.4 Delete Rules

Entities with historical records must generally not be physically deleted.

Instead:

```text
Active
Inactive
Archived
```

must be used.

Examples:

- Student
- Teacher
- Course
- Branch

---

## 3.5 Audit Information

Every important entity must store:

```text
CreatedAt
CreatedBy
UpdatedAt
UpdatedBy
```

Important financial records must also support immutable audit history.

---

# 4. Global Entity Relationship Map

```text
Academy
│
├── Branch
│   │
│   ├── Room
│   │
│   └── Class
│
├── Department
│
├── Academic Term
│
├── Course Category
│
├── Course
│   │
│   └── Course Offering
│       │
│       └── Class
│           │
│           └── Session
│               │
│               └── Attendance
│
├── Teacher
│   │
│   └── Teacher Assignment
│
├── Student
│   │
│   ├── Guardian
│   ├── Emergency Contact
│   ├── Document
│   │
│   ├── Registration
│   │
│   └── Enrollment
│       │
│       ├── Class
│       └── Attendance
│
└── Finance
    │
    ├── Invoice
    │   └── Invoice Item
    │
    ├── Payment
    │
    ├── Installment Plan
    │
    └── Discount
```

---

# =====================================================
# MODULE 01 – ACADEMY
# =====================================================

# 5. Entity: Academy

The Academy entity represents the main educational organization.

Normally, one tenant has one Academy profile.

---

## 5.1 Academy Create Form

### Fields

| Property | Label | Type | Required |
|---|---|---|---|
| Name | نام آموزشگاه | Text | Yes |
| DisplayName | نام نمایشی | Text | No |
| Phone | تلفن | Text | No |
| Mobile | موبایل | Text | No |
| Email | ایمیل | Text | No |
| Website | وب‌سایت | Text | No |
| Logo | لوگو | File/Image | No |

---

## 5.2 Academy Edit Form

### Tab: Basic Information

```text
Name
Display Name
Phone
Mobile
Email
Website
Logo
```

### Tab: Address

```text
Province
City
Address
Postal Code
```

### Tab: Legal Information

```text
Legal Name
National ID
Registration Number
License Number
```

---

## 5.3 Validation

```text
Name:
Minimum 2 characters
Maximum 150 characters

Email:
Valid email format

Website:
Valid URL

Mobile:
Iranian mobile number format
```

---

# =====================================================
# MODULE 02 – BRANCH
# =====================================================

# 6. Entity: Branch

A branch represents a physical or operational location.

---

## 6.1 Branch Create Form

### Required Fields

```text
Name *
```

### Optional Fields

```text
Code
Phone
Mobile
Email
Manager
```

### Address

```text
Province
City
Address
Postal Code
```

---

## 6.2 Branch Status

```text
Active
Inactive
Closed
```

---

## 6.3 Business Rules

```text
Branch Name must be unique within the Academy.

A closed branch cannot accept new registrations.

A branch with active classes cannot be physically deleted.
```

---

# =====================================================
# MODULE 03 – DEPARTMENT
# =====================================================

# 7. Entity: Department

Examples:

```text
Design
Photography
Calligraphy
Children
Digital Arts
Konkur Preparation
Miniature Painting
```

---

## 7.1 Department Form

| Property | Required |
|---|---|
| Name | Yes |
| Code | No |
| Description | No |
| Manager | No |
| IsActive | Yes |

---

## 7.2 Detail Screen

```text
Department Overview
│
├── Courses
├── Teachers
├── Active Classes
├── Students
└── Financial Summary
```

---

# =====================================================
# MODULE 04 – ACADEMIC TERM
# =====================================================

# 8. Entity: Academic Term

Examples:

```text
Spring 1405
Summer 1405
Fall 1405
Winter 1405
```

---

## 8.1 Academic Term Form

| Property | Required |
|---|---|
| Name | Yes |
| Code | No |
| StartDate | Yes |
| EndDate | Yes |
| RegistrationStartDate | No |
| RegistrationEndDate | No |
| IsActive | Yes |

---

## 8.2 Validation

```text
StartDate must be before EndDate.

RegistrationStartDate must be before RegistrationEndDate.
```

---

## 8.3 Status

```text
Upcoming
RegistrationOpen
Active
Completed
Closed
```

---

# =====================================================
# MODULE 05 – COURSE CATEGORY
# =====================================================

# 9. Entity: Course Category

Categories are used to organize courses.

Example:

```text
Photography
├── Beginner
├── Intermediate
├── Advanced
└── Workshop
```

---

## 9.1 Fields

| Property | Required |
|---|---|
| Name | Yes |
| Department | No |
| ParentCategory | No |
| Description | No |
| SortOrder | No |
| IsActive | Yes |

---

# =====================================================
# MODULE 06 – COURSE
# =====================================================

# 10. Entity: Course

A Course is the educational product definition.

A Course is not a specific class.

Example:

```text
Photography Fundamentals
```

---

## 10.1 Course Create Form

### Basic Information

| Field | Required |
|---|---|
| Name | Yes |
| Code | No |
| Department | No |
| Category | No |
| Description | No |

---

### Educational Information

| Field | Required |
|---|---|
| DifficultyLevel | No |
| DefaultSessionCount | No |
| DefaultSessionDuration | No |
| MinimumAge | No |
| MaximumAge | No |
| PrerequisiteCourse | No |

---

### Registration Rules

| Field | Required |
|---|---|
| AllowOnlineRegistration | No |
| AllowInstallment | No |
| AllowDiscount | No |
| RequirePlacement | No |
| RequireApproval | No |

---

## 10.2 Difficulty Levels

```text
Beginner
Intermediate
Advanced
Professional
```

---

## 10.3 Course Detail Screen

```text
Course Overview
│
├── Basic Information
├── Course Offerings
├── Classes
├── Teachers
├── Pricing History
└── Registration Statistics
```

---

# =====================================================
# MODULE 07 – COURSE OFFERING
# =====================================================

# 11. Entity: Course Offering

A Course Offering represents a specific commercial and academic offering of a Course.

Example:

```text
Course:
Photography Fundamentals

Offering:
Fall 1405
Branch Tehran
12 Sessions
4,500,000 Tomans
```

---

## 11.1 Course Offering Form

### Required

```text
Course *
Branch *
```

### Optional

```text
Academic Term
Start Date
End Date
Session Count
Session Duration
Capacity
Base Price
Registration Fee
Material Fee
```

---

## 11.2 Total Base Price

```text
Total Base Price =
Base Price
+ Registration Fee
+ Material Fee
```

The final registration price may change due to discounts.

---

# =====================================================
# MODULE 08 – CLASS
# =====================================================

# 12. Entity: Class

A Class is the actual group where students attend.

Example:

```text
Photography Fundamentals
Saturday Evening Group
Teacher: Ahmad Ahmadi
Capacity: 15
```

---

## 12.1 Class Create Form

### Required

```text
Course Offering *
Capacity *
```

### Optional

```text
Name
Teacher
Assistant Teacher
Room
Minimum Enrollment
```

---

## 12.2 Class Status

```text
Draft
OpenForRegistration
Full
InProgress
Completed
Cancelled
```

---

## 12.3 Class Detail Screen

```text
Class
│
├── Overview
├── Schedule
├── Sessions
├── Students
├── Attendance
├── Teacher
├── Financial Summary
└── Activity History
```

---

## 12.4 Capacity Rules

```text
Enrollment Count cannot exceed Capacity.

When Capacity is reached:
Class Status = Full
New registrations go to Waitlist.
```

---

# =====================================================
# MODULE 09 – TEACHER
# =====================================================

# 13. Entity: Teacher

---

## 13.1 Teacher Create Form

### Required

```text
First Name *
Last Name *
Mobile *
```

### Optional

```text
National Code
Email
Photo
Birth Date
Address
```

---

## 13.2 Professional Information

```text
Biography
Education
Experience
Skills
Specializations
```

---

## 13.3 Employment Information

```text
Employment Type
Start Date
End Date
Status
```

Employment Type:

```text
FullTime
PartTime
Contract
Freelance
GuestTeacher
```

---

## 13.4 Payment Model

```text
Fixed
PerSession
PerHour
PerStudent
RevenuePercentage
Hybrid
```

---

## 13.5 Teacher Detail Screen

```text
Teacher Profile
│
├── Personal Information
├── Contact Information
├── Professional Profile
├── Assigned Classes
├── Availability
├── Sessions
├── Attendance
└── Payment Summary
```

---

# =====================================================
# MODULE 10 – STUDENT
# =====================================================

# 14. Entity: Student

The Student entity represents the person receiving educational services.

---

## 14.1 Student Quick Create Form

Required:

```text
First Name *
Last Name *
Mobile
```

Mobile should be optional because minors may not have a personal phone number.

---

## 14.2 Student Full Profile

### Tab 1 – Personal Information

```text
First Name *
Last Name *
Birth Date
Gender
National Code
Photo
```

---

### Tab 2 – Contact Information

```text
Mobile
Alternative Mobile
Email
```

---

### Tab 3 – Address

```text
Province
City
Address
Postal Code
```

---

### Tab 4 – Educational Information

```text
School Name
Education Level
Previous Experience
Notes
```

These fields must support Custom Fields because requirements differ by academy type.

---

## 14.3 Student Duplicate Detection

Before creating a student:

```text
Search by:

1. National Code
2. Mobile
3. First Name + Last Name + Birth Date
```

If a potential duplicate exists:

```text
Possible duplicate student found.
```

The user must decide:

```text
Use Existing Student
Create New Student
```

---

## 14.4 Student Detail Screen

```text
Student Profile
│
├── Overview
├── Personal Information
├── Guardians
├── Emergency Contacts
├── Enrollments
├── Attendance
├── Financial
├── Documents
├── Notifications
└── Activity Timeline
```

---

# =====================================================
# MODULE 11 – GUARDIAN
# =====================================================

# 15. Entity: Guardian

A Guardian must be independent from Student.

One Guardian can be connected to multiple Students.

---

## 15.1 Guardian Form

Required:

```text
First Name *
Last Name *
```

Optional:

```text
Mobile
National Code
Email
Address
```

---

## 15.2 Relationship

```text
Father
Mother
LegalGuardian
Relative
Other
```

---

## 15.3 Guardian Permissions

For each Student relationship:

```text
CanViewProfile
CanViewAttendance
CanViewFinancial
CanPay
CanReceiveNotifications
```

---

# =====================================================
# MODULE 12 – REGISTRATION
# =====================================================

# 16. Entity: Registration

Registration is the application and registration process.

It should not be immediately equal to Enrollment.

---

## 16.1 Registration Wizard

### Step 1 – Select Student

```text
Search Existing Student
OR
Create Student
```

---

### Step 2 – Select Educational Product

Selection order:

```text
Branch
↓
Department
↓
Course
↓
Course Offering
↓
Available Class
```

The system must only display valid options.

---

### Step 3 – Registration Validation

System automatically checks:

```text
Capacity
Age Requirement
Prerequisite
Duplicate Enrollment
Registration Period
Outstanding Balance Policy
```

---

### Step 4 – Pricing

Display:

```text
Base Price
Registration Fee
Material Fee
Discount
Final Amount
```

---

### Step 5 – Payment Method

```text
Full Payment
Installment
Pay Later
```

---

### Step 6 – Confirmation

```text
Registration Summary
Terms
Final Confirmation
```

---

## 16.2 Registration Status

```text
Draft
PendingApproval
PendingPayment
Approved
Rejected
Cancelled
```

---

# =====================================================
# MODULE 13 – ENROLLMENT
# =====================================================

# 17. Entity: Enrollment

Enrollment represents the confirmed participation of a Student in a Class.

---

## 17.1 Enrollment Fields

```text
Student *
Class *
Registration
Enrollment Date *
Start Date
Status *
```

---

## 17.2 Enrollment Status

```text
Pending
Active
Suspended
Completed
Dropped
Cancelled
```

---

## 17.3 Enrollment Detail

```text
Enrollment
│
├── Student
├── Class
├── Sessions
├── Attendance Summary
├── Financial Summary
└── Status History
```

---

# =====================================================
# MODULE 14 – SESSION
# =====================================================

# 18. Entity: Session

A Session is an actual class meeting.

---

## 18.1 Session Form

Required:

```text
Class *
Date *
Start Time *
End Time *
```

Optional:

```text
Teacher
Room
Notes
```

---

## 18.2 Session Status

```text
Scheduled
Held
Cancelled
Rescheduled
```

---

## 18.3 Session Detail

```text
Session
│
├── Information
├── Attendance
├── Teacher
├── Notes
└── History
```

---

# =====================================================
# MODULE 15 – ATTENDANCE
# =====================================================

# 19. Entity: Attendance

Attendance must be designed as a major Acadora feature.

Relationship:

```text
Class
↓
Session
↓
Enrollment
↓
Attendance
```

---

## 19.1 Attendance Status

```text
Present
Absent
Late
Excused
Unexcused
```

---

## 19.2 Attendance Fields

```text
Session *
Enrollment *
Status *
CheckInTime
CheckOutTime
Note
RecordedBy
RecordedAt
```

---

## 19.3 Teacher Attendance Screen UX

When a teacher opens a session:

```text
Photography Fundamentals
Session 5
```

The system displays all active students.

Default:

```text
All students = Present
```

Teacher changes only exceptions.

Example:

```text
Ali      → Absent
Sara     → Late
Reza     → Excused
```

---

## 19.4 Attendance Business Rules

```text
Attendance cannot exist without a Session.

Student must have Active Enrollment.

Cancelled Session cannot have Attendance.

Cancelled Enrollment cannot receive Attendance.

Each Enrollment can only have one Attendance record per Session.
```

---

# =====================================================
# MODULE 16 – FINANCE
# =====================================================

# 20. Student Financial Summary

Every Student must have a financial summary.

```text
Total Invoiced
Total Paid
Outstanding Balance
Overdue Amount
Credit Balance
```

---

# 21. Entity: Invoice

---

## 21.1 Invoice Header

```text
Invoice Number
Student *
Issue Date *
Due Date
Status *
Description
```

---

## 21.2 Invoice Items

Examples:

```text
Course Tuition
Material Fee
Registration Fee
Discount
Other Charges
```

---

## 21.3 Invoice Summary

```text
Subtotal
Discount
Final Amount
Paid Amount
Remaining Amount
```

---

## 21.4 Invoice Status

```text
Draft
Pending
PartiallyPaid
Paid
Overdue
Cancelled
Refunded
```

---

# =====================================================
# MODULE 17 – PAYMENT
# =====================================================

# 22. Entity: Payment

---

## 22.1 Payment Form

Required:

```text
Invoice *
Amount *
Payment Method *
Payment Date *
```

Optional:

```text
Reference Number
Description
Attachment
```

---

## 22.2 Payment Method

```text
OnlineGateway
Cash
POS
BankTransfer
Wallet
Other
```

---

## 22.3 Payment Rules

```text
Payment Amount must be greater than zero.

Payment cannot exceed outstanding balance
unless Credit Balance is allowed.

Confirmed payment cannot be deleted.

Incorrect payment must be reversed using
a separate financial transaction.
```

---

# =====================================================
# MODULE 18 – INSTALLMENTS
# =====================================================

# 23. Entity: Installment Plan

---

## 23.1 Installment Plan

```text
Invoice *
Installment Count *
Total Amount *
```

---

## 23.2 Installment Item

```text
Installment Number
Amount
Due Date
Status
Paid Amount
```

---

## 23.3 Status

```text
Pending
PartiallyPaid
Paid
Overdue
Cancelled
```

---

# =====================================================
# MODULE 19 – DISCOUNTS
# =====================================================

# 24. Entity: Discount

Discount types:

```text
Percentage
FixedAmount
Coupon
Manual
Automatic
Referral
Loyalty
Sibling
Campaign
```

---

## 24.1 Discount Form

```text
Name *
Code
Discount Type *
Value *
Maximum Amount
Start Date
End Date
Usage Limit
Description
```

---

## 24.2 Eligibility

Discount may be limited to:

```text
Specific Course
Specific Department
Specific Branch
Specific Student
Student Group
Academic Term
```

---

# =====================================================
# MODULE 20 – WAITLIST
# =====================================================

# 25. Entity: Waitlist

When Class Capacity is full:

```text
Class
│
└── Waitlist
    │
    ├── Student A
    ├── Student B
    └── Student C
```

---

## 25.1 Waitlist Fields

```text
Student *
Class *
Requested Date *
Priority
Status *
Note
```

Status:

```text
Waiting
Offered
Accepted
Expired
Cancelled
```

---

# =====================================================
# MODULE 21 – PLACEMENT ASSESSMENT
# =====================================================

# 26. Entity: Placement Assessment

Useful for level-based academies.

---

## 26.1 Fields

```text
Student *
Assessment Date *
Assessment Type
Assessor
Score
Recommended Course
Recommended Level
Notes
```

Status:

```text
Draft
Completed
Approved
Expired
```

---

# =====================================================
# MODULE 22 – NOTIFICATIONS
# =====================================================

# 27. Entity: Notification

Notification targets:

```text
Entire Academy
Branch
Department
Course
Class
Students
Guardians
Teachers
Specific Users
```

---

## 27.1 Notification Form

```text
Title *
Message *
Target Type *
Target *
Channel *
Send Now
Schedule Date
```

Channels:

```text
InApp
Push
SMS
Email
```

---

# =====================================================
# MODULE 23 – LEADS AND APPLICANTS
# =====================================================

# 28. Entity: Lead

This module is strongly recommended for Acadora.

Not everyone who contacts the academy becomes a student.

---

## 28.1 Lead Form

Required:

```text
Name *
Mobile *
```

Optional:

```text
Interested Course
Source
Branch
Notes
```

Source:

```text
Instagram
Website
Referral
WalkIn
Phone
Advertisement
Other
```

---

## 28.2 Lead Status

```text
New
Contacted
Interested
FollowUp
Registered
Lost
```

---

# =====================================================
# MODULE 24 – ACTIVITY TIMELINE
# =====================================================

# 29. Student Timeline

The Student Detail page must include a chronological timeline.

Example:

```text
1405/06/01
Student Created

1405/06/03
Registered for Photography Fundamentals

1405/06/03
Invoice Created

1405/06/04
Payment Received

1405/06/10
First Attendance Recorded
```

---

# =====================================================
# MODULE 25 – LIST SCREEN STANDARD
# =====================================================

# 30. Every List Screen

Every major module should contain:

```text
Search
Filters
Sorting
Pagination
Quick Actions
```

---

# 31. Student List

Search by:

```text
First Name
Last Name
Mobile
National Code
Student Number
```

Filters:

```text
Branch
Course
Class
Enrollment Status
Student Status
```

Quick Actions:

```text
View
Edit
Register
Financial
Attendance
Send Notification
Deactivate
```

---

# 32. Class List

Filters:

```text
Branch
Teacher
Course
Academic Term
Status
Capacity
```

---

# =====================================================
# MODULE 26 – CUSTOM FIELDS
# =====================================================

# 33. Custom Fields

Different academy types require different information.

Example:

Art Academy:

```text
Previous Art Experience
Preferred Art Style
```

Photography Academy:

```text
Camera Model
Photography Experience
```

Children Academy:

```text
School Name
Special Notes
```

Therefore Acadora must support configurable Custom Fields.

---

## 33.1 Custom Field Types

```text
Text
Number
Date
Boolean
Select
MultiSelect
File
```

---

# =====================================================
# MODULE 27 – COMPLETE STUDENT JOURNEY
# =====================================================

# 34. Student Lifecycle

```text
Lead
↓
Student Created
↓
Profile Completed
↓
Placement Assessment (Optional)
↓
Course Selected
↓
Class Selected
↓
Registration Created
↓
Price Calculated
↓
Invoice Created
↓
Payment / Installment
↓
Registration Approved
↓
Enrollment Activated
↓
Sessions Created
↓
Attendance Recorded
↓
Course Completed
↓
Enrollment Completed
```

---

# 35. Core Product Rule

The most important Acadora principle is:

```text
Student is not Course.

Course is not Class.

Registration is not Enrollment.

Enrollment is not Attendance.

Invoice is not Payment.
```

Each concept must remain independent.

---

# 36. Development Order

Codex implementation should follow this order:

```text
Phase 1
Academy
Branch
Department
Academic Term

Phase 2
Course Category
Course
Course Offering
Class

Phase 3
Teacher
Teacher Availability
Teacher Assignment

Phase 4
Student
Guardian
Emergency Contact
Documents

Phase 5
Lead
Placement Assessment
Registration
Enrollment

Phase 6
Session
Attendance

Phase 7
Invoice
Payment
Installment
Discount

Phase 8
Waitlist
Notifications
Activity Timeline

Phase 9
Reporting
Analytics
Automation
```

---

# 37. Minimum Acceptance Criteria

A module is considered complete only when:

```text
Create works.

Edit works.

Detail works.

List works.

Search works.

Filtering works.

Validation works.

Business rules work.

Relationships are visible.

Unauthorized access is prevented.

Audit information is stored.
```

---

# End of Data & Form Specification
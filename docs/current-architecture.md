# Current Acadora Architecture & Canonical Map (Phase 6)

This document is the authoritative architectural reference for Acadora following Phase 6 consolidation. It documents the canonical ownership, storage, API surface, services, scoping rules, and presentation touchpoints for every core domain concept, followed by verified end-to-end execution flows.

---

## 1. Canonical Domain Matrix

| Domain Concept | Canonical Entity | Canonical Database Table | Canonical Service / Handler | Canonical API Surface | Flutter Entry Point | Access Scope |
|---|---|---|---|---|---|---|
| **Tenant** | `Tenant` | `tenant` | `ITenantContext`, `TenantCacheService` | `/admin/tenants/current` | Auth / Organization shell | Global / Multi-Tenant Root |
| **Branch** | `Branch` | `branch` | `BranchManagementService` | `/admin/branches`, `/admin/branches/{id}/rooms` | `BranchManagementScreen` | Tenant + Branch Scope |
| **Identity & Users** | `AppUser`, `AppRole`, `RefreshToken` | `app_user`, `app_role`, `refresh_token` | `AuthService`, `JwtTokenProvider` | `/auth/token`, `/auth/refresh`, `/auth/change-password` | `OtpLoginScreen`, `ChangePasswordScreen` | Tenant Scope |
| **Person** | `Person` | `person` | Domain Core Aggregate | `/people/students`, `/people/teachers`, `/people/staff` | People directory & 360 views | Tenant Scope |
| **Student** | `Person` (Type=Student), `StudentProfile` | `person`, `student_profile` | `StudentApplicationService` | `/students/{id}`, `/people/students` | `StudentProfileScreen`, `Student360Screen` | Tenant + Branch Scope |
| **Guardian / Family** | `Person` (Type=Guardian), `GuardianStudentLink` | `person`, `guardian_student_link` | `GuardianService` | `/guardian/children`, `/people/students/{id}/guardians` | `ParentPortalScreen`, `ParentRequestsScreen` | Tenant + Child Scope |
| **Teacher** | `Person` (Type=Teacher), `TeacherProfile` | `person`, `teacher_profile` | `TeacherService` | `/people/teachers`, `/analytics/teacher-performance` | Teacher Experience Shell | Tenant + Branch Scope |
| **Course & Level** | `Course`, `CourseLevel` | `course`, `course_level` | `AcademicCatalog` | `/academic/courses`, `/academic/courses/{id}/levels` | `CourseCatalogScreen` | Tenant Scope |
| **Course Offering** | `CourseOffering` | `course_offering` | `AcademicCatalog` | `/academic/course-offerings` | Course Offering Directory | Tenant + Branch Scope |
| **Class Group** | `ClassGroup`, `ClassSchedulePattern` | `class_group`, `class_schedule_pattern` | `ClassGroupAggregate` | `/academic/classes`, `/academic/classes/{id}/patterns` | `TeacherAssignmentsScreen`, Class selector | Tenant + Branch Scope |
| **Class Session** | `ClassSession` | `class_session` | `ClassSessionAggregate`, `ScheduledReminderEngine` | `/academic/sessions`, `/attendance/sessions/{id}` | Session List & Calendar | Tenant + Teacher Scope |
| **Attendance** | `AttendanceRecord`, `TeacherSessionConfirmation` | `attendance_record`, `teacher_session_confirmation` | `AttendanceService` | `/attendance/sessions/{id}/confirm`, `/attendance/records` | Teacher Attendance & Drift SQLite sync | Tenant + Teacher Scope |
| **Registration** | `RegistrationApplication`, `FormSubmission` | `form_submission`, `digital_enrollment_contract` | `RegistrationWorkflow` | `/academic/enrollments/wizard`, `/academic/enrollment-contracts/full-registration` | `ComprehensiveEnrollmentScreen` | Tenant + Branch Scope |
| **Enrollment** | `Enrollment` | `enrollment` | `EnrollmentService` | `/academic/enrollments`, `/academic/students/{id}/enrollments` | Student 360 / Enrollments | Tenant + Student/Branch Scope |
| **Invoice & Items** | `Invoice`, `InvoiceItem` | `invoice`, `invoice_item` | `BillingService` | `/finance/invoices`, `/finance/invoices/{id}` | Invoice Manager & Checkout | Tenant Scope |
| **Installment** | `Installment` | `installment` | `InstallmentPaymentService` | `/finance/installments/{id}/pay`, `/finance/installments` | `InstallmentsSheet`, Checkout | Tenant Scope |
| **Payment Gateway Configuration** | `TenantPaymentConfig` | `tenant_payment_config` | `ITenantPaymentConfigResolver`, `PaymentCredentialProtector` | `/admin/payment-gateways/config`, `/admin/payment-gateways/test` | Gateway Management Screen | Strict Tenant RLS (Forced) |
| **Payment Attempt & Transaction** | `PaymentTransaction` | `payment_transaction` | `OnlinePaymentService`, `IPaymentGateway` (SizPay / PayPing) | `/payments/initiate`, `/payments/callback/{token}`, `/payments/verify` | In-App / External Browser Gateway | Tenant Isolation + Idempotency |
| **Ledgers & Settlement** | `AccountLedgerEntry`, `BillingAccount` | `account_ledger`, `billing_account` | `FinancialSettlementEngine` | Shared settlement pipeline (internal) | Cashier & Financial Reports | Append-Only, Audit Enforced |
| **Refunds** | `RefundRecord` | `refund_record` | `RefundWorkflow` | `/finance/refunds` | Refund Management Screen | Tenant + Approver Scope |
| **Contract** | `DigitalEnrollmentContract`, `DocumentSignature` | `digital_enrollment_contract`, `document_signature` | `DigitalContractService` | `/academic/enrollment-contracts/{id}/sign` | Digital Signature Pad Screen | Tenant Scope |
| **Assignments & Homework** | `AssignmentModel`, `AssignmentSubmissionModel` | Server API storage | `AssignmentsRepository` (Server-Authoritative) | `/academic/assignments`, `/academic/assignments/{id}/submissions` | `TeacherAssignmentsScreen` | Teacher / Student Scope |
| **CRM & Leads** | `Lead`, `LeadActivity` | `lead`, `lead_activity` | `CrmRepository` (Server-Authoritative) | `/crm/leads`, `/crm/leads/{id}/stage` | `CrmKanbanBoardScreen` | Tenant + Staff Scope |
| **Cashier Settlement** | `CashierSettlementModel` | `cashier_settlement` | `CashierSettlementRepository` (Server-Authoritative) | `/finance/cashier-settlements` | `CashierSettlementReportScreen` | Branch + Manager Scope |

---

## 2. Canonical Business Flows

### Flow 1: Student Comprehensive Registration & Enrollment
```
1. Front Office / Kiosk / Web Form
   ↓ User inputs student, guardian, course, and schedule details
2. Comprehensive Registration API (/academic/enrollments/wizard or full-registration)
   ↓ Server validates national ID, phone, capacity, and calculates canonical tuition
3. Registration & Contract Persisted
   ↓ Creates digital_enrollment_contract & Invoice
4. Invoice Generation
   ↓ Creates invoice with invoice_items and optional installments
5. Payment Settlement
   ↓ Online gateway settlement or manual cashier receipt
6. Finalized Enrollment
   ↓ Creates enrollment row, allocates student seat, and invalidates student 360 cache
```

### Flow 2: Guardian Registration & Payment
```
1. Guardian authenticated via OTP (/auth/verify-otp)
   ↓ Tenant & Child Access Scope verified (guardian_student_link)
2. Selects Course & Class Group for linked student
   ↓ Server ensures student is not already enrolled or in conflicting schedule
3. Invoice Issued
   ↓ Assigned to child's billing account with guardian as authorized payer
4. Online Payment Initiated
   ↓ Routes through tenant's configured gateway (SizPay / PayPing) via TenantPaymentConfig
5. Payment Callback & Server Confirmation
   ↓ Idempotent verification; settles invoice, creates enrollment, records ledger entry
```

### Flow 3: Teacher Attendance Recording & Confirmation
```
1. Teacher selects Assigned Class & Session (/academic/classes/{id})
   ↓ AccessScope validates teacher assignment to class_group
2. Attendance Marked (Online API or Drift SQLite Offline Outbox)
   ↓ attendance_record entries marked with status (Present, Absent, Excused)
3. Offline Outbox Sync (Rule 11 exception)
   ↓ Sync engine pushes attendance records to server with Idempotency-Key
4. Teacher Session Confirmation (/attendance/sessions/{id}/confirm)
   ↓ teacher_session_confirmation recorded; session marked confirmed
5. Session Finalization (/attendance/sessions/{id}/finalize)
   ↓ Triggers ledger credit deduction (Rule 6) and logs future payroll input
```

### Flow 4: Online Payment & Multi-Tenant Isolation
```
1. Payment Request initiated with invoice_id and Idempotency-Key
   ↓ OnlinePaymentService queries tenant_payment_config using current tenant_id
2. Provider Selected (SizPay or PayPing)
   ↓ Decrypts tenant-specific credentials via PaymentCredentialProtector (AES-256-GCM)
   ↓ No fallback to global system credentials permitted
3. Gateway Token Allocated
   ↓ PaymentTransaction row created with unique transaction token
4. Gateway Redirect & Return
   ↓ User completes payment on provider page; provider calls back to /payments/callback/{token}
5. Authoritative Server Verification
   ↓ Server performs HTTP POST verification to gateway provider using tenant credentials
6. Idempotent Settlement Execution
   ↓ In a database transaction:
     - Mark PaymentTransaction as Completed
     - Record AccountLedgerEntry (Append-Only)
     - Settle Invoice & mark Installment as Paid
     - Activate Enrollment
```

---

## 3. Operational Map (Phase 7)

```
Application (acadora-api, .NET 10, one replica, non-root, JSON logs + CorrelationId/TenantId/UserId scopes)
 ↓
Database (PostgreSQL 16, acadora_app NOBYPASSRLS; RLS forced; schema only via the explicit acadora-migrate step)
 ↓
External providers (per tenant: SizPay / PayPing; Kavenegar SMS/OTP; Firebase FCM optional; tenant webhook receivers)
 ↓
Background jobs (in-process: Outbox 5 s → webhooks with retry ×5 + dead-letter; reminders 5 min; waitlist expiry 5 min)
 ↓
Notifications (NotificationMessage rows → push/SMS adapters; reminders de-duplicated by TemplateKey)
 ↓
Storage (acadora_storage volume → /var/lib/acadora/storage; signed URLs; readiness checks it is writable)
 ↓
Monitoring (/healthz/live build info, /healthz/ready DB + migrations + storage, /healthz/outbox dead-letters)
 ↓
Backup (db/ops/backup.sh: dump + sha256 + PII-free fingerprint + meta)
 ↓
Recovery (db/ops/restore-verify.sh into an isolated DB, fingerprint compare; runbook §7)
```

Deployment model, fail-fast settings and environment separation: `docs/deployment-environments.md`. Procedures:
`docs/operations-runbook.md`. Go-live evidence: `docs/PRODUCTION-READINESS.md`.

`db/schema.sql` is a design document only. It is no longer run by docker `initdb`: it fails on a clean
PostgreSQL 16 and conflicts with the EF migrations, which are the only schema source of truth.

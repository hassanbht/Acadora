# API Endpoint Inventory (Phase 6 Consolidation)

> Audit Date: 2026-09-26 · Post-Phase 6 Consolidation  
> Classification Legend:
> - **ACTIVE**: Live, authoritative production endpoint actively called by Flutter or web client.
> - **REQUIRED**: Domain required or internal operational endpoint (system jobs, health, webhooks).
> - **DEPRECATED**: Functional but scheduled for replacement in future cycles.
> - **RETIRED**: Obsolete endpoint returning `410 Gone` or disabled.
> - **DUPLICATE**: Secondary endpoint mapped to a canonical route; scheduled for decommission.

---

## 1. Authentication & Security Endpoints

| Method | Route | Feature | Permission / Scope | Frontend Usage | Status | Notes |
|---|---|---|---|---|---|---|
| `POST` | `/api/v1/auth/send-otp` | OTP Login | Public / Rate-limited | `OtpLoginScreen` | ACTIVE | Sends SMS verification code |
| `POST` | `/api/v1/auth/verify-otp` | OTP Verification | Public | `OtpLoginScreen` | ACTIVE | Issues JWT access and refresh token |
| `POST` | `/api/v1/auth/token` | Password Login | Public | Login fallback | ACTIVE | Server-authoritative password authentication |
| `POST` | `/api/v1/auth/refresh` | Token Refresh | Public / Refresh Token | Network Interceptor | ACTIVE | Rotates refresh token |
| `POST` | `/api/v1/auth/change-password` | Password Change | Authenticated User | `ChangePasswordScreen` | ACTIVE | Validates old password and sets new password |
| `GET` | `/api/v1/auth/me` | Current Profile | Authenticated User | App Shell | ACTIVE | Returns user, roles, permissions and capabilities |
| `GET` | `/health`, `/healthz/ready` | Health Check | System / Public | Load Balancers | REQUIRED | Reports DB, RLS, and service readiness |

---

## 2. Multi-Tenant Administration & Organization

| Method | Route | Feature | Permission / Scope | Frontend Usage | Status | Notes |
|---|---|---|---|---|---|---|
| `GET` | `/api/v1/admin/tenants/current` | Tenant Details | `academy.settings` / Tenant | App Shell | ACTIVE | Returns organization brand and settings |
| `PUT` | `/api/v1/admin/tenants/current/branding` | Whitelabel Branding | `academy.settings` / Tenant | `AcademyBrandingScreen` | ACTIVE | Persists brand colors and logo |
| `GET` | `/api/v1/admin/branches` | Branches List | `branch.view` / Tenant | `BranchManagementScreen` | ACTIVE | Returns active academy branches |
| `POST` | `/api/v1/admin/branches` | Create Branch | `branch.manage` / Tenant | `BranchManagementScreen` | ACTIVE | Creates new operating branch |
| `GET` | `/api/v1/admin/branches/{id}/rooms` | Rooms List | `branch.view` / Branch | `BranchManagementScreen` | ACTIVE | Returns rooms in branch |
| `POST` | `/api/v1/admin/branches/{id}/rooms` | Add Room | `branch.manage` / Branch | `BranchManagementScreen` | ACTIVE | Adds classroom/studio |
| `GET` | `/api/v1/audit/logs` | Security Audit | `audit.view` / Tenant | Admin Dashboard | ACTIVE | Authoritative audit trail from AuditSaveChangesInterceptor |
| `GET` | `/api/v1/admin/audit-logs` | Legacy Audit | `audit.view` / Tenant | – | DUPLICATE | Canonical is `/api/v1/audit/logs` |

---

## 3. Academic Catalog, Classes & Sessions

| Method | Route | Feature | Permission / Scope | Frontend Usage | Status | Notes |
|---|---|---|---|---|---|---|
| `GET` | `/api/v1/academic/departments` | Departments | Authenticated / Tenant | Catalog | ACTIVE | Academic department hierarchy |
| `GET` | `/api/v1/academic/courses` | Courses | Authenticated / Tenant | Course catalog | ACTIVE | Master educational course list |
| `POST` | `/api/v1/academic/courses` | Create Course | `course.manage` / Tenant | Admin | ACTIVE | Validated by CreateCourseValidator |
| `GET` | `/api/v1/academic/courses/{id}/levels`| Course Levels | Authenticated / Tenant | Registration | ACTIVE | Levels and canonical tuition prices |
| `GET` | `/api/v1/academic/course-offerings` | Course Offerings | Authenticated / Branch | Catalog | ACTIVE | Term/Branch offerings |
| `GET` | `/api/v1/academic/classes` | Classes List | Authenticated / Branch | `TeacherAssignmentsScreen` | ACTIVE | Class groups |
| `POST` | `/api/v1/academic/classes` | Create Class | `class.manage` / Branch | Admin | ACTIVE | Defines class group |
| `GET` | `/api/v1/academic/classes/{id}/patterns` | Schedule Patterns | Authenticated / Class | Schedule viewer | ACTIVE | Weekly schedule recurrence |
| `POST` | `/api/v1/academic/classes/{id}/patterns` | Add Pattern | `class.manage` / Class | Schedule editor | ACTIVE | Adds pattern aggregate |
| `GET` | `/api/v1/academic/sessions` | Class Sessions | Authenticated / Branch | Session Calendar | ACTIVE | Session instances |
| `POST` | `/api/v1/academic/sessions/generate`| Generate Sessions | `class.manage` / Branch | Admin | ACTIVE | Generates sessions excluding holidays |

---

## 4. Attendance & Session Journal

| Method | Route | Feature | Permission / Scope | Frontend Usage | Status | Notes |
|---|---|---|---|---|---|---|
| `GET` | `/api/v1/attendance/sessions/{id}/records` | Session Attendance | Teacher Scope / Session | Attendance sheet | ACTIVE | Returns student attendance records |
| `POST` | `/api/v1/attendance/records` | Mark Attendance | `attendance.mark` / Session | Teacher App / Sync | ACTIVE | Idempotent attendance entry |
| `POST` | `/api/v1/attendance/records/{id}/correct`| Correct Attendance | `attendance.finalize` / Tenant | Admin | ACTIVE | Issues auditable correction document |
| `POST` | `/api/v1/attendance/sessions/{id}/confirm`| Teacher Confirm | `attendance.mark` / Teacher | Teacher App | ACTIVE | Rule 6 gate: teacher verification |
| `POST` | `/api/v1/attendance/sessions/{id}/finalize`| Finalize Session | `attendance.finalize` / Tenant | Admin / Manager | ACTIVE | Deducts session credits; locks session |
| `POST` | `/api/v1/academic/attendance/child-pickup/verify`| Pickup Gate | Kiosk Scope / Tenant | Kiosk App | ACTIVE | Logs and verifies authorized child pickup |

---

## 5. Registration, Enrollment & Students

| Method | Route | Feature | Permission / Scope | Frontend Usage | Status | Notes |
|---|---|---|---|---|---|---|
| `POST` | `/api/v1/academic/enrollments/wizard` | Registration Wizard | Staff Scope / Branch | `ComprehensiveEnrollmentScreen` | ACTIVE | Server-priced registration and contract |
| `POST` | `/api/v1/academic/enrollment-contracts/full-registration` | Full Registration | Staff Scope / Branch | Front Office | ACTIVE | Complete intake with discount, card, contract |
| `POST` | `/api/v1/academic/b2b/bulk-enroll` | B2B Bulk Enroll | Deprecated | None | RETIRED | Returns `410 Gone` (Preserved in Phase 6) |
| `GET` | `/api/v1/academic/enrollments` | Enrollments List | Staff / Student Scope | Student 360 | ACTIVE | Active student enrollments |
| `GET` | `/api/v1/students/{id}` | Student 360 | Staff / Guardian Scope | `StudentProfileScreen` | ACTIVE | Server-backed Student 360 data |
| `GET` | `/api/v1/people/students` | Students Directory | Staff Scope / Branch | Student Omnisearch | ACTIVE | Validated against invalid cache |
| `GET` | `/api/v1/people/teachers` | Teachers Directory | Authenticated / Branch | Staff selectors | ACTIVE | Teacher profiles and assignments |

---

## 6. Financial, Invoices, Installments & Payments

| Method | Route | Feature | Permission / Scope | Frontend Usage | Status | Notes |
|---|---|---|---|---|---|---|
| `GET` | `/api/v1/finance/invoices` | Invoices List | `finance.view` / Tenant | Finance manager | ACTIVE | Invoices with payment statuses |
| `GET` | `/api/v1/finance/invoices/{id}` | Invoice Detail | `finance.view` / Tenant | Invoice details | ACTIVE | Items, installments, and balance |
| `POST` | `/api/v1/finance/invoices` | Create Invoice | `finance.collect` / Tenant | Billing form | ACTIVE | Validated by CreateInvoiceValidator |
| `GET` | `/api/v1/finance/installments` | Installments List | `finance.view` / Tenant | Installment manager | ACTIVE | Due dates and payment states |
| `POST` | `/api/v1/finance/installments/{id}/pay` | Pay Installment | `finance.collect` / Tenant | Cashier / Portal | ACTIVE | Settle installment via cashier |
| `POST` | `/api/v1/parent/installments/{id}/pay` | Parent Pay Installment | Guardian Scope / Tenant | Parent Portal | DUPLICATE | Routes to gateway initiate pipeline |
| `POST` | `/api/v1/finance/cashier-settlements` | Add Settlement | Staff Scope / Branch | `CashierSettlementReportScreen`| ACTIVE | Server-authoritative daily register close |
| `PUT` | `/api/v1/finance/cashier-settlements/{id}/approve` | Approve Settlement | Manager Scope / Branch | `CashierSettlementReportScreen`| ACTIVE | Manager approval of register closing |
| `GET` | `/api/v1/finance/coupons` | Discounts List | `finance.view` / Tenant | `DiscountManagementScreen` | ACTIVE | Authoritative promotional coupons |
| `POST` | `/api/v1/finance/coupons` | Create Coupon | `finance.manage` / Tenant | `DiscountManagementScreen` | ACTIVE | Defines discount rules |
| `PUT` | `/api/v1/finance/coupons/{id}/toggle` | Toggle Coupon | `finance.manage` / Tenant | `DiscountManagementScreen` | ACTIVE | Activates / deactivates promo code |

---

## 7. Multi-Tenant Payment Gateways & Transactions

| Method | Route | Feature | Permission / Scope | Frontend Usage | Status | Notes |
|---|---|---|---|---|---|---|
| `GET` | `/api/v1/admin/payment-gateways/config` | Gateway Config | `finance.manage` / Tenant | Settings | ACTIVE | Tenant-scoped encrypted gateway configs |
| `POST` | `/api/v1/admin/payment-gateways/config` | Save Gateway Config | `finance.manage` / Tenant | Settings | ACTIVE | Encrypts credentials with tenant isolation |
| `POST` | `/api/v1/admin/payment-gateways/test` | Test Gateway | `finance.manage` / Tenant | Settings | ACTIVE | Per-tenant live gateway ping test |
| `POST` | `/api/v1/payments/initiate` | Initiate Payment | Authenticated / Tenant | Checkout | ACTIVE | Idempotent gateway token allocation |
| `GET` | `/api/v1/payments/callback/{token}` | Payment Callback | Public / Provider IP | Gateway Redirect | ACTIVE | Processes provider callback |
| `POST` | `/api/v1/payments/verify` | Server Verify | Public / Client Return | App Resume / Verification | ACTIVE | Resolves per-tenant credentials & settles |

---

## 8. Assignments, CRM, Forms & Requests

| Method | Route | Feature | Permission / Scope | Frontend Usage | Status | Notes |
|---|---|---|---|---|---|---|
| `GET` | `/api/v1/academic/assignments` | Assignments List | Teacher / Student Scope | `TeacherAssignmentsScreen` | ACTIVE | Server-authoritative homework list |
| `POST` | `/api/v1/academic/assignments` | Create Assignment | `assignments.manage` / Class | `CreateEditAssignmentDialog`| ACTIVE | Persists assignment and emits events |
| `PUT` | `/api/v1/academic/assignments/{id}`| Update Assignment | `assignments.manage` / Class | `CreateEditAssignmentDialog`| ACTIVE | Edits existing assignment |
| `DELETE`| `/api/v1/academic/assignments/{id}`| Delete Assignment | `assignments.manage` / Class | `TeacherAssignmentsScreen` | ACTIVE | Deletes homework after server confirm |
| `POST` | `/api/v1/academic/assignments/{id}/submit`| Submit Homework | Student Scope / Assignment | Homework Submission | ACTIVE | Submits student homework file |
| `POST` | `/api/v1/academic/assignments/{id}/submissions/{subId}/grade`| Grade Submission | Teacher Scope / Assignment | Submissions Sheet | ACTIVE | Records score and feedback |
| `GET` | `/api/v1/crm/leads` | Leads Pipeline | `crm.view` / Tenant | `CrmKanbanBoardScreen` | ACTIVE | Sales CRM pipeline |
| `POST` | `/api/v1/crm/leads` | Create Lead | `crm.manage` / Tenant | `QuickCreateLeadDialog` | ACTIVE | New sales inquiry |
| `PUT` | `/api/v1/crm/leads/{id}/stage` | Update Lead Stage | `crm.manage` / Tenant | `CrmKanbanBoardScreen` | ACTIVE | Moves lead across pipeline stages |
| `POST` | `/api/v1/forms/requests/submit` | Submit Request | Authenticated / Tenant | Parent / Student requests | ACTIVE | Leave & makeup requests |
| `GET` | `/api/v1/forms/requests/my-requests` | My Requests | Authenticated / Tenant | Requests list | ACTIVE | User's submitted requests |
| `POST` | `/api/v1/academic/leave-requests/{id}/review` | Review Leave | Staff / Teacher Scope | Review sheet | ACTIVE | Approves or rejects leave requests |

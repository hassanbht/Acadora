# 06 — Database Table Audit

> Audit date: 2026-09-25 · Commit `8315d75` · Read-only. Paths are relative to `src/backend` unless they start with `db/`, `docs/` or `mobile/`. Short names: **Ctx** = `Acadora.Infrastructure/Persistence/AppDbContext.cs`, **Mig** = `Acadora.Infrastructure/Migrations/20260924211851_init.cs`, **P** = `Acadora.Api/Program.cs`.

> **No table in this report is classified as safe to delete.** Orphaned tables back stub endpoints (REFACTOR). Financial, ledger, audit, legal and child-safety tables must never be dropped. Nothing was deleted or altered during this audit.

## How this was checked
- There are 131 `DbSet`s (Ctx:101-244). The EF config also covers 5 more entities that have no DbSet: `WorkflowStep`, `WorkflowActivityLog`, `SmsWalletTransaction` and the owned lists. The init migration creates 119 tables.
- For each table I counted `.DbSetName` references in: P, `Acadora.Api/Endpoints/*`, Infrastructure Services/BackgroundJobs/Adapters/EfSyncStateProvider, `Acadora.Modules.*` and `tests/`. A script mapped each reference to the route of the enclosing `MapX(...)` call.
- Flutter check: I collected the `/api/v1/...` literals in `mobile/acadora_mobile/lib` (159 distinct routes) and matched them against the backend routes (440 endpoints; no duplicate verb+route pairs).
- The backend counts are grep-based. Access through navigation properties is noted where it matters, for example `AccountLedgerEntry` via `BillingAccount.LedgerEntries` and `InvoiceItem` via `Invoice.Items`.
- **Only 18 real foreign keys exist in the whole EF schema** (Mig:2527-3025): account_ledger→billing_account, class_schedule_pattern→class_group, class_session→class_group, course_level→course, course_prerequisite→course, package_addon→course_package, installment→invoice, invoice_item→invoice, lead_activity→lead, whiteboard_recording_archive→online_classroom_session, wallet_transaction→student_wallet, branch→tenant, sms_wallet_transaction→tenant_sms_wallet, workflow_step→workflow_definition, workflow_activity_log→workflow_instance, attendance_record→class_session, teacher_session_confirmation→class_session, room→branch. Every other `*Id` column is a soft Guid reference with no FK. In the table below, "soft:" lists those unenforced references.

Classification legend: **ACTIVE** means it is read or written by live endpoints. **REQ-UNUSED** means it is required by the domain but not currently used. **STUB-API** means an endpoint builds the entity in memory and never persists it, so the table stays empty; this breaks AGENTS rule 11. **ORPHANED** means no code reads or writes the DbSet (only the DbContext, the migration and possibly tests). **DUPLICATE** means it overlaps another table. **VERIFY** means a human needs to check it.

## 1. Table Audit

| # | Table (DbSet → Entity) | Purpose | FK out (enforced) / soft refs | Referenced by | API usage (P refs; sample routes) | Svc/Job | Flutter | Tests | Fin/Hist | Class |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | tenant (Tenants→Tenant) | Tenant root | – | branch FK; every TenantId (soft) | 8 P + 15 in Endpoints/ManagementAndFinanceExtensions; /admin/tenants/current | DbSeeder, TenantDatabaseProvisioner | yes (9 routes) | 7 | – | ACTIVE |
| 2 | branch | Branches | tenant (FK) | room FK; soft from class_group, holiday, course_offering | 10; /admin/branches | seed | yes | 23 | – | ACTIVE |
| 3 | room | Rooms | branch (FK) | soft from class_group, class_session, room_booking | 8; /admin/branches/{id}/rooms | – | yes | 3 | – | ACTIVE |
| 4 | person | Core person (student/guardian/teacher/staff; `PersonType` Person.cs:5) | – | soft *PersonId in ~60 tables | 59; everywhere | – | yes (18) | 53 | PII | ACTIVE |
| 5 | guardian_student_link | Guardian↔student relationship and permissions (Person.cs:99) | soft GuardianPersonId, StudentPersonId | – | 11; finalize notify, cancel notify, people endpoints | – | yes (2) | 3 | – | ACTIVE (no unique index, no FK, see §3) |
| 6 | app_role | RBAC roles; permissions list column (Ctx:346) | – | soft app_user.role_ids (uuid[]) | 11; /auth/me, /auth/register | seed | yes | 7 | – | ACTIVE |
| 7 | app_user | Login; `PersonId` (Person.cs:174) | soft PersonId (no FK, no index) | refresh_token soft | 34 | seed | yes (13) | 8 | – | ACTIVE |
| 8 | audit_log | Audit trail (written by AuditSaveChangesInterceptor:108 via `Set<>`) | – | – | 1; GET /audit/logs | Interceptor | no | 0 | **Audit** | ACTIVE (never delete) |
| 9 | otp_challenge | OTP login | – | – | 2; /auth/send-otp, /auth/verify-otp | – | yes | 1 | security | ACTIVE |
| 10 | refresh_token | Refresh tokens | soft UserId (indexed) | – | 4; /auth/refresh | – | yes | 0 | security | ACTIVE |
| 11 | student_profile | Student details, 1:1 with person (unique TenantId+PersonId, Ctx:403) | soft PersonId | – | 20 | – | yes (7) | 5 | PII | ACTIVE |
| 12 | student_activity_timeline | Student timeline | soft StudentPersonId | – | 6 | – | yes (1) | 0 | Hist | ACTIVE |
| 13 | teacher_profile | Teacher details **plus pay fields** (BaseSalary, PerSessionRate, RevenueShare; TeacherAndStaff.cs:36-39) | soft PersonId | – | 12; /people/teachers, /analytics/teacher-performance | seed | yes (5) | 2 | pay data | ACTIVE; pay fields DUPLICATE of teacher_payroll_contract |
| 14 | staff_profile | Staff details | soft PersonId | – | 4; /people/staff | – | yes | 1 | – | ACTIVE |
| 15 | pickup_authorization | Authorized pickup persons | soft StudentPersonId | – | 2; /people/students/{id}/pickup-guardians | – | no | 0 | child safety | ACTIVE; overlaps guardian_student_link.CanPickup (DUPLICATE concept) |
| 16 | child_pickup_log | Pickup log | soft StudentPersonId | – | 1; POST /academic/attendance/child-pickup/verify (P:10702) | – | no | 0 | **Hist/safety** | ACTIVE (never delete) |
| 17 | custom_field_definition | Custom fields | – | custom_field_value soft | 6 | – | yes (1) | 0 | – | ACTIVE |
| 18 | custom_field_value | Custom field values | soft DefinitionId, EntityId | – | 3 | – | no | 0 | – | ACTIVE |
| 19 | department | Departments | – | soft from course, course_category | 6; /academic/departments | – | no | 0 | – | ACTIVE (not used by client) |
| 20 | course_category | Categories | soft DepartmentId, ParentCategoryId | – | 4 | – | yes | 14 | – | ACTIVE |
| 21 | course | Courses | soft CategoryId, DepartmentId | course_level FK, course_prerequisite FK | 19 | seed | yes | 17 | – | ACTIVE |
| 22 | course_offering | Course×branch×term offering (CourseOffering.cs:9) | soft CourseId, BranchId, AcademicTermId | soft class_group.CourseOfferingId | 9; /academic/course-offerings | – | **no** | 1 | pricing | ACTIVE (server only); DUPLICATE-ish with class_group/course_level pricing |
| 23 | term | Academic term | – | soft course_offering | 4 | – | yes | 0 | – | ACTIVE |
| 24 | holiday | Holidays | soft BranchId | – | 4; used by generate-sessions | – | yes | 1 | – | ACTIVE |
| 25 | course_level | Level plus **Tuition** | course (FK) | soft class_group.CourseLevelId, course_package | 20 | – | yes | 16 | pricing | ACTIVE |
| 26 | course_prerequisite | Prerequisites | course (FK) | – | 0 (reachable only via `Course.AddPrerequisite` AcademicCatalog.cs:408; no endpoint calls it) | – | no | 0 | – | ORPHANED / REQ-UNUSED |
| 27 | course_package | Session packages | soft CourseLevelId | package_addon FK | 3; /academic/packages, /packages/{id}/purchase | – | no | 0 | pricing | ACTIVE (server only) |
| 28 | package_addon | Package add-ons | course_package (FK) | – | 0 (reachable via `CoursePackage.AddAddon`; `AddPackageAddonDto` is unused) | – | no | 0 | pricing | ORPHANED |
| 29 | teacher_course_qualification | Teacher↔course qualification | soft TeacherPersonId, CourseId | – | 0 (`AssignTeacherQualificationDto` unused) | – | no | domain test only | – | ORPHANED / REQ-UNUSED |
| 30 | class_group | Class (single TeacherPersonId plus AssistantTeacherPersonId) | soft BranchId, CourseLevelId, CourseOfferingId, TeacherPersonId, RoomId | class_session FK, class_schedule_pattern FK | 33 + 3 | – | yes (12) | 26 | – | ACTIVE |
| 31 | class_schedule_pattern | Weekly pattern | class_group (FK) | – | 0 direct; written via `ClassGroup.AddSchedulePattern` (POST /classes/{id}/patterns, Ctx:626-629) | – | no | 1 | – | ACTIVE via aggregate |
| 32 | class_session | Session instance | class_group (FK); soft TeacherPersonId, SubstituteTeacherPersonId, RoomId | attendance_record FK, teacher_session_confirmation FK | 26 | ScheduledReminderEngine:35, EfSyncStateProvider | yes (7) | 21 | Hist (payroll source) | ACTIVE |
| 33 | attendance_record | Attendance | class_session (FK); soft StudentPersonId | attendance_correction soft | 17 | – | yes (4) | 8 | **Hist** | ACTIVE (index is not unique, Ctx:658) |
| 34 | attendance_correction | Correction documents | soft AttendanceRecordId | – | 1; /attendance/records/{id}/correct | – | no | 1 | **Audit** | ACTIVE |
| 35 | teacher_session_confirmation | Teacher confirm gate (rule 6/12) | class_session (FK) | – | 6; /attendance/sessions/{id}/confirm, finalize, payroll | – | yes (2) | 2 | payroll gate | ACTIVE |
| 36 | placement_test | Placement test | soft StudentPersonId, CourseId, RecommendedCourseLevelId | – | 3; /enrollments/placements/{id}/complete, cancel | – | no | 0 | fee | ACTIVE (server only); DUPLICATE with OnlinePlacementQuiz (no table) |
| 37 | enrollment | Enrollment | soft StudentPersonId, ClassGroupId, CoursePackageId | soft class_transfer | 32 | ScheduledReminder | yes (10) | 9 | **Fin** | ACTIVE (no unique (class, student)) |
| 38 | class_transfer | Transfer history | soft EnrollmentId, class groups | – | 0 (`TransferClassDto` unused) | – | no | domain test | Fin (TuitionDifference) | ORPHANED / REQ-UNUSED |
| 39 | makeup_session_request | Makeup requests | soft StudentPersonId | – | 4; /academic/makeup/requests | – | **no** (Flutter calls non-existent /requests/makeups) | 1 | – | ACTIVE (server) |
| 40 | safety_alert | Child safety alerts | soft StudentPersonId | – | 4 | – | yes (4) | 0 | **safety** | ACTIVE |
| 41 | **"TeacherLeaveRequests"** (PascalCase table, Mig:2281) | Teacher leave | soft teacher | – | 5; /academic/leave-requests | – | yes (3) | 0 | payroll input | ACTIVE; **no EF config at all → no query filter** (tenant scoped manually, P:3943) |
| 42 | billing_account | Payer account plus Balance | soft OwnerPersonId | account_ledger FK | 9 | – | yes (2) | 11 | **Fin** | ACTIVE |
| 43 | account_ledger | Append-only money ledger | billing_account (FK) | – | 0 direct; written via `BillingAccount.RecordTransaction` (Ctx:754-760); read in P:9745 builds an **empty list** | – | no | 3 | **Fin ledger** | ACTIVE via aggregate / VERIFY (integrity endpoint is fake) |
| 44 | session_credit_ledger | Session credit ledger | soft StudentId, ClassGroupId, SessionId | – | 3; finalize P:5200 (−1), correction P:5327/5341 (±1) | ScheduledReminderEngine:134 | no | 4 | **Fin ledger** | ACTIVE, **but no +N entry is ever written** (package purchase does not credit); no soft-delete column, no unique key per (session, student) |
| 45 | invoice | Invoices | soft StudentPersonId | invoice_item FK, installment FK | 29 + 1 | 2 | yes (7) | 4 | **Fin** | ACTIVE |
| 46 | invoice_item | Invoice lines | invoice (FK) | – | via `Invoice.AddItem` (Ctx:797-800) | – | via invoice | 0 | **Fin** | ACTIVE via aggregate |
| 47 | installment | Installments | invoice (FK) | – | 9 | 1 | yes | 1 | **Fin** | ACTIVE (duplicate config drops soft-delete filter, Ctx:1280-1288) |
| 48 | coupon | Coupons | – | – | 1 + 7 (Endpoints) | – | yes (5) | 2 | Fin | ACTIVE |
| 49 | payment_transaction | Gateway payments | soft InvoiceId; unique (TenantId, IdempotencyKey) | – | 4; /finance/payments/initiate, /invoices/{id}/payments | – | yes | 1 | **Fin** | ACTIVE |
| 50 | idempotency_record | Idempotency store | – | – | 7 | – | yes | 1 | – | ACTIVE |
| 51 | sync_command_log | Offline command dedupe | – | – | 2; POST /sync/commands | – | yes | 1 | Hist | ACTIVE |
| 52 | sync_change_feed | Delta sync feed | – | – | 3 | – | yes | 0 | Hist | ACTIVE |
| 53 | student_wallet | Student wallet | soft StudentPersonId | wallet_transaction FK | 3; /wallet/refund, /cheques/sayad/{id}/status | – | **no** (Flutter `wallet` constant unused and its route doesn't exist) | 1 | **Fin** | ACTIVE (server); **no query filter** (Ctx:999-1006) |
| 54 | wallet_transaction | Wallet ledger | student_wallet (FK) | – | via `StudentWallet.TopUp/...` | – | no | 1 | **Fin ledger** | ACTIVE via aggregate; no query filter |
| 55 | sayad_cheque | Cheques | – | – | 3 | – | no | 1 | **Fin** | ACTIVE (server) |
| 56 | teacher_payroll_contract | Teacher pay contract | soft TeacherPersonId | – | 5 | – | yes (4) | 1 | **Fin** | ACTIVE (see §6) |
| 57 | teacher_payroll_period | Payroll period | – | – | 4 | – | yes | 1 | **Fin** | ACTIVE |
| 58 | teacher_payslip | Payslip | soft TeacherPersonId, PayrollPeriodId, ContractId | – | 9; also fake-data insert P:11482-11505 | – | yes (4) | 2 | **Fin** | ACTIVE; data-integrity risk |
| 59 | expense | Expenses | – | – | 7 | – | yes (3) | 2 | **Fin** | ACTIVE |
| 60 | manual_payment_receipt | Manual receipts | soft InvoiceId | – | 2; /finance/payments/receipts | – | no | 1 | **Fin** | ACTIVE (server) |
| 61 | refund_record | Refunds | soft InvoiceId | – | 1; POST /finance/refunds (P:6420) | – | no | 1 | **Fin** | ACTIVE (write only) |
| 62 | form_template | Form templates | – | – | 2 | – | no | 1 | – | ACTIVE (server) |
| 63 | form_submission | Form submissions | soft FormTemplateId | document_signature soft | 2 | – | no | 0 | Hist | ACTIVE; **no query filter** (Ctx:917-923) |
| 64 | workflow_definition (+workflow_step) | Workflow | – | step FK | 2 | – | no | 0 | – | ACTIVE (server) |
| 65 | workflow_instance (+workflow_activity_log) | Workflow runs | – | log FK | 3 | – | no | 2 | Hist | ACTIVE (server) |
| 66 | automation_rule | Automation | – | – | 2 | – | no | 1 | – | ACTIVE (server) |
| 67 | automation_execution_log | Automation log | soft RuleId | – | 1 | – | no | 1 | Hist | ACTIVE; no filter |
| 68 | lead | CRM leads | – | lead_activity FK | 10 | – | yes (4) | 4 | – | ACTIVE |
| 69 | lead_activity | Lead activity | lead (FK) | – | via `Lead.AddActivity` | – | ? | 0 | Hist | ACTIVE via aggregate / VERIFY |
| 70 | referral_code | Referrals | soft OwnerPersonId | – | 5; /crm/referral/* | – | no | 0 | – | ACTIVE (server) |
| 71 | corporate_contract | B2B contract (EmployerSharePercentage numeric) | soft OrganizationId | – | 2 | – | yes (2) | 2 | Fin | ACTIVE (duplicate config, Ctx:1021 & 1488) |
| 72 | certificate | Certificates | soft StudentPersonId | – | 5 | – | yes (3) | 2 | Hist | ACTIVE (duplicate config, Ctx:1030 & 1369) |
| 73 | academy_event | Events/workshops (TicketPrice) | – | event_registration soft | 10 | – | yes (3) | 0 | Fin | ACTIVE |
| 74 | event_registration | Event registrations | soft EventId | – | 2 | – | no | 0 | Fin | ACTIVE (server) |
| 75 | student_assessment | Assessments (Score double) | soft | – | **0**; P:7762 creates it **and does not persist**, P:7798 returns hard-coded samples | – | no | domain test | Hist | STUB-API / ORPHANED |
| 76 | progress_report_card | Report cards (double percentages) | soft | – | 5 (Endpoints); /academic/evaluations | – | yes (2) | 0 | Hist | ACTIVE |
| 77 | course_waitlist | Waitlist | soft | – | 5; /waitlist/join, promote-next | – | no | 0 | – | ACTIVE (server); overlaps Enrollment.WaitlistPosition (DUPLICATE) |
| 78 | digital_enrollment_contract | Signed enrollment contract | soft StudentId | – | 13 | – | yes (4) | 0 | **Legal/Hist** | ACTIVE |
| 79 | document_signature | Form signatures | soft | – | 1; /forms/submissions/{id}/sign | – | no | 1 | Legal | ACTIVE |
| 80 | reward_store_item | Reward store | – | – | 1 | – | yes | 2 | – | ACTIVE (read only) |
| 81 | badge_award | Badges | – (the `StudentGamificationProfile.Badges` relationship is **Ignored**, Ctx:1141) | – | 0 | – | no | 0 | – | ORPHANED (badges are never persisted) |
| 82 | student_gamification_profile | Points | soft | – | 3 | – | yes (1) | 1 | – | ACTIVE |
| 83 | online_classroom_session | Online class | – | whiteboard FK | 0; P:9902/9922 create in memory only | – | no | domain test | – | STUB-API / ORPHANED |
| 84 | whiteboard_recording_archive | Recordings | online_classroom_session (FK) | – | 0 | – | no | 0 | – | STUB-API / ORPHANED |
| 85 | teacher_private_feedback | Teacher feedback | soft | – | 3 | – | no | 1 | – | ACTIVE (server) |
| 86 | course_nps_survey | NPS | soft | – | 3; /feedback/nps, /marketing/nps | – | no | 1 | – | ACTIVE (server); DUPLICATE with general_feedback / schema nps_response |
| 87 | general_feedback | General feedback | soft | – | 2 | – | no | 0 | – | ACTIVE (server) |
| 88 | renewal_offer | Renewal offers (SpecialPrice) | soft TargetClassGroupId | – | 3 | – | no | 0 | Fin | ACTIVE (server) |
| 89 | homework_assignment | Homework | soft ClassGroupId | – | 2 + 8 | – | yes (2) | 1 | – | ACTIVE |
| 90 | homework_submission | Submissions | soft | – | 2 + 3 | – | yes (3) | 0 | Hist | ACTIVE |
| 91 | announcement | Announcements | – | – | 2 | – | no | 0 | – | ACTIVE (server) |
| 92 | announcement_read_log | Read receipts | soft | – | 1 | – | no | 0 | Hist | ACTIVE (server) |
| 93 | room_booking | Room bookings | soft RoomId | – | 2 | – | no | 0 | – | ACTIVE (server) |
| 94 | exhibition_artwork | Gallery artwork | soft | – | 6 | – | **no** (Flutter calls non-existent /portfolio/students/{id}/artworks) | 2 | media consent | ACTIVE (server) |
| 95 | sms_campaign | SMS campaigns (TotalCost) | – | – | 1 (write only, P:11308) | – | no | 0 | Fin | ACTIVE (write only) |
| 96 | notification_message | Notification log (Cost) | soft RecipientPersonId | – | 6 | 7 (ScheduledReminder etc.) | no | 7 | Hist | ACTIVE |
| 97 | notification_template | Templates | – | – | 2 | – | no | 0 | – | ACTIVE (server) |
| 98 | tenant_sms_wallet (+sms_wallet_transaction) | SMS credit wallet | – | txn FK | 4 | – | no | 1 | **Fin** | ACTIVE; **no query filter** (Ctx:1454) |
| 99 | **"UserDeviceTokens"** (PascalCase table, Mig:2399; no config) | Push tokens | soft UserId | – | 5; /notifications/device-token, broadcast | – | yes (2) | 0 | – | ACTIVE; **no EF config → no query filter; table name breaks snake_case** |
| 100 | student_self_service_request | B2C requests | soft | – | 7 | – | yes (6) | 0 | – | ACTIVE |
| 101 | corporate_organization | B2B org | – | – | 2 | – | yes | 2 | – | ACTIVE |
| 102 | corporate_employee | B2B employee | soft OrganizationId | – | 2 | – | yes | 1 | – | ACTIVE |
| 103 | campaign_landing_page | Landing pages | – | – | 3 | – | no | 1 | – | ACTIVE (server) |
| 104 | landing_lead_conversion | Landing leads | soft LandingPageId | – | 2 | – | no | 1 | – | ACTIVE (server) |
| 105 | loyalty_point_ledger_entry | Loyalty ledger | soft StudentPersonId | – | 1 (read only, P:11032) | – | no | 2 | ledger | ACTIVE (read) / VERIFY (writer?) |
| 106 | webauthn_credential | Passkeys | soft UserId | – | 0; P:9957 creates in memory only | – | no | 0 | security | STUB-API / ORPHANED |
| 107 | kiosk_device | Kiosks | – | – | 2 | – | no | 0 | – | ACTIVE (server) |
| 108 | student_access_event | Gate scans | soft StudentId | – | 1 (write) | – | no | 0 | Hist | ACTIVE |
| 109 | user_access_event | User scans | soft UserId | – | 2 | – | yes (1) | 0 | Hist | ACTIVE |
| 110 | staff_time_log | Staff clock in/out | soft StaffPersonId | – | 2 | – | no | 0 | payroll input | ACTIVE (server) |
| 111 | nfc_card_binding | NFC cards | soft PersonId | – | 0; P:9497 creates in memory, P:9521 scans against a **hard-coded** card | – | no | domain test | security | STUB-API / ORPHANED |
| 112 | equipment_asset | Equipment | – | soft equipment_loan_record | 0; P:9640 creates in memory only | – | no (Flutter /api/v1/equipment has no backend route) | domain test | Fin (fine) | STUB-API / ORPHANED |
| 113 | equipment_loan_record | Loans (DepositAmount) | soft AssetId → **asset never persisted** | – | 3; /equipment/loans/checkout, active, return (P:12646-12699) plus stub /api/v1/assets/loans (P:9664) | – | no | 0 | **Fin** | ACTIVE, but references phantom assets; DUPLICATE routes (assets/loans vs equipment/loans) |
| 114 | person_document | Person documents | soft PersonId | – | 0; P:8835/8857 create in memory only | – | no | 0 | PII | STUB-API / ORPHANED |
| 115 | pki_signed_token | PKI signatures | soft DocumentId | – | 0; P:9544 in memory only | – | no | 0 | Legal | STUB-API / ORPHANED |
| 116 | webhook_subscription | Webhooks | – | – | 2 | WebhookDispatcherEngine | no | 21 | – | ACTIVE |
| 117 | invoice_sequence_counter | Invoice numbering (PK TenantId, rowversion) | – | – | 3 | – | via invoices | 0 | **Fin** | ACTIVE (excluded from RLS, P:13285) |
| 118 | outbox_message | Outbox | – | – | 2; /healthz/outbox; written in `SaveChangesAsync` (Ctx:1520) | OutboxProcessorBackgroundService | no | 7 | Hist | ACTIVE (VERIFY: RLS applies because it has TenantId — processor has no tenant context, see §2) |

(Tables written only through an aggregate, such as `workflow_step`, `sms_wallet_transaction` and `workflow_activity_log`, are folded into their parent rows above.)

**Domain entities with no DbSet or table** (Modules/*/Domain). An API that uses these can only hold them in memory, which breaks rule 11: `AbandonedRegistrationLead` (P uses it), `BranchTransferRequest` (P), `InAppChatMessage` (P, messaging), `MultiCurrencyLedgerEntry` (P), `OnlinePlacementQuiz`/`OnlinePlacementQuestion`, `TenantBrandingConfig` (P), `TenantPaymentConfig` (P — **payment gateway config is not persisted**), `TeacherPayslipLineItem` (Ignored, Ctx:1076), `TeacherMonthlyPayslip`. These have no references outside their own files: `InterBranchSettlement`, `PrivateSessionLocation`, `PwaPushSubscription`, `RegistrationApplication`, `RegistrationFieldDefinition`.


Additional STUB-API endpoints for entities with no table: `TenantPaymentConfig` P:5906 (payment gateway API key "configured" and then discarded), `AbandonedRegistrationLead` P:9215, `OnlinePlacementQuiz` P:9267/9283, `TenantBrandingConfig` P:9350, `BranchTransferRequest` P:9376, `MultiCurrencyLedgerEntry` P:9590 (a financial entry that is never persisted), `InAppChatMessage` P:9774 (the messaging "send" is not stored).

Flutter calls to routes that **do not exist** on the backend: `ApiEndpoints.sessionAttendance` → `/api/v1/academic/sessions/{id}/attendance` and `confirmSession` → `/academic/sessions/{id}/confirm`, both used by `features/attendance/data/attendance_repository.dart:165,205`. The backend routes are `/api/v1/academic/attendance/sessions/{id}/mark|confirm` (P:4928, 5133). The same applies to `/api/v1/equipment[/{id}]` (equipment_repository.dart:145-284; the backend has `/api/v1/equipment/loans/*` and `/api/v1/assets/*`), `/api/v1/gamification/profile` (gamification_repository.dart:83) and `/api/v1/portfolio/students/{id}/artworks` (portfolio_repository.dart:80). The attendance repository treats a 404 as "offline" and keeps the command in the outbox. Its `commandId` is the string `'att-<millis>'` (attendance_repository.dart:155), while the backend `SyncCommandEnvelopeDto.CommandId` is a `Guid` (Acadora.Modules.Core/Validation/SyncValidators.cs:11). Result: **attendance recorded from the teacher app may never reach attendance_record** (VERIFY end-to-end; high severity).

## 2. Schema vs EF drift

**Source of truth.** In practice it is the EF model plus the init migration. `P:13266` runs `Migrate()` in every non-test environment and then applies RLS from P:13277-13300. `db/schema.sql` is the *design* schema: it follows the documented conventions but has drifted a long way from the code.

- **Table sets (the migration has 119 tables, schema.sql has 67):**
  - Present in both (33): academy_event, account_ledger, app_user, attendance_correction, attendance_record, audit_log, automation_rule, billing_account, branch, certificate, class_group, course, course_level, enrollment, event_registration, expense, holiday, installment, invoice, invoice_item, lead, lead_activity, notification_template, outbox_message, person, pickup_authorization, referral_code, room, safety_alert, session_credit_ledger, sync_command_log, teacher_session_confirmation, tenant, term.
  - **Only in schema.sql (34), with no EF entity:** family, student, teacher, staff, role, user_role, user_person_link, session, session_journal, payment, payment_callback_log, tenant_payment_config, teacher_payout_period, teacher_payout_line, makeup_credit, medical_info, message, notification_segment, nps_response, course_feedback, document, stored_file, student_work, work_file, workstation, seat_assignment, product, expense_category, loyalty_point_ledger, access_event, registration_application, registration_field_definition, registration_field_value.
  - **Only in EF (86):** every other table in §1.
  - Same concept under different names: session↔class_session; student/teacher/staff↔*_profile; payment↔payment_transaction; role/user_role↔app_role + app_user.role_ids (uuid[]); teacher_payout_period/line↔teacher_payroll_period/teacher_payslip (no line table in EF); loyalty_point_ledger↔loyalty_point_ledger_entry; access_event↔student_access_event/user_access_event; nps_response↔course_nps_survey; medical_info↔StudentProfile.Allergies/SpecialNeeds (not encrypted).
- **Column naming.** EF emits **PascalCase quoted columns** (`"TenantId"`, `"CreatedAtUtc"`), and two tables are PascalCase too (`"TeacherLeaveRequests"`, `"UserDeviceTokens"`). This breaks the snake_case SQL rule. `db/indexes.sql` uses snake_case columns (`created_at_utc`, `deleted_at_utc`, `person_type`, `course_level_id`) and a `payment` table, so it **cannot run against the EF database** (db/indexes.sql:7-74). The RLS block had to be rewritten for `"TenantId"` for the same reason (BUILD-CHECKLIST P0-016).
- **Docker conflict (VERIFY).** docker-compose.yml:17 mounts db/schema.sql into `docker-entrypoint-initdb.d`. On a fresh volume the snake_case `tenant`, `person`, `invoice`... tables are created first, and then `Migrate()` runs `CreateTable("tenant")`. That should fail with "relation already exists". The two schemas cannot coexist in one database.
- **RLS.**
  - schema.sql:775-789 enables RLS and FORCE plus a policy on every table with `tenant_id`. EF does the same at startup on every table with `"TenantId"` except `invoice_sequence_counter` and `tenant` (P:13280-13295). These policies are raw SQL at startup and are not versioned in migrations.
  - It is effectively bypassed: the compose role `acadora_admin` is a superuser with BYPASSRLS (documented open gap in BUILD-CHECKLIST P0-016).
  - Tables with no TenantId, and therefore no RLS: `tenant`, `otp_challenge`, `refresh_token` (by design).
  - `outbox_message` has TenantId and gets FORCE RLS, but `OutboxProcessorBackgroundService` runs with no `app.tenant_id`, so it will see 0 rows once a non-bypass role is used (VERIFY).
  - `SET app.tenant_id` is session-level (not `SET LOCAL`) and is cached per pooled connection (PostgresTenantCommandInterceptor.cs:30-57). With an empty tenant context it returns early without a RESET, so a pooled connection can keep the previous tenant (VERIFY; high severity once RLS is really enforced).
- **EF query filters.** Every filter has the form `_tenantContext.TenantId == Guid.Empty || x.TenantId == ...` (e.g. Ctx:299), so **an empty or anonymous tenant context sees every tenant's rows**. Tables with **no query filter at all**: student_wallet, wallet_transaction (Ctx:999-1018), tenant_sms_wallet, sms_wallet_transaction (Ctx:1454-1472), form_submission (Ctx:917), automation_execution_log, lead_activity, workflow_step, workflow_activity_log, outbox_message, "TeacherLeaveRequests" and "UserDeviceTokens" (not configured at all; only some endpoints add manual `TenantId ==` checks).
- **Duplicate `modelBuilder.Entity<>` blocks** (the later block overrides): CoursePackage Ctx:583/1263, PackageAddon 594/1273, **Installment 807/1280 (the second filter drops `DeletedAtUtc == null`, so soft-deleted installments reappear)**, CorporateContract 1021/1488, Certificate 1030/1369, TeacherPayslip 1067/1426.
- **Money (rule 2).**
  - EF stores `Money` as **`bigint`** (Ctx:74-77, 265; 61 bigint columns in Mig). schema.sql and AGENTS mandate `numeric(18,0)`. bigint is integral, so there is no float error, but it does not conform: schema drift plus a documentation mismatch.
  - Non-Money decimals: `numeric` without precision for percentages (teacher_profile.RevenueSharePercentage, teacher_payroll_contract.RevenueSharePercentage, corporate_contract share %, renewal_offer.DiscountPercentage, referral_code.NewStudentDiscountPercentage, placement_test.Score). **`coupon.Value` numeric** holds both percent and fixed-amount discounts, so a fixed rial amount is stored outside Money (VERIFY).
  - `double precision` only on scores (student_assessment.Score/MaxScore, progress_report_card percentages), which is acceptable. There is no float money.
- **Time (rule 3).** All 459 datetime columns are `timestamp with time zone` ✓. However, entities stamp `DateTime.UtcNow` directly: Entity.cs:19, Person.cs:153, all of TeacherPayrollEntities.cs, and payroll endpoints P:11528/11546. This bypasses `IClock`. It is not `DateTime.Now`, but it breaks the injection rule.
- **Soft delete (rule 4).** `Entity<>` gives every entity `DeletedAtUtc` (Entity.cs:21). The DeletedAt filter is missing on custom_field_value, idempotency_record, sync_*, announcement_read_log, access and time logs, wallets, and installment (via the duplicate config). `SessionCreditLedgerEntry`, `OutboxMessage`, `IdempotencyRecord`, `SyncCommandLogEntry` and `SyncChangeFeedEntry` are plain classes with no deleted_at column, which is correct for append-only ledgers. The schema.sql `session` table has no deleted_at column.
- **Missing FKs** (all soft Guid references). The most important: enrollment→person/class_group; invoice→person; payment_transaction→invoice; attendance_record→person; guardian_student_link→person×2; app_user→person; *_profile→person; class_group→course_level/branch/room/teacher; teacher_payslip→period/contract; session_credit_ledger→class_session; equipment_loan_record→equipment_asset; refund_record/manual_payment_receipt→invoice.
- **Missing indexes and constraints:**
  - guardian_student_link has **no index at all** and no unique (Guardian, Student) (Ctx:327-332).
  - app_user.PersonId has no index, although `/my-payslips` looks it up (P:11577).
  - teacher_payroll_contract has no (TenantId, TeacherPersonId) index.
  - teacher_payslip has no unique (TenantId, TeacherPersonId, PayrollPeriodId), so duplicate payslips are possible.
  - teacher_payroll_period has no unique (TenantId, JalaliYear, JalaliMonth).
  - attendance_record (session, student) is not unique (Ctx:658).
  - enrollment (class, student) is not unique (Ctx:696).
  - session_credit_ledger has no unique (SessionId, StudentId), so a double debit is possible.
  - teacher_session_confirmation.ClassSessionId is not unique.
  - No TenantId-leading index on: document_signature, homework_*, announcement*, room_booking, exhibition_artwork, reward_store_item, referral_code, webauthn_credential, kiosk_device, nfc_card_binding, equipment_*, person_document, pki_signed_token, webhook_subscription, course_waitlist, renewal_offer, feedback tables, academy_event, event_registration, student_assessment, progress_report_card, badge_award, teacher_payroll_*.
- **Squashed migrations: reversibility and rollback.** Git shows the previous init `20260924203810` was deleted and regenerated as `20260924211851_init` (commit 8315d75). BUILD-CHECKLIST still cites incremental migrations that no longer exist: `FixBillingAccountLedgerEntriesFieldMapping`, `AddCourseCapacity` ("Down = DropColumn"), `AddMarketingAndLoyaltyEntities`. Consequences:
  1. Any database migrated under the old history has `__EFMigrationsHistory` rows for ids that no longer exist. `Migrate()` will try to run `init` again and fail on existing tables, so a manual baseline is required: insert the new id, or drop and recreate.
  2. The per-change `Down` methods are gone. The only rollback is `init.Down` (Mig:3635), which **drops every table, including financial and audit data**. There is no non-destructive rollback, which breaks the SQL rule "reversible or documented rollback".
  3. RLS and the role are not in migrations.
  - Recommendation: never squash once any environment holds real data, document the baseline procedure, and move RLS into a migration.

## 3. Relationship findings

- **Student ↔ Guardian** = `GuardianStudentLink` (Person.cs:99-169).
  - Fields: `Relationship` (free-text, default "Parent"), `IsPrimaryContact`, `CanPickup`, `HasFinancialAccess` (≈CanPay), `HasEducationalAccess` (≈CanViewAttendance + grades, combined), `IsEmergencyContact`, `CanConsentMedia`, `PriorityOrder`, `Notes`.
  - **Missing:** an `IsActive`/revoked flag (only soft delete), an enum for relationship type, a split of attendance vs grades vs messaging permissions, a custody or restriction flag, FKs, a unique constraint and indexes.
  - **Every permission defaults to true** (Person.cs:104-109, Create defaults at :118-123), so a new link grants payment and pickup rights by default. That is a child-safety risk.
  - Pickup is duplicated in `pickup_authorization` (separate people plus phone) and `GuardianStudentLink.CanPickup`, and there is no single source.
  - **There is no Family/household entity** in EF: schema.sql `family` and `billing_account.owner_type=Family` were not implemented, and billing_account uses `OwnerPersonId`. Sibling billing has no home.
- **AppUser ↔ Person.** One `AppUser.PersonId` (Person.cs:174), with no FK and no index.
  - A login maps to one Person. A guardian reaches children via links where GuardianPersonId = PersonId, and a teacher via ClassGroup.TeacherPersonId = PersonId.
  - `PersonType` is a single enum (Person.cs:5-11), so a teacher who is also a parent cannot be modelled cleanly.
  - schema.sql's `user_person_link` (user↔many persons with a relation and capabilities) was not implemented.
  - `payslip.ApprovedByStaffPersonId` is filled with `tenant.UserId` (P:11528), which mixes user ids and person ids.
- **Teacher ↔ Class.**
  - `ClassGroup.TeacherPersonId` (required) plus one `AssistantTeacherPersonId` (AcademicCatalog.cs:724-725). There is no co-teacher table and no per-teacher pay split.
  - Sessions carry `TeacherPersonId` plus `SubstituteTeacherPersonId` (Attendance.cs:34-35).
  - `TeacherCourseQualification` is orphaned, so assignments are not validated.
  - Teachers are referenced by PersonId (not TeacherProfile.Id) and there is no FK.
- **Class → Session → Enrollment → Attendance.**
  - class_group 1-N class_session (FK) 1-N attendance_record (FK).
  - enrollment→class_group/person is soft.
  - **Attendance is not linked to an enrollment**, so nothing prevents attendance for non-enrolled students.
  - session_credit_ledger references student+class+session but not the enrollment or package.
  - Price has three sources: CourseLevel.Tuition, CourseOffering.BasePrice and CoursePackage.Price (payroll uses CourseLevel.Tuition/SessionsCount, P:6531-6533).
- **Flagged defects:**
  - (a) **Session credits are never granted**: the only ledger writes are −1 on finalize (P:5200) and ±1 on correction (P:5327/5341), with no +N on enrollment or package purchase.
  - (b) Payroll pays `session.TeacherPersonId` and ignores `SubstituteTeacherPersonId` (P:6519).
  - (c) equipment_loan_record references assets that are never saved.
  - (d) Payslip line items are Ignored (Ctx:1076), so payslips are not linked to sessions.
  - (e) `StudentGamificationProfile.Badges` (Ctx:1141) and `AcademyEvent.Registrations` (Ctx:1086) are Ignored.
- **Finalization (rule 6).** The finalize endpoint (P:5166-5210) requires a `TeacherSessionConfirmation`, debits credits inline and raises `SessionFinalizedDomainEvent` (Attendance.cs:221) into the outbox. The debit does not come from that event, and nothing consumes it for payroll. That is acceptable within one transaction, but there is no payroll accrual on finalize.

## 4. Counts

- **DbSets/tables audited:** 131 DbSets (118 table rows above; aggregate child tables folded in). 119 tables in the migration, 67 in schema.sql.
- **Potentially obsolete tables:** **13** orphaned DbSets (CoursePrerequisites, PackageAddons, TeacherCourseQualifications, ClassTransfers, StudentAssessments, BadgeAwards, OnlineClassroomSessions, WhiteboardRecordings, WebAuthnCredentials, NfcCardBindings, EquipmentAssets, PersonDocuments, PkiSignedDocumentTokens). Plus **34** schema.sql-only design tables that no code uses. **None is marked safe to delete**: the orphaned ones are feature tables whose endpoints are stubs (REFACTOR), and 0 have proof of being unneeded by the domain.
- **Duplicate entity clusters:** **15** (table §4). The major ones: payroll (4 calculators, 2 enums, 2 contract stores), payments and ledgers (7 ledgers), guardian/pickup, placement, equipment, waitlist, price sources (3).
- **Tables requiring verification:** **14**: account_ledger (integrity endpoint fake), lead_activity, loyalty_point_ledger_entry (no writer found), outbox_message (RLS vs processor), "UserDeviceTokens" and "TeacherLeaveRequests" (no config or filter), equipment_loan_record (phantom assets), teacher_payslip (fake rows), session_credit_ledger (no credit grants), installment (filter regression), coupon (numeric money), student_wallet/tenant_sms_wallet (no filter), attendance_record (client route mismatch).
- **Entities with no DbSet:** 18 (8 used by stub endpoints).
- **Stub endpoints** not persisting (rule 11): ~20, plus 2 fake-data payroll endpoints.
- **Enforced FKs:** 18 FKs across 454 uuid columns in the migration (most are PKs, TenantId or soft references).

## 5. Database findings (consolidated, with severity)

These are counted in the executive summary alongside `03-authorization-audit.md` and `05-registration-audit.md`.

| ID | Severity | Finding | Evidence |
|---|---|---|---|
| DB-H1 | HIGH | **Session credits are never granted** — only −1 on finalize and ±1 on correction; no +N on enrollment/package purchase, so credit balances are meaningless | P:5200, 5327, 5341; §3 (a) |
| DB-H2 | HIGH | **Tables with no tenant query filter** (student_wallet, wallet_transaction, tenant_sms_wallet, sms_wallet_transaction, form_submission, automation_execution_log, lead_activity, workflow_step/activity_log, outbox_message, `"TeacherLeaveRequests"`, `"UserDeviceTokens"`) — combined with RLS bypass (superuser role) these are cross-tenant readable by id/filter | Ctx:917, 999-1018, 1454-1472; §2 |
| DB-M1 | MEDIUM | **Squashed migration** — only rollback is `init.Down` (drops all tables incl. financial/audit); databases created under the deleted history need a manual baseline; RLS and DB role not versioned in migrations | Mig:3635; git `8315d75`; §2 |
| DB-M2 | MEDIUM | **Only 18 enforced FKs**; missing unique indexes: guardian link (Guardian, Student), enrollment (class, student) active, attendance (session, student), session_credit_ledger (session, student), payslip (teacher, period), period (year, month), confirmation (session) | Mig:2527-3025; Ctx:327-332, 658, 696, 891 |
| DB-M3 | MEDIUM | Duplicate `modelBuilder.Entity<>` blocks; **Installment's second block drops the soft-delete filter** so soft-deleted installments reappear | Ctx:807/1280 (+5 other pairs) |
| DB-M4 | MEDIUM | `db/schema.sql` (snake_case, 67 tables) and the EF schema (PascalCase, 119 tables) cannot coexist; docker-compose mounts schema.sql before `Migrate()`; `db/indexes.sql` cannot run against the EF DB | docker-compose.yml:17; db/indexes.sql:7-74 |
| DB-M5 | MEDIUM | Money stored as `bigint` instead of `numeric(18,0)` (rule 2 deviation, no rounding error); `coupon.Value` holds fixed rial amounts as unscaled numeric | Ctx:74-77, 265; FinanceEntities.cs:419, 488 |
| DB-L1 | LOW | Two PascalCase tables break the snake_case rule; `SET app.tenant_id` is session-level and cached per pooled connection without reset (becomes HIGH once RLS is actually enforced) | Mig:2281, 2399; PostgresTenantCommandInterceptor.cs:30-57 |

**Delete safety (prompt §21):** for every table, at least one of these fails: referenced by an endpoint/aggregate method, referenced by tests, holds (or is designed to hold) historical/financial/legal/child-safety data, or is referenced by a stub endpoint that the spec requires to become real. **0 tables are proven safe to remove.** Candidates to *consider* after product decisions: `online_classroom_session` + `whiteboard_recording_archive` (feature OUT of scope per `docs/01-SCOPE-AND-PHASES.md`), `pki_signed_token`, `webauthn_credential`, `nfc_card_binding` — all currently empty because their endpoints never persist; verify on each environment with `SELECT count(*)` before any decision.

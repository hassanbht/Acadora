# 07 — Duplicate Entity & Duplicate Implementation Audit

> Audit date: 2026-09-25 · Commit `8315d75` · Read-only. Paths are relative to `src/backend` unless they start with `db/`, `docs/` or `mobile/`. Short names: **Ctx** = `Acadora.Infrastructure/Persistence/AppDbContext.cs`, **Mig** = `Acadora.Infrastructure/Migrations/20260924211851_init.cs`, **P** = `Acadora.Api/Program.cs`.

> No entity was merged. Each row gives the recommended canonical concept and the migration risk; merging needs a domain-guardian decision (AGENTS.md: stop and ask on spec conflicts).

## 1. Duplicate domain entities

| Concept | Current entities | Usage / differences | Recommended canonical | Migration risk |
|---|---|---|---|---|
| Person / Student | `Person`(Type=Student) + `StudentProfile` (EF); schema.sql `student` | EF uses Person plus a 1:1 profile consistently. schema.sql `student` is not implemented. | Person + StudentProfile (EF) | Low; drop the schema.sql tables from the design doc |
| Guardian | `Person`(Type=Guardian) + `GuardianStudentLink`; `PickupAuthorization`; `EnrollmentWizardGuardianDto` (unused); schema `family`, `user_person_link` | Pickup rights exist in two places, and there is no family entity | GuardianStudentLink (add IsActive, enum, FK). Keep PickupAuthorization only for non-guardian pickup people, or merge it. | Medium (child-safety data; map CanPickup ↔ pickup rows) |
| Class / Offering / Event | `ClassGroup`, `CourseOffering`, `CourseLevel`, `CoursePackage`, `AcademyEvent` (workshops at /academic/workshops/{id}/register), `OnlineClassroomSession` (stub) | Offering and class both carry capacity, dates and price. Events are separate one-off sessions. | ClassGroup for the recurring class, CourseOffering as the catalog/price per term, AcademyEvent for one-offs. Merge OnlineClassroomSession into ClassSession (DeliveryMode). | Medium (price source consolidation) |
| Enrollment / Registration | `Enrollment`, `CourseWaitlistEntry` + `Enrollment.WaitlistPosition`, `RegistrationApplication`/`RegistrationFieldDefinition` (no table), `FormSubmission`, `AbandonedRegistrationLead` (no table), `StudentSelfServiceRequest`, `DynamicRegistrationValidator`/`RegistrationSubmissionDto` (unused) | Three waitlist or registration paths | Enrollment (plus one waitlist mechanism: CourseWaitlistEntry); a registration form = FormTemplate/FormSubmission | Low (the no-table ones hold no data) |
| Invoice / Charge | `Invoice`+`InvoiceItem`+`Installment`; `EventRegistration.TicketPricePaid`; `EquipmentLoanRecord.DepositAmount/OverdueFinePaid`; `SmsCampaign.TotalCost`; `PlacementTest.Fee` | Fees recorded outside invoices never hit billing_account/account_ledger | Invoice; others should create invoice items | High (financial) |
| Payment / Transaction / Ledger | `PaymentTransaction`, `ManualPaymentReceipt`, `RefundRecord`, `AccountLedgerEntry`, `WalletTransaction`, `SmsWalletTransaction`, `SessionCreditLedgerEntry`, `LoyaltyPointLedgerEntry`, `MultiCurrencyLedgerEntry` (no table), `SayadCheque`; schema `payment`, `payment_callback_log` | Seven ledgers. Money ledger (account_ledger) vs wallet vs payments, with no reconciliation; `PaymentReconciliationEngine` and `LedgerIntegrityVerifier` are unused or fed empty lists (P:9745) | account_ledger as the single money ledger, with payment/refund/wallet posting into it. Never delete any of these. | High |
| Payroll | `TeacherProfile` pay fields + `TeacherPaymentModel`(4 values) + `TeacherContractInfo`; `TeacherPayrollContract` + `TeacherPayrollModel`(6); `TeacherPayslip`(+Ignored line items); `TeacherMonthlyPayslip` (no table); calculators `TeacherPayrollCalculator` (live), `TeacherPayoutCalculator` (DI + tests only), `TeacherPayrollTaxCalculator` (stateless endpoint), `TeacherPayrollAuditEngine` (tests only); schema `teacher.payout_*`, `teacher_payout_period/line` | Different Hybrid and Revenue% formulas (TeacherPayrollCalculator.cs:83-98 vs TeacherPayoutCalculator.cs:88-99) | TeacherPayrollContract + TeacherPayrollPeriod + TeacherPayslip + a persisted line table + one calculator. Remove the TeacherProfile pay fields after migrating. | Medium (TeacherProfile pay data must be migrated into contracts) |
| Contracts | `DigitalEnrollmentContract` (DigitalContractEntities.cs), `DocumentSignature` (forms), `PkiSignedDocumentToken` (stub), `CorporateContract` (B2B, different concept), `EnrollmentWizardContractDto` (unused) | Three signature mechanisms | DigitalEnrollmentContract + DocumentSignature; drop the PKI stub or persist it | Low |
| Placement | `PlacementTest` (table, used), `OnlinePlacementQuiz`/`OnlinePlacementQuestion` (no table, stub P:9267), `PlacementAssessmentAndGrowthEngine` (tests only) | Two models | PlacementTest (add quiz items later) | Low |
| Notifications | `NotificationMessage`, `NotificationTemplate`, `SmsCampaign`, `Announcement`/`AnnouncementReadLog`, `UserDeviceToken`, `InAppChatMessage` (no table), `NotificationEngine`; schema `notification_segment`, `message` | Messaging threads are not persisted | NotificationMessage (log) + Announcement; a persisted message table for chat | Low |
| Feedback / NPS | `CourseNpsSurvey`, `GeneralFeedback`, `TeacherPrivateFeedback`, `StudentAssessment` (stub), `ProgressReportCard`; schema `nps_response`, `course_feedback` | Overlapping feedback tables | Keep CourseNpsSurvey + TeacherPrivateFeedback; fold GeneralFeedback in, or keep it as a free-text channel | Low |
| Certificates | `Certificate` (double config), `CertificateVerificationGateway` (tests only) | – | Certificate | Low |
| Equipment | `EquipmentAsset` (stub) vs `EquipmentLoanRecord` (real); routes `/api/v1/assets/*` (stub, P:9638-9700) vs `/api/v1/equipment/loans/*` (real, P:12646+); Flutter uses `/api/v1/equipment` (missing) | Loans reference phantom assets | Persist EquipmentAsset; keep the /equipment routes; delete the /assets stubs | Low (no asset data exists) |
| Leads / CRM | `Lead`+`LeadActivity`, `LandingLeadConversion`, `CampaignLandingPage`, `ReferralCode`, `AbandonedRegistrationLead` (no table), `CrmAndMarketingEngine` (tests only), `LeadScoringEngine` | – | Lead + LeadActivity; AbandonedRegistration → Lead with Source | Low |
| Access / attendance | `StudentAccessEvent`, `UserAccessEvent`, `StaffTimeLog`, `NfcCardBinding` (stub), `KioskDevice`; schema `access_event` | Gate scans are not linked to attendance_record | Keep them; link scans to attendance | Low |

## 2. Duplicate API surfaces (backend)

| Concept | Duplicate endpoints | Evidence | Recommendation |
|---|---|---|---|
| Certificate verification | `/certificates/verify/{code}` (real), `/public/certificates/{no}` (real), `/certificates/{id}/verify` (anonymous stub that always returns authentic) | P:7620, P:10762, P:13064 | Keep one real verifier; delete the stub (security, H-10) |
| Registration | `/academic/enrollments`, `/academic/enrollments/wizard`, `/academic/enrollment-contracts/full-registration`, `/academic/b2b/bulk-enroll` | P:4318, 4367, 12027, 12487 | One server-priced Registration command (see 05) |
| Installment payment | `/parent/installments/{id}/pay`, `/finance/installments/{id}/pay` | P:5826, 10126 | Replace both with gateway initiate/verify + staff offline recording |
| Payment gateways | 4 PayPing classes across 2 interfaces + unused ZarinPal | Adapters.cs:24, Services/PayPingPaymentGateway.cs:12, Finance/Domain/Gateways/PayPingGateway.cs, PayPingSandboxGateway.cs | One `IPaymentGateway` per provider, config from tenant |
| Payroll | `/payroll/teachers/generate-payslip` (stateless) vs `/finance/payroll/generate` (real) | P:9716, P:6504 | Keep `/finance/payroll/*` |
| Placement | `/academic/placements` (DB) vs `/placement/*` (hard-coded stub) | P:3894, P:9261 | Keep DB version |
| Contracts | `/academic/enrollments/{id}/contract/sign`, `/contracts/*` (stub), `/academic/enrollment-contracts/*` | P:4761, 9305, 11818 | One contract module |
| Assessments / report cards | `/assessments` (stub), `/academic/evaluations` (DB), `/academic/students/{id}/report-card`, skills | P:7751, MFE:871, P:12279, P:11325 | Keep evaluations |
| Homework | `/academic/homework` vs `/academic/assignments` | P:10849, MFE:498 | One |
| Events | `/academic/events` vs `/academic/workshops`; event types in-memory | P:13450, 11192, MFE:772 | One events module, persisted types |
| Equipment | `/assets/*` (stub) vs `/equipment/loans/*` (real); client calls missing `/equipment` | P:9638, 12642 | Keep /equipment |
| Parent portal | two `/api/v1/parent` groups | P:5798, P:10724 | Merge under a scoped `/me` family API |
| Public | two `/api/v1/public` groups | P:10760, 12806 | Merge |
| Marketing / analytics / CRM / notifications / feedback | groups registered twice (`/marketing`, `/analytics`, `/crm`, `/notifications`, `/feedback`) + `/messaging/notifications` | P:9408/10579, 7908/10633, 7103/10988, 6600/13317/11692, 7807/12725 | Consolidate per module |
| Users | `/users` and `/admin/users` map the same handlers | P:1579-1580 | Keep one prefix (client uses both — migrate client first) |
| Audit | `/admin/audit-logs` (fake), `/audit/logs` (real), `/security/audit-vault` (static) | P:1585, 8420, 12895 | Keep `/audit/logs` |
| Branding | `/branding/config` (not persisted) vs `/admin/tenants/current/branding` | P:9348, MFE:448 | Keep the tenant one |
| Health | `/health`, `/healthz/*` | P:238, 13194 | One |
| Schema | `db/schema.sql` (design, snake_case, 67 tables) vs EF migration (119 tables, PascalCase) | see 06 §2 | EF is the running truth; re-baseline schema.sql as documentation or generate it |

## 3. Duplicate client (Flutter) components

- `messaging/presentation/chat_screen.dart` vs `messaging/parent_teacher_chat_screen.dart`
- `academic/certificate_viewer_screen.dart` vs `evaluations/digital_certificate_viewer_screen.dart`
- `academic/homework_submission_screen.dart` vs `online/presentation/assignment_submission_screen.dart`
- `events/workshops_and_events_screen.dart` vs `events/presentation/events_catalog_screen.dart`
- `finance/expense_management_screen.dart` vs `manager/presentation/expense_logger_screen.dart`
- `forms/presentation/widgets/signature_pad_canvas.dart` vs `core/widgets/digital_signature_pad_widget.dart`
- `JalaliCalendarWidget` vs the picker in `core/jalali_utils.dart`
- Two teacher-leave fetch methods on the same endpoint (`requests_repository.dart:611`, `:737`)
- `/api/v1/users` vs `/api/v1/admin/users` fallback (`users_repository.dart:122`)


# 08 — Dead Code Audit

> Audit date: 2026-09-25 · Commit `8315d75` · Read-only. Paths are relative to `src/backend` unless they start with `db/`, `docs/` or `mobile/`. Short names: **Ctx** = `Acadora.Infrastructure/Persistence/AppDbContext.cs`, **Mig** = `Acadora.Infrastructure/Migrations/20260924211851_init.cs`, **P** = `Acadora.Api/Program.cs`. Flutter paths are relative to `src/mobile/acadora_mobile/lib/`.

> Categories: **REMOVE** / **KEEP** / **REFACTOR** / **VERIFY**. "Unused" is claimed only where a reference search found no caller outside the defining file (and tests). Nothing was deleted during this audit. Removing a file also requires removing the tests that reference it.

## 1. Backend

| Item | Evidence | Action |
|---|---|---|
| Orphaned DbSets: CoursePrerequisites, PackageAddons, TeacherCourseQualifications, ClassTransfers, StudentAssessments, BadgeAwards, OnlineClassroomSessions, WhiteboardRecordings, WebAuthnCredentials, NfcCardBindings, EquipmentAssets, PersonDocuments, PkiSignedDocumentTokens | 0 references outside Ctx/Mig (table §1). Some are reachable only through aggregate methods that no endpoint calls. | **VERIFY → REFACTOR** (wire the stub endpoints to persist, or delete endpoint+entity). Not "safe to delete": these are feature tables, and ClassTransfer/StudentAssessment are historical by nature. |
| Stub endpoints (build in memory, return 201/200 with no persistence): P:5906, 7762/7798, 8835/8857, 9215, 9267/9283, 9350, 9376, 9497/9521, 9544, 9590, 9640/9664/9693, 9745, 9774, 9902/9922, 9957; `/finance/payroll/teacher/{id}/current` fabricates **and persists** a fake payslip (P:11482-11505); `/finance/payroll/contracts/teacher/{id}` returns a fake contract with a hard-coded IBAN (P:11612-11628) | code reading | **REMOVE or REFACTOR** (rule 11). Priority: the two payroll ones (they write or show fake financial data). |
| Domain engines referenced **only by tests** (no API/Infra reference; `grep -w` gives only the defining file): SessionGeneratorService, SyncCommandProcessor, PaymentReconciliationEngine, TeacherPayrollAuditEngine, StudentGamificationEngine, CertificateVerificationGateway, CorporateBillingEngine, CourseRenewalEngine, CrmAndMarketingEngine, ExcelImportWizardService, FormTemplateEngine, InterBranchSettlementExporter, JalaliFinancialReportEngine, KioskSecurityEngine, MultiBranchClearingEngine, MultiBranchClearingSettlementEngine, NationalArtTalentDiscoveryGateway, PlacementAssessmentAndGrowthEngine, PrintDocumentGenerator, SmartScheduleOptimizerEngine, StudentHealthAndRiskEngine, StudentPortfolioPackagerEngine, TeacherWorkloadHeatmapEngine | tests only | VERIFY per feature; REMOVE the duplicates (PaymentReconciliationEngine vs LedgerIntegrityVerifier, MultiBranchClearingEngine vs MultiBranchClearingSettlementEngine vs InterBranchSettlementExporter, SyncCommandProcessor vs OfflineSyncEngine, SessionGeneratorService vs `ClassGroup` generation in AcademicCatalog.cs:925) |
| Infra services referenced only by tests: ConcurrencyBenchmarkEngine, EcosystemAndPkiEngine, LatencyProfileExporter, ProductionReadinessEngine, SystemArchitectureManifestExporter, SystemHealthComplianceExporter, TenantBackupEngine, TenantColdStorageArchiver, ZarinPalPaymentGateway, KavenegarSmsAdapter, MelipayamakSmsAdapter, KavenegarSmsGateway (IranSmsGateways.cs; no test) | tests only | ProductionReadiness/Manifest/Compliance exporters print hard-coded ✅ claims (e.g. SystemArchitectureManifestExporter.cs:51, ProductionReadinessEngine.cs:63): **REMOVE** (misleading). SMS/payment adapters: KEEP (future providers) but consolidate the KavenegarSmsAdapter/KavenegarSmsGateway duplicates. |
| DI-registered but never injected: TeacherPayoutCalculator (P:90), AttendanceEngine, CurrencyExchangeEngine, DocumentExpiryChecker, AbandonedRegistrationFollowUpEngine | only `AddSingleton<>` plus tests | REMOVE (TeacherPayoutCalculator after the payroll decision) / VERIFY |
| Unused DTOs (38), e.g. AddPackageAddonDto, AdjustPayslipDto, ApproveMakeupDto, AssignSubstituteTeacherDto, AssignTeacherQualificationDto, BatchAttendanceDto, CheckConflictRequestDto, CreateAcademyEventDto, CreateCouponDto, CreateCourseLevelDto, CreateCoursePackageDto, CreatePickupAuthorizationDto, CreateUserDto, EnrollmentWizard*Dto (4), PullSyncChangesRequestDto, RecordChildPickupDto, RequestMakeupDto, TransferClassDto, UpdateStudentDto, VerifyWebAuthnChallengeRequestDto, WorkflowStepDto, SyncPullRequest, PublicExhibitionArtworkDto | no references outside the declaring file | REMOVE, or wire up where a feature is required (AssignSubstituteTeacherDto, AdjustPayslipDto and TransferClassDto point at **missing features**: substitute assignment, payslip adjustment and class transfer have no endpoint) |
| Validators for unused DTOs (13): AddPackageAddon, AnalyticsDateRangeFilter, BatchAttendance, CreateAcademyEvent, CreateCorporateContractRequest, CreateCoupon, CreateCourseLevel, CreateCoursePackage, CreatePickupAuthorization, CreateUser, RegisterEventAttendee, RequestMakeup, SubmitCourseNps | auto-registered (P:116-118), but no endpoint takes `IValidator<>` of those DTOs | REMOVE together with the DTOs (VERIFY: endpoints for coupons, levels, packages and events exist but may accept other DTOs **without validation**, which would be a validation gap) |
| Permissions: `AppPermissions.StudentsDelete` is never referenced; `SessionsRead` is only granted in AppRole.cs, never enforced by `RequireCapability` | grep of 41 constants | KEEP StudentsDelete for a future soft-delete endpoint, or REMOVE; enforce SessionsRead on session reads |
| Duplicate enums: `TeacherPaymentModel` (TeacherAndStaff.cs:12, 4 values) vs `TeacherPayrollModel` (TeacherPayrollEntities.cs:5, 6 values); two `ClassTransfer`-named enum members (B2cAndLoyaltyEntities.cs:9, StudentActivityTimeline.cs:9) | – | REFACTOR |
| Duplicate EF config blocks (6, §2) | Ctx | REFACTOR (Installment's filter regression is a bug) |
| Duplicate route families: `/api/v1/assets/loans*` (stub) vs `/api/v1/equipment/loans*` (real); `/api/v1/payroll/teachers/generate-payslip` (stateless, P:9716) vs `/api/v1/finance/payroll/generate` (real); `/api/v1/users` and `/api/v1/admin/users` register the same handlers (P:1579-1580) | – | REMOVE the stubs; keep one users prefix (VERIFY client usage — Flutter uses both) |
| Flutter endpoint constants with no backend route (wallet, teacherContracts, leaveRequests, makeupBookings, portfolioArtworks, finalizeSession) plus live calls to missing routes (attendance, equipment, gamification/profile, portfolio) | mobile/…/api_endpoints.dart:39-202 | FIX client routes (attendance is critical) |

## 2. Flutter

These were found by a transitive import-graph walk from `main.dart`, `main_acadora.dart` and `main_seeb.dart`. The class-reference grep agrees. There are 55 files and about 11,845 LOC; most have **no API calls and only hardcoded or local state**. Nearly all are referenced only by `test/` files, which will need deleting together with them.

| File | LOC | Category | Evidence / note |
|---|---|---|---|
| core/layout/adaptive_scaffold.dart | 121 | REMOVE | no lib import; 1 test |
| core/widgets/jalali_calendar_widget.dart | 108 | REMOVE | no refs; duplicates the jalali_utils picker |
| features/academic/certificate_viewer_screen.dart | 233 | REMOVE | duplicate of the evaluations digital certificate viewer |
| features/academic/course_packages_screen.dart | 350 | VERIFY | mock only; decide on feature scope |
| features/academic/digital_enrollment_contract_screen.dart | 296 | REMOVE | superseded by ComprehensiveEnrollment |
| features/academic/excursion_consent_screen.dart | 190 | VERIFY | consent is a domain requirement; rebuild on the API |
| features/academic/homework_submission_screen.dart | 389 | REMOVE | duplicate of assignment_submission |
| features/academic/renewal_offer_widget.dart | 151 | VERIFY | |
| features/ai/* (copilot screen, controller, repository, voice recorder) | 544 | VERIFY | the repository has an API; the screens are unused |
| features/analytics/churn_prediction_radar_screen.dart, executive_bi_dashboard_screen.dart | 432 | REMOVE | mock KPIs |
| features/attendance/makeup_booking_screen.dart | 225 | REMOVE | superseded by parent_requests |
| features/b2b/* (screen, controller, repository) | 574 | VERIFY | the repository has an API |
| features/b2c/student_self_service_requests_screen.dart | 323 | REMOVE / REFACTOR | hardcoded `studentPersonId '1111…'` (:202) |
| features/branches/room_resource_booking_screen.dart | 265 | VERIFY | |
| features/crm/referral_and_loyalty_screen.dart | 253 | VERIFY | |
| features/equipment/equipment_loan_manager_screen.dart | 271 | REMOVE | duplicates the equipment inventory loan dialog |
| features/evaluations/feedback_survey_dialogs.dart, holistic_progress_report_screen.dart, teacher_gradebook_screen.dart, student_skill_matrix_widget.dart | 948 | VERIFY | |
| features/events/workshops_and_events_screen.dart | 222 | REMOVE | duplicate of events_catalog |
| features/facilities/studio_rental_manager_screen.dart | 257 | VERIFY | |
| features/feedback/nps_analytics_report_screen.dart | 165 | VERIFY | |
| features/finance/expense_management_screen.dart | 498 | REMOVE | duplicate of expense_logger |
| features/finance/installments_screen.dart | 291 | VERIFY | parent installments (`/api/v1/parent/installments`) are not wired anywhere |
| features/finance/inter_branch_settlement_screen.dart | 181 | VERIFY | |
| features/gamification/reward_raffle_wheel_screen.dart | 185 | REMOVE | |
| features/manager/actionable_operational_dashboard.dart | 239 | REMOVE | |
| features/messaging/* (noticeboard, controller, repository, notification center, parent-teacher chat, chat screen, SMS campaign) | 1,379 | VERIFY | messaging has no reachable UI; the chat screens duplicate each other |
| features/parent/child_pickup_management_screen.dart | 421 | **VERIFY (child safety)** | local `AuthorizedPersonsNotifier`; pickup authorization is a core invariant |
| features/parent/digital_student_id_card_screen.dart, parent_family_dashboard_screen.dart | 553 | REMOVE | superseded by ParentShell |
| features/portfolio/art_exhibition_gallery_screen.dart | 191 | VERIFY | |
| features/public/public_academy_showcase_screen.dart | 177 | VERIFY | |
| features/reports/dynamic_report_builder_screen.dart | 162 | VERIFY | |
| features/scheduling/* (screen, controller, repository) | 406 | VERIFY | the repository has an API |
| features/security/security_audit_vault_screen.dart | 176 | VERIFY | |
| features/staff/instructor_benchmark_matrix_screen.dart, teacher_contract_management_screen.dart | 313 | VERIFY | teacher contracts have API endpoints but no UI |
| features/sync/offline_conflict_resolution_screen.dart | 210 | **KEEP / REFACTOR** | rule 7 requires a human conflict UI, but it isn't wired to `markCommandConflict` data |
| features/system/sms_gateway_monitor_screen.dart | 146 | VERIFY | |

**Unused symbols inside reachable files:**
- `core/capabilities.dart`: the `Capability` enum is never used (REFACTOR: make it the single source).
- `activeExperienceProvider` (`shell_router.dart:15`): REMOVE.
- `AttendanceController.loadTodaySessions` (REFACTOR: use it).
- `RequestsRepository.fetchRequestsFromApi` (REFACTOR: call it).
- `ApiEndpoints.finalizeSession`, `teacherCurrentPayslip`, `parentInstallments` (unused endpoints; VERIFY).
- `QuickEnrollmentWizardDialog` (`staff/presentation/widgets/quick_enrollment_wizard_dialog.dart`): imported but never instantiated (VERIFY).
- `SafetyAlertListSheet` (`attendance/presentation/widgets/safety_alert_banner.dart`): unreferenced (VERIFY).
- `BranchesRepository.sampleBranches` and `sampleRoomSchedules`, and `ParentRepository.defaultChildren` and `defaultSchedule`: REMOVE.

---


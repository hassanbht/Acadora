# 09 — Teacher Payroll Readiness Report

> Audit date: 2026-09-25 · Commit `8315d75` · Read-only. Paths are relative to `src/backend` unless they start with `db/`, `docs/` or `mobile/`. Short names: **Ctx** = `Acadora.Infrastructure/Persistence/AppDbContext.cs`, **Mig** = `Acadora.Infrastructure/Migrations/20260924211851_init.cs`, **P** = `Acadora.Api/Program.cs`.

> Payroll was **not implemented or modified** during this audit (per the audit brief). This report lists what already exists and what must be added later.

## 1. What already exists

**Data present.**
- `TeacherPayrollContract` (TeacherPayrollEntities.cs:23-100): model enum FixedMonthly/PerSession/PerHour/PerStudentPerSession/PercentageOfRevenue/Hybrid; BaseSalary, PerSessionRate, PerHourRate, PerStudentRate (Money, bigint); RevenueSharePercentage; IBAN; IsActive; EffectiveFrom/Until.
- `TeacherPayrollPeriod` (Jalali year/month, start/end, IsClosed).
- `TeacherPayslip` (gross, bonus, deduction, tax, insurance, computed Net, Draft→Approved→Paid, approver, line items in memory only).
- Inputs: `ClassSession` (Finalized status, scheduled start/end, TeacherPersonId, SubstituteTeacherPersonId), `TeacherSessionConfirmation`, `AttendanceRecord` (present count), `CourseLevel.Tuition/SessionsCount`, `TeacherLeaveRequest`, `StaffTimeLog`.
- `TeacherProfile` also carries PaymentModel/BaseSalary/PerSessionRate/RevenueShare (TeacherAndStaff.cs:36-42), a duplicate and unused by payroll generation.

| Model | Supported by data? | Calculation (live path = TeacherPayrollCalculator via POST /api/v1/finance/payroll/generate, P:6504-6580) | Status |
|---|---|---|---|
| Fixed salary | Yes (BaseSalary) | Gross = BaseSalary, no proration for partial months, leave or contract start (TeacherPayrollCalculator.cs:33-36) | Partial |
| Per session | Yes | rate × confirmed finalized sessions (:62-66) | Mostly works |
| Per hour | Yes | rate × scheduled minutes/60 (uses *scheduled*, not actual start/end; P:6534) | Partial |
| Per student | Yes | rate × present+late count (:76-81) | Works |
| Revenue % | Partial | % × (level tuition / sessions) × present count (:83-89). Revenue is *estimated* from list price, not actual invoiced or paid revenue (discounts, coupons and refunds are ignored). TeacherPayoutCalculator uses a different formula (no × count; TeacherPayoutCalculator.cs:88-92). | Partial / inconsistent |
| Hybrid | Weakly | Live: *either* the per-session rate *or* the %, never base + variable (:91-98). The other calculator uses session + per-student (TeacherPayoutCalculator.cs:94-99). No definition. | Not ready |

## 2. Gaps found

**Gaps found:**
1. **Line items are not persisted** (`Ignore(x => x.LineItems)`, Ctx:1076; no table), so payslips have no audit trail to sessions. In TeacherPayrollCalculator the line items keep the `PayslipId` of a discarded first payslip instance (TeacherPayrollCalculator.cs:38-47, 101-104, 118-132), and TeacherPayoutCalculator sets `Guid.Empty` (TeacherPayoutCalculator.cs:44, 111).
2. **No duplicate guard**: generate can run repeatedly for the same teacher and period (no unique index; P:6549). It does not check `period.IsClosed`, and closing a period does not lock its payslips.
3. **Effective dating is ignored**: it picks the latest active contract (P:6510-6513) instead of the contract effective during the period. `UpdateContract` mutates rates in place (TeacherPayrollEntities.cs:75-92), so rate history is lost and there is no versioning.
4. **Substitute teachers are paid wrongly**: sessions are filtered on `TeacherPersonId` only (P:6519-6524).
5. **Leave is not integrated**: TeacherLeaveRequest and StaffTimeLog are not used in payroll, and there is no unpaid-leave proration.
6. **Approval flow**: `Approve` exists, but the endpoint ignores its Result (P:11528), uses UserId as a StaffPersonId and has no maker-checker separation. `AdjustPayslipDto` exists but there is no adjust endpoint (`ApplyAdjustments` is only called by the fake-data endpoint).
7. **Tax and insurance**: fields exist, but the live path never sets them. A separate stateless `TeacherPayrollTaxCalculator` (flat 10%, TeacherPayrollTaxEntities.cs:46; endpoint P:9716) computes and returns results **without persisting** and is not linked to TeacherPayslip. There are no Iranian tax brackets or insurance rules.
8. **No payout ledger**: `MarkPaid` (P:11541-11566) only flips a status. It writes no expense or ledger entry, no payment reference or IBAN transfer record, and has no idempotency key (rule 8 requires idempotency for financial POSTs).
9. **Not linked to session.finalized**: payroll is pulled on demand. The `SessionFinalizedDomainEvent` is not consumed for accrual, and later attendance corrections after a payslip is generated do not trigger adjustments.
10. **Fake data**: GET `/finance/payroll/teacher/{id}/current` **inserts** a fabricated payslip (5.6M toman, random period and contract ids) when none exists (P:11482-11505). Flutter calls it (`api_endpoints.dart:117`). GET `/contracts/teacher/{id}` returns a fake contract with a hard-coded IBAN (P:11612-11628). **This pollutes a financial table.**
11. **Performance**: N+1 queries per session (P:6526-6533).
12. **Duplicate code**: four calculators, two enums and two contract stores (§4). The schema.sql `teacher.payout_*` and `teacher_payout_period/line` designs were not implemented.

## 3. Verdict

**Real vs placeholder.** Contract, period, generate, approve, pay, close, deactivate and `/my-payslips` are **real** (they persist through EF, tests in `tests/backend/Acadora.Api.Tests/PayrollGenerationTests.cs`). `/teacher/{id}/current`, `/contracts/teacher/{id}` (fallback) and `/api/v1/payroll/teachers/generate-payslip` are **placeholder**.

**Readiness: Partially Ready** for PerSession and PerStudent, and only as a manual draft calculation. **Not Ready** for Fixed (proration), Revenue % (actual revenue), Hybrid, tax/insurance, substitutes, leave, and auditable payout. Before production, fix at minimum items 1, 2, 3, 4, 8 and 10.


## 4. Information already available per source

| Source | Available today | Usable for |
|---|---|---|
| Teacher | `TeacherProfile` (duplicate pay fields), `TeacherPayrollContract` (model, rates, IBAN, EffectiveFrom/Until) | rates (contract is canonical) |
| Session | `ClassSession` status `Finalized`, scheduled start/end, `TeacherPersonId`, `SubstituteTeacherPersonId`; `TeacherSessionConfirmation` | per-session, per-hour (scheduled only), substitute attribution (not used yet) |
| Attendance | `AttendanceRecord` present/late counts per session | per-student |
| Class | `ClassGroup.TeacherPersonId` + one `AssistantTeacherPersonId` | ownership; no co-teacher split |
| Enrollment | `Enrollment.FinalTuitionAmount` snapshot (meaning differs per registration path, see 05 R-20) | revenue base — **not reliable yet** |
| Revenue | `Invoice`/`PaymentTransaction`/`AccountLedgerEntry` exist but are not linked to enrollment or session (no `enrollment_id` on invoice items) | revenue-% on *actual* revenue — **not possible yet** |
| Leave / time | `TeacherLeaveRequest`, `StaffTimeLog` (clock-out fabricated, `P:8759-8770`) | proration — not integrated |

## 5. What must be added later (implementation backlog, not done in this audit)

1. **Persist payslip line items** (one row per session/student/adjustment with source ids) and link each payslip to its contract version and period.
2. **Uniqueness and locking:** unique `(tenant, teacher, period)` payslip; generation refuses closed periods; closing locks payslips.
3. **Contract versioning / effective dating:** new contract row per rate change; pick the contract effective for each session date.
4. **Attribute sessions to the teacher who taught** (substitute if set).
5. **One calculator** implementing the six models with an agreed Hybrid definition (base + variable); delete `TeacherPayoutCalculator`, the stateless tax calculator endpoint and the `TeacherProfile` pay fields after data migration.
6. **Revenue-% on actual revenue:** requires `enrollment_id` on invoice items and a revenue-recognition rule (discounts, refunds, coupons) — domain decision needed.
7. **Fixed salary proration** for partial months / contract start / unpaid leave.
8. **Tax and insurance** rules (Iranian brackets, insurance share) — needs product/legal input; currently a flat 10% stub.
9. **Payout posting:** `MarkPaid` must write an expense/ledger entry with payment reference, idempotency key (rule 8) and maker-checker approval.
10. **Corrections after payslip generation** (attendance correction → payslip adjustment line) and optional accrual from `SessionFinalizedDomainEvent` via Outbox.
11. **Remove fake data paths:** `GET /finance/payroll/teacher/{id}/current` (persists a fabricated payslip), fallback contract with hard-coded IBAN, `/api/v1/payroll/teachers/generate-payslip`; clean any fabricated `teacher_payslip` rows already written (identify by the fixed 5.6M-toman amount and random period ids) — **data cleanup requires human review**.
12. **Teacher self-service:** Flutter must call `/finance/payroll/teacher/my-payslips` instead of the manager-only `POST /finance/payroll/generate` with a client-supplied `teacherPersonId` (`lib/features/staff/teacher_payslip_screen.dart:31-33`).
13. **Pending-payroll report** (BUILD-CHECKLIST P2-019a, honestly unticked).

Supported models vs readiness:

| Model | Data | Logic | Ready? |
|---|---|---|---|
| Fixed Salary | ✔ | no proration | Partially |
| Per Session | ✔ | works (confirmed + finalized) | Mostly (substitute bug) |
| Per Hour | ✔ | scheduled minutes only | Partially |
| Per Student | ✔ | works | Mostly |
| Revenue Percentage | ✘ actual revenue link | list-price estimate; two inconsistent formulas | Not ready |
| Hybrid | ✘ definition | inconsistent | Not ready |

**Overall: Partially Ready.**

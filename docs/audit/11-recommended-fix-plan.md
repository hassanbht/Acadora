# 11 — Recommended Fix Plan

> Audit date: 2026-09-25 · Commit `8315d75`. Ordered per the audit brief (§43 K). IDs refer to 03 (SEC/H/M/L), 05 (R-xx), 06 (DB-xx), 09 (payroll).
> Every step must follow AGENTS.md: read the relevant `docs/`, find/update the `BUILD-CHECKLIST.md` item, **stop and ask when the spec conflicts** (the enrollment state machine and product hierarchy conflicts listed in 02 §1 and 05 §0 need a `domain-guardian` decision before step 5), write code + tests, update docs in the same PR.

## Phase 0 — Emergency hot-fixes (do first, small diffs, no schema change)

> **Status (2026-09-25):** the eight Phase 0 items of `Document/Acadora — Corrected Implementation & Remediation Roadmap.md` are implemented — 0.1, 0.2 (code side; key rotation and git-history cleanup are the repo owner's action), 0.3, 0.4 (Guardian `finance.collect` → `finance.pay_online`; Guardian/Student **read** permissions intentionally kept until the Phase 1 `/me` endpoints exist), 0.5, 0.6, 0.7, 0.8, 0.9. Not done in this pass: 0.10 (certificate verify / fake payslips) and 0.11 (Flutter — Phase 8 in the corrected roadmap). See `docs/BUILD-CHECKLIST.md` → "Remediation Roadmap — Phase 0".

| # | Fix | Findings | Notes |
|---|---|---|---|
| 0.1 | Delete the admin password bypass, anonymous restore and login-time seeding; gate `DbSeeder` to Development | SEC-01 | `P.cs:336-377, 13303-13308` |
| 0.2 | **Rotate** JWT key, Firebase service-account key, DB password, QR/TOTP and presign secrets; remove from git (history retains them — treat as compromised); load from env/secret store; fail startup when missing; validate issuer/audience | SEC-02 | Outward-facing: requires ops coordination |
| 0.3 | Disable sandbox gateway selection from the client; server-defined callback URL and amount; bind gateway to `PayPingPaymentGateway` in non-Development | SEC-08 | `P.cs:146, 5969-5976, 6095-6100` |
| 0.4 | Remove `finance.collect` and `students.read` from the default **Guardian** role and `finance.read` from **Student** (seed + existing tenants' `app_role` rows via a data migration) | SEC-07, SEC-09, SEC-10 | Temporarily breaks parent-portal reads until Phase 1 `/me` endpoints exist — acceptable vs. current exposure; or ship together with 1.3 |
| 0.5 | HTML-encode payment callback page | H-11 | `P.cs:6212-6213` |
| 0.6 | Reject login for `!IsActive`; revoke refresh tokens on deactivate/password change | H-02, L-02 | |
| 0.7 | Remove the reflection-based "repair" in person/user creation → 409 on username collision | SEC-05 | `P.cs:1689-1713, 2107-2120, 2231-2243, 2403-2415` |
| 0.8 | Privilege-subset check on user create/update/reset; protect Owner; tenant-filter role lookup at login | SEC-04 | `P.cs:263, 1346-1576` |
| 0.9 | Disable anonymous `/auth/register` until OTP-verified + tenant-explicit | SEC-06 | |
| 0.10 | Delete the anonymous always-authentic `/certificates/{id}/verify`; stop `GET /finance/payroll/teacher/{id}/current` from persisting fake payslips | H-10, H-18 | Then review/clean fabricated payslip rows (human review) |
| 0.11 | Flutter: remove offline `admin/admin` login fallback and simulated payment success; hide debug console for non-staff | H-22, H-23, H-24 | |

## Phase 1 — Critical authorization / cross-user access (foundation)

> **Status (2026-09-25):** implemented per `Document/Acadora — Phase 1 Identity & Access Scope Implementation Prompt.md` (see `docs/BUILD-CHECKLIST.md` → "Remediation Roadmap — Phase 1" and `docs/09-SECURITY-MULTITENANCY.md` → "Identity & Access Scope"). Done: 1.1 (`pid`/`branch` claims, `ITenantContext.PersonId`, `IAccessScope`), 1.2 in simplified form (one new `scope.all_branches` permission + person-type-based personal scope instead of `.all/.linked` permission pairs; Student/Guardian lose tenant-wide read permissions), 1.3 (`/api/v1/me/*`), 1.4 (scope on list/detail/search/lookup/write across the listed groups), 1.5 (reviewers/actors from claims on remaining self-service/b2c paths), 1.7 (payment initiate/verify/receipts bound to invoice ownership), 1.9 (deterministic fixture + 32 tests). Also pulled forward from Phase 2 because Phase 1 requires them: 2.1 (branch scope, empty set = no branch data), 2.2 (fail-closed EF filters with explicit `IsSystemContext`), 2.5 (claim-authoritative tenant; `X-Tenant-Id` only for anonymous requests), 2.6 partially (tenant-keyed caches bypassed or post-filtered for restricted scopes). **Not done:** 1.8 (file ownership metadata), per-branch analytics (branch-scoped users get 403 on academy aggregates), 2.3/2.4/2.7.

| # | Fix | Findings |
|---|---|---|
| 1.1 | Add `pid` (AppUser.PersonId) and `branch` (AssignedBranchIds) claims; extend `ITenantContext` with `PersonId`, and an `IAccessScope` service that resolves: own person, linked children (+ per-link flags), assigned classes/sessions (teacher/substitute), allowed branches | RC-1 |
| 1.2 | Split permissions into staff-wide vs scoped variants (`students.read.all` vs `.linked`; `finance.invoices.read.all` vs `.own/.linked`; `finance.payments.record_offline`, `finance.receipts.review`, `finance.discounts.manage`, `finance.cheques.manage`, `finance.pos.manage`, `safety.read`, `forms.review`, `comms.send`); update `AppPermissions`, default roles, and the Flutter capability list to the same strings | RC-2, §2 of 03 |
| 1.3 | New self-scoped read endpoints for end users: `/me/profile`, `/me/classes`, `/me/sessions`, `/me/invoices`, `/me/installments`, `/me/certificates`, `/me/report-cards`, `/me/children` (+ `/me/children/{id}/…` guarded by link flags) | SEC-09, SEC-10, SEC-16, H-07 |
| 1.4 | Apply `IAccessScope` to every `{id}` route and list/search in the affected groups (people, enrollments, contracts, finance, parent, safety-alerts, certificates, evaluations/homework, custom fields, storage, leave requests, weekly schedule) | SEC-09…SEC-12, H-06, H-14, M-01, M-02 |
| 1.5 | Replace body-supplied actor ids with claims everywhere (`StaffPersonId`, `TeacherPersonId`, `SignerPersonId`, `ActorPersonId`, `ApprovedByStaffPersonId`, `SubmitterPersonId`, student/guardian ids on self-service) | RC-3, H-05, H-08, H-09, H-15, SEC-14 |
| 1.6 | Tighten `RequireAuthorization()`-only endpoints to capabilities (contracts writes, forms requests, workflows, push/broadcast, gamification, renewal/makeup/waitlist/NPS, storage) | RC-5, SEC-12, SEC-13, H-16 |
| 1.7 | Guardian financial path = online payment only for linked child with `HasFinancialAccess`; offline recording/approval staff-only with maker ≠ checker | SEC-07 |
| 1.8 | Storage: file metadata table with owner/entity, `CanAccessFile`, soft delete, verify presigned signature, attachment disposition for HTML/SVG | SEC-12, C-02 |
| 1.9 | Test fixture and scenarios from `10-test-scenarios.md` §0–§4, §7 as automated tests against Postgres with a non-superuser role | – |

## Phase 2 — Cross-branch and tenant isolation

> **Status (2026-09-26):** Phase 2 prompt (`Document/Acadora — Phase 2_ Complete Data Scope, Branch Isolation & Access Hardening.md`) implemented — see `docs/BUILD-CHECKLIST.md` → "Remediation Roadmap — Phase 2" and `docs/09-SECURITY-MULTITENANCY.md` → "Complete Data Scope & Access Hardening (Phase 2)". Closes the Phase 1 gaps: 1.8 file ownership (`stored_file` + `FileAccessPolicy`), per-branch analytics/dashboards (exclusive attribution), 2.3/2.4 database isolation (fail-closed RLS policy, non-superuser app role `acadora_app` + separate migration role, startup guard `Database:RequireRlsEnforcedRole`), offline attendance scope + enrollment validation + real idempotent apply, unassigned-student intake (`HomeBranchId`), placement and renewal scope, export scope guard. **Open:** legacy file owner assignment, invoice branch attribution (Registration), CRM lead branch scope, offline "offline Present vs online Absent" domain decision, running the whole API suite on the restricted DB role.


| # | Fix | Findings |
|---|---|---|
| 2.1 | Enforce branch scope for BranchManager/Receptionist (and Accountant per policy): empty set = no access for branch roles; filter lists, details, search, dropdowns, analytics | H-01 |
| 2.2 | EF filters fail-closed (`x.TenantId == ctx.TenantId`, no empty-tenant bypass); explicit `IgnoreQueryFilters` only in audited system paths | H-20 |
| 2.3 | Add tenant filters to unfiltered tables; configure `"TeacherLeaveRequests"`, `"UserDeviceTokens"` | DB-H2 |
| 2.4 | App connects with a `NOBYPASSRLS` role; `SET LOCAL`/reset per transaction; background jobs iterate tenants explicitly (Outbox processor) | H-20, DB-L1 |
| 2.5 | Honour `X-Tenant-Id` only on an allow-list of anonymous endpoints; rate-limit anonymous lookups | H-20, M-14 |
| 2.6 | Cache keys include scope (user/person/branch) | INFO A-30 |
| 2.7 | Kiosk/QR per-tenant secrets from secret store; pickup verification against authorized list | H-12, H-13 |

## Phase 3 — API response leakage

| # | Fix | Findings |
|---|---|---|
| 3.1 | Role-specific DTOs: mask national codes for non-staff; remove signatures from general DTOs (dedicated audited endpoint); strip internal notes, attendee phones, teacher mobiles, leave reasons for non-reviewers | 04 §9 |
| 3.2 | Stop serialising `PasswordHash`/`NationalCode` into audit payloads — **done in Phase 7** (sanitizer covers entity property names; rows written earlier still contain them: policy decision) | M-17 |
| 3.3 | Never return online-classroom API key/JWT secret or webhook secrets to clients | M-22, M-15 |
| 3.4 | `/healthz/*` minimal output; Swagger only in Development; restrict CORS — **done in Phase 7** | L-11, M-18 |

## Phase 4 — Attendance integrity and offline sync (the only allowed offline feature)

| # | Fix | Findings |
|---|---|---|
| 4.1 | Teacher session ownership on start/complete/checkout/mark/confirm/finalize; substitute assignment = `classes.schedule` | H-03 |
| 4.2 | Reject marks on Finalized/Cancelled sessions and for non-enrolled students; domain guard in `AttendanceRecord.Update` | H-04 |
| 4.3 | Finalize: concurrency token + unique `(session, student)` debit; reject cancelled; check Result | M-07, DB-M2 |
| 4.4 | Offline sync: server applies `MarkAttendance`/confirm/finalize via the same domain services with ownership checks; idempotency keyed by (tenant, user, device, commandId); scoped pull feed; real conflict queue (rule 7) | H-21 |
| 4.5 | Flutter: correct attendance routes, GUID command ids, use `sessions/today` instead of fabricated session ids, call finalize, surface errors | H-21, F-07, F-08 |
| 4.6 | Session credit grants on enrollment/package purchase (domain decision on credit model) | DB-H1 |

## Phase 5 — Registration workflow (after domain-guardian decision on state machines)

> **Status (2026-09-26, Phase 4):** the Phase 3 open items are closed by the Phase 4 prompt (`docs/registration-domain-decision.md` §16–§28):
> - refund endpoint (append-only, idempotent, capped);
> - B2C online checkout with SizPay/PayPing;
> - digital contract;
> - family payer;
> - automatic sibling/referral discounts;
> - waitlist expiry job;
> - Student Number;
> - server-backed registration edit;
> - webhook test migrated;
> - catalog N+1;
> - `b2b/bulk-enroll` retired.
>
> **Open:** per-tenant gateway credentials (BYOG), a real SizPay test-terminal run, a native payment deep link, the referrer reward, a consolidated family invoice.

> **Status (2026-09-26):** implemented by the Phase 3 prompt (`Document/Acadora — Phase 3_ Registration, Enrollment & Commercial Flow.md`) — see `docs/registration-domain-decision.md`. 5.1 decided by the prompt (Registration: Draft/PendingApproval/PendingPayment/Approved/Rejected/Cancelled + Waitlisted; Course → Offering → Class, class keeps its Level). 5.2–5.9 done (single atomic idempotent server-priced command, legacy paths 410, Registration persisted with Enrollment on approval, invoice ↔ registration attribution incl. multi-branch revenue, row-locked capacity + single waitlist, partial unique index, course flags + registration window, minimal field rules, Flutter 7-step wizard with l10n). 5.10 done for the registration path (no login provisioning) — **later superseded by a product decision (family login):** reception-created student/guardian accounts start on the academy's initial password (default 123456) with forced change in the app, no return to it, and a server-wide throttle on failed initial-password logins; see BUILD-CHECKLIST «ورود خانواده». **Open:** b2b bulk-enroll, refund endpoint defect, family billing, digital contract in the new flow, automatic sibling/referral discounts.


| # | Fix | Findings |
|---|---|---|
| 5.1 | Decide canonical Registration and Enrollment state machines and product hierarchy (Offering vs Level) — spec conflict, **stop and ask** | 05 §0 |
| 5.2 | One server command (based on `/enrollments/wizard`) that is atomic, idempotent (`Idempotency-Key`), server-priced from `CourseOffering`, and creates student/guardian/link/registration/invoice/enrollment | SEC-15, R-01, R-03, R-14, R-21 |
| 5.3 | Retire `/enrollment-contracts/full-registration` and simple `POST /enrollments` (or make them call 5.2); remove all `Guid.NewGuid()` placeholders | R-02 |
| 5.4 | Persist `RegistrationApplication`; enrollment created/activated on approval/payment; link invoice items to enrollment; confirm on payment via Outbox | R-10, R-12 |
| 5.5 | Capacity: row lock / seat counter in the transaction; single capacity source (ClassGroup); waitlist without invoice; one waitlist model | R-08, R-13 |
| 5.6 | Partial unique index on active `(tenant, student, class_group)` enrollment | R-09, DB-M2 |
| 5.7 | Enforce `RequirePlacement`, `RequireApproval`, `AllowInstallment`, `AllowDiscount`, registration window, class status, gender policy | R-11, R-25 |
| 5.8 | Field rules per 05 §3: national code optional, guardian required only for minors, keep birth date (Jalali→UTC at boundary), no fabricated fallbacks, explicit rules acceptance | R-15…R-18 |
| 5.9 | Flutter 7-step wizard per 05 §6 with existing-student search + duplicate check; one API call; l10n keys | R-07, R-27, R-29, R-30 |
| 5.10 | Registration must not auto-provision logins with default passwords; invite by OTP | SEC-03, R-06 |

## Phase 6 — Incorrect entity relationships

| # | Fix | Findings |
|---|---|---|
| 6.1 | `GuardianStudentLink`: IsActive/revocation, relationship enum, split permissions, unique + FK + indexes, opt-in defaults (media consent None), soft unlink with audit reason; decide single pickup source (link vs `pickup_authorization`) | 06 §3, M-06 |
| 6.2 | Decide Family/BillingAccount ownership for minors (02-DOMAIN §3) | R-26 |
| 6.3 | Add FKs for the core soft references (enrollment, invoice, attendance, guardian link, app_user.person, profiles, class_group) — with data-quality pre-checks | DB-M2 |
| 6.4 | Payroll attribution to substitute teacher | 09 gap 4 |

> **Status (2026-10-04):** 7.1 partially implemented — see `docs/BUILD-CHECKLIST.md` → «حذف دادهٔ ساختگی و موفقیت دروغین سمت سرور (Rule 11)». Removed the 13 fabricated endpoint groups (incl. the anonymous always-authentic `/certificates/{id}/verify`, i.e. the code half of 0.10) and wired `POST /assessments` (persist), `GET /assessments/report-cards/{studentId}` (real rows + real attendance + active term) and `digital-id-card` (404 + real person/class) to real data. **Already wired earlier:** `/admin/audit-logs` and `/finance/gateways/config` now read real rows. **Round 2 (2026-10-04):** 0.10 closed — `/finance/payroll/teacher/{id}/current` no longer creates/persists a fake payslip (404) and `/finance/payroll/contracts/teacher/{id}` no longer returns a hard-coded-IBAN contract (404); deleted `/contracts/*`, `/assets/*`, `POST /messaging/send`, `/ledger/foreign-currency/*` and `POST /payroll/teachers/generate-payslip` (no clients/tests; real surfaces are `/academic/enrollment-contracts`, `/equipment*`); `/documents/*` and the geofence validator verified real; six unreachable Flutter screens (raffle, excursion, inter-branch, sync conflicts, SMS monitor, instructor benchmark) deleted with their widget tests; the fully hardcoded `GET /academic/students/{id}/report-card` and the fake-success `skillOps` pair (`POST /{id}/skills`, `GET /{id}/skills-matrix`) removed (engine kept with its domain tests). **Still open (Phase 9):** real payslip generation from finalized sessions + contract rates (server currently has no trustworthy path; Flutter's `POST /finance/payroll/generate` points at a non-existent route). **Phase 9 closed (2026-10-04, Round 3):** verification showed `POST /api/v1/finance/payroll/generate` is real — finalized teacher sessions within the period + confirmation state + contract rates from the DB (no client amounts), via `TeacherPayrollCalculator` with payslip persistence — and it already matches the mobile client's route and response contract (`PayrollGenerationTests` covers it). Same pass: `POST /certificates/{id}/revoke` was the last fake-success endpoint and now persists via `Certificate.Revoke` (cache invalidation + `certificate.revoked` webhook; public verify reflects `Revoked`; unknown id → 404). `docs/audit/02-implementation-matrix.md` statuses were re-aligned with the current code.

## Phase 7 — Duplicate / obsolete structures

| # | Fix | Findings |
|---|---|---|
| 7.1 | Remove stub endpoints that fake success (or wire them to persist): documents, placement `/placement/*`, `/contracts/*`, `/assessments`, NFC, geofence, multi-currency, `/assets/*`, messaging send/threads, conflicts, raffle, report builder, roles/audit-log admin stubs, gateway config | 07 §2, 08 §1, M-12 |
| 7.2 | Consolidate duplicate route groups and gateway classes; keep one users prefix | 07 §2 |
| 7.3 | Fix duplicate EF config blocks (Installment filter regression first) | DB-M3 |
| 7.4 | Re-baseline `db/schema.sql` from EF (or mark as design-only) and fix docker-compose init | DB-M4 |
| 7.5 | Document migration baseline procedure; never squash once any environment holds real data; move RLS into a migration | DB-M1 |
| 7.6 | Remove misleading engines that print hard-coded ✅ claims; delete unreachable Flutter screens with their tests after VERIFY | 08 |
| 7.7 | Re-baseline `BUILD-CHECKLIST.md` against the code (≈40 items marked done are missing/stubbed) and fix README claims | 02 §3 |

## Phase 8 — UI / UX access problems

| # | Fix | Findings |
|---|---|---|
| 8.1 | Capability-driven navigation using server permission strings; map all 8 server roles to shells; remove 93 role-string checks; no fail-open default shell | H-24 |
| 8.2 | Remove client-side scoping and tenant-wide preloads (AcademicRepository, StaffRepository static stores); clear all stores on logout | SEC-16, M-19, M-21 |
| 8.3 | Idempotency-Key header on financial/sync POSTs; no auto-retry of non-idempotent requests | M-24 |
| 8.4 | Error/empty states instead of `catch → success(local)` | F §9 |
| 8.5 | l10n: move 4.5k hardcoded strings to ARB with fa/en parity | 02 §2.1 |

## Phase 9 — Teacher payroll

Implement per `09-payroll-readiness.md` §5 (items 1–13), starting with line-item persistence, uniqueness, contract versioning, substitute attribution, payout ledger with idempotency, and removal of fake-data paths.

## Phase 10 — Secondary improvements

- Split `Program.cs` (13.8k lines) into per-module Minimal API endpoint files (AGENTS style rule) — do this **incrementally alongside** Phases 1–5 for the groups being touched, not as a big-bang refactor.
- Replace direct `DateTime.UtcNow` with `IClock` (rule 3); money columns `numeric(18,0)` (DB-M5).
- Real SMS provider and OTP delivery; Serilog/Sentry; CI pipeline; `/version` and `/app/min-version`.
- OPTIONAL RECOMMENDATION: `OrganizationAdmin` role for B2B self-service (not in current spec).

## Phase 7 — Pilot launch & operational hardening (status 2026-09-27)

Done (with evidence in `docs/PRODUCTION-READINESS.md`): fail-fast production configuration; explicit migration step
and pending-migration gate; real readiness probes; correlation ids + JSON logs; webhook retry/dead-letter; payment
environment separation; required gateway master key with rotation; real Kavenegar adapter; persistent storage
volume; Dockerfile/compose repair (schema.sql init conflict); backup + verified restore scripts and drill; CI
workflow; audit sanitizer (3.2); probes/Swagger/CORS (3.4); 13 legacy Flutter failures resolved (2 real UI bugs fixed).

Remaining, in order:

1. **Owner:** revoke/rotate the Firebase service-account key, the 5 LLM keys from `opencode.json`, and every JWT/DB
   secret that ever lived in `appsettings.json`. Then decide on the Git history rewrite (force-push).
2. **Owner/infra:** provision staging and pilot hosts (TLS proxy, backups off-host, uptime and log alerting).
3. **Owner:** Kavenegar account + approved `otp-login` template; verify real OTP delivery on staging.
4. **Business:** select the pilot academy and its accounts; define backup schedule, RPO/RTO and retention (POLICY DECISION REQUIRED).
5. **External:** real SizPay terminal test (§12 procedure); until then no real-money SizPay traffic.
6. Flutter production build (signing, per-environment API URL / Firebase project) and a device test of the payment return.
7. Performance baseline on the pilot host.

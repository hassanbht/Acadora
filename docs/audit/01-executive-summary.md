# 01 — Executive Summary: Acadora Implementation & Access Audit

> Audit date: 2026-09-25 · Commit audited: `8315d75` (branch `main`) · Mode: **read-only** — no production code, schema, permission, API, screen, payroll or registration logic was changed. Only the files in `docs/audit/` were added.
> Scope: backend (`src/backend`, ≈440 endpoints, 131 DbSets), Flutter client (`src/mobile/acadora_mobile/lib`, 223 files), `db/`, `docs/`, `tests/`.

## Documents in this audit

| # | File | Contents |
|---|---|---|
| 01 | this file | Summary, counts, top fixes |
| 02 | `02-implementation-matrix.md` | Authoritative docs, module × feature matrix, checklist claims contradicted by code, tests, AGENTS rule compliance, Flutter screen inventory |
| 03 | `03-authorization-audit.md` | How authz works, role/permission inventory, authorization matrix with data scope, all access/IDOR findings (SEC/H/M/L) |
| 04 | `04-data-scope-audit.md` | Who can currently see what: student, guardian (A/B × child A/B), teacher, receptionist, branch, dropdowns, dashboards, response leakage, search, export |
| 05 | `05-registration-audit.md` | Registration flow vs spec, field requirement table, conditional rules, Registration≠Enrollment, snapshots, duplicates, pricing, recommended 7-step wizard |
| 06 | `06-database-table-audit.md` | Every table classified, schema vs EF drift, relationships, DB findings, delete safety |
| 07 | `07-duplicate-entity-audit.md` | Duplicate entities, duplicate API surfaces, duplicate client components |
| 08 | `08-dead-code-audit.md` | Unused backend/Flutter code with REMOVE/KEEP/REFACTOR/VERIFY |
| 09 | `09-payroll-readiness.md` | What exists for payroll, gaps, backlog |
| 10 | `10-test-scenarios.md` | Fixture and ≈120 concrete test cases (student, guardian, teacher, branch, tenant, finance, registration) |
| 11 | `11-recommended-fix-plan.md` | Phased fix order |

> **Phase 7 status (2026-09-27):** the production-readiness state is tracked in `docs/PRODUCTION-READINESS.md`.
> Phase 7 closed the operational findings (fake readiness probe, swallowed migration failures, implicit production
> migrations, public Swagger / open CORS, exception text in 500s, silent webhook failures, audit payloads with
> `PasswordHash`/`NationalCode` (M-17), non-persistent file storage, the broken Dockerfile/compose init, the default
> gateway-credential key, no SMS provider, no CI). It found the Firebase key **never rotated** and live LLM API keys
> tracked in `opencode.json`; both need owner action at the providers. Pilot status: **BLOCKED** (rotation, staging/pilot
> host, Kavenegar account, pilot tenant, real SizPay terminal).

## A. Executive summary

### What is already complete (real, persisted, broadly working)
Tenant onboarding and provisioning; JWT refresh rotation with device binding; capability-policy plumbing (every endpoint annotated); people CRUD, student 360, timeline, custom fields; academic catalog (Department, Term, Category, Course, Level, CourseOffering); classes, schedule patterns, basic session generation, weekly schedule; server-side attendance mark/confirm/finalize and correction with compensating ledger entries; invoices, items, issue; coupons; manual receipts; Sayad cheques; expenses; CRM leads/activities/convert/scoring; forms and templates; basic workflows; room bookings; B2B2C backend; Iran locale utilities; FCM push; payroll contract/period/generate/approve/pay as a draft; Admin-side screens largely wired (consistent with the known status).

### What is broken
- **Row-level access control does not exist.** Every query is tenant-scoped only. The JWT carries no person or branch identity, so the server cannot restrict a Student/Guardian/Teacher to their own records, and branch managers see all branches.
- **Default end-user roles hold staff capabilities.** Guardian has `students.read`, `finance.read`, **`finance.collect`**; Student has `finance.read`. Parents can list every student with national codes, read every invoice, record payments on any invoice, settle installments without paying, approve their own receipts, top up wallets, create 100 % coupons and mark cheques cleared.
- **Teachers can act on any session** (mark, finalize, substitute, checkout) and rewrite attendance after finalization.
- **Account security:** hard-coded admin backdoor, committed JWT/Firebase/DB secrets, default password `123456` for every auto-created account, account hijack through person creation, manager→owner privilege escalation, unverified anonymous registration.
- **Tenant isolation fails open** (empty tenant ⇒ all rows; app DB role is a superuser so RLS is bypassed; `X-Tenant-Id` header trusted).
- **Registration:** the Flutter app uses the weakest of three server paths — client-set price, fabricated ids, enrollment confirmed without payment/capacity/invoice, two Person records per registration, success shown on failure.
- **Offline attendance** (the only offline feature allowed by rule 11) does not reach the server end to end (wrong client routes, non-GUID command ids, server marks commands "Applied" without applying).
- **Flutter client** filters tenant-wide data on the device, maps managers/receptionists to the wrong shells, has an offline `admin/admin` fallback and simulates payment success.

### What is missing
Branch scoping; person-scoped (`/me`) endpoints; enforcement of guardian-link permissions; persisted Registration entity; capacity locking and unique enrollment index; session-credit grants; real SMS/OTP delivery; import wizard; auto-finalize job; reconciliation; AR/revenue reports; CI; logging; teacher payroll completion (see 09).

### What is dangerous (fix before any further feature work)
SEC-01 admin backdoor · SEC-02 committed secrets (rotate) · SEC-07/08 parents can mark invoices paid (incl. sandbox gateway forcing) · SEC-09/10/11 cross-family financial, personal and child-safety data exposure · SEC-03/04/05/06 account takeover and privilege escalation · SEC-12 any user can download/delete any file · H-20 tenant isolation fail-open.

### What should be fixed first
Phase 0 hot-fixes in `11-recommended-fix-plan.md` (small diffs, no schema change), then the Phase 1 identity/scope foundation (`pid` + `branch` claims, `IAccessScope`, scoped `/me` endpoints, split permissions).

## Finding counts

| Severity | Access & security (03) | Registration (05, not already merged into 03) | Database (06) | **Total** |
|---|---|---|---|---|
| CRITICAL | 16 | 0 (R-01/02/04/05/06 merged into SEC-03/05/06/13/15) | 0 | **16** |
| HIGH | 25 | 13 (R-03, R-07…R-18) | 2 | **40** |
| MEDIUM | 24 | 11 (R-19…R-29) | 5 | **40** |
| LOW | 14 | 3 (R-30…R-32) | 1 | **18** |

Implementation-completeness observations (placeholders, stubs, missing features) are tracked in 02 and are not counted as findings unless they cause a security or data-integrity problem.

## B–K. Where to find each required section

| Brief section | Location |
|---|---|
| B. Implementation status | `02-implementation-matrix.md` §2, §6 |
| C. Authorization findings | `03-authorization-audit.md` §3–§5 |
| D. Data scope findings | `04-data-scope-audit.md` |
| E. IDOR / security findings | `03-authorization-audit.md` §4 (each with endpoint, current, expected, why unsafe, fix, test) |
| F. Registration audit | `05-registration-audit.md` |
| G. Database table audit | `06-database-table-audit.md` |
| H. Duplicate entity audit | `07-duplicate-entity-audit.md` |
| I. Dead code audit | `08-dead-code-audit.md` |
| J. Payroll readiness | `09-payroll-readiness.md` |
| K. Recommended fix order | `11-recommended-fix-plan.md` |

## Final result

```text
ACADORA AUDIT RESULT

Implementation:
~45–55% of Phase 0–2 scope genuinely working; ~35–40% production-ready.
(Precise % not derivable: BUILD-CHECKLIST marks 200/202 items done and
MASTER 569/577, but ≈40 "done" items are missing or stubbed. Estimate is
weighted from ≈431 endpoints (~65–70% real; ~18–20% never persist),
89 Flutter screens (46% unreachable, 15 without a data layer) and
0/6 WEDGE acceptance criteria demonstrably met.)

Critical Findings:
16

High Findings:
40

Medium Findings:
40

Registration:
Needs Major Changes

Authorization:
Needs Major Changes

Database:
13 potentially obsolete tables (orphaned DbSets backing stub endpoints;
   plus 34 schema.sql-only design tables never implemented; 0 proven safe to delete)
15 duplicate entity clusters
14 tables requiring verification

Teacher Payroll:
Not Implemented (a partial draft calculator and payslip flow exist, with fake-data endpoints)
Readiness:
Partially Ready

Top 10 Fixes:
1. Remove the admin login backdoor/auto-seed and rotate + externalize all committed
   secrets (JWT key, Firebase service-account key, DB password, QR/presign secrets). [SEC-01, SEC-02]
2. Strip staff capabilities from default Guardian/Student roles and make offline payment
   recording, receipt approval, cancellation, coupons, cheques and POS staff-only; block
   client-forced sandbox gateway. [SEC-07, SEC-08]
3. Add caller identity (pid + branch claims, IAccessScope) and enforce own / linked
   (GuardianStudentLink flags) / assigned scope on every list, detail and search endpoint;
   add /me endpoints for Student and Guardian. [SEC-09, SEC-10, SEC-11, SEC-16, H-06, H-07]
4. Close account-takeover paths: default passwords, person-creation account hijack,
   manager→owner escalation, unverified anonymous register, deactivated-user login. [SEC-03…SEC-06, H-02]
5. Make tenant isolation fail-closed: strict EF filters, non-superuser NOBYPASSRLS DB role,
   no X-Tenant-Id fallback on authenticated routes, filters on unfiltered tables. [H-20, DB-H2]
6. Lock down "any authenticated user" writes and body-supplied actor ids: storage,
   contracts, form requests, workflows, signatures, push/broadcast, gamification. [SEC-12…SEC-14, H-08, H-09, H-15, H-16]
7. Enforce branch scoping for BranchManager/Receptionist across lists, search, dropdowns,
   analytics. [H-01]
8. Teacher/attendance integrity: session ownership checks, no marks on finalized/cancelled
   sessions or non-enrolled students, finalize concurrency guard, and fix offline attendance
   end to end. [H-03, H-04, H-05, H-21, M-07]
9. Rebuild registration on one server-priced, atomic, idempotent command (Registration ≠
   Enrollment, capacity lock, unique active-enrollment index, course flags enforced,
   confirm on payment) and replace the Flutter 5-tab form with the 7-step wizard. [SEC-15, R-01…R-18]
10. Flutter: remove offline admin fallback, simulated payments and client-side data
   filtering; capability-driven navigation matching server roles; clear stores on logout. [H-22…H-25, SEC-16]
```

**Recommended next implementation phase:**
**Phase 0 + Phase 1 — "Security hot-fix and access-scope foundation."** Ship the Phase 0 hot-fixes (small, schema-free, highest risk reduction; secret rotation needs ops coordination) together with the identity/scope foundation: `pid`/`branch` claims, `IAccessScope`, split staff vs scoped permissions, `/me` endpoints for Student/Guardian, and actor-from-claims. Back it with the automated scenario suite from `10-test-scenarios.md` §0–§4 and §7 running on PostgreSQL with a non-superuser role. Registration (Phase 5) should start only after a `domain-guardian` decision on the conflicting Registration/Enrollment state machines and product hierarchy (05 §0), as AGENTS.md requires. Teacher payroll follows after Phases 0–5.

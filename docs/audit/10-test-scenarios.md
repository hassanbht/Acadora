# 10 — Test Scenarios (Authorization, Data Scope, Registration)

> Audit date: 2026-09-25 · Commit `8315d75`. Each scenario states the **expected** result after fixes and the **current** result observed by code inspection. Finding IDs refer to `03-authorization-audit.md` / `05-registration-audit.md`.
> Existing tests: `tests/backend/Acadora.Api.Tests` (~140 tests, mostly EF InMemory — no RLS) and `Acadora.Domain.Tests` (~300). Authorization tests today: `AuthorizationEnforcementTests.cs` (5 capability tests), `EndpointAuthorizationCoverageTests.cs`, one cross-tenant isolation test. **There are no object-level (IDOR) or relationship-scope tests.** Some existing tests assert broken behaviour (e.g. `OfflineSyncIntegrationTests.PushCommands_SameCommandIdTwice…` expects `appliedCount==1` for a no-op).

## 0. Fixture

Create in one tenant **T1** (and a second tenant **T2** for isolation tests):

| Key | Entity | Notes |
|---|---|---|
| BR1, BR2 | Branch | |
| TA, TB | Teacher users (Person Type=Teacher, AppUser.PersonId set) | TA teaches class C1 (BR1), TB teaches C2 (BR2) |
| C1, C2 | ClassGroup with sessions S1 (C1), S2 (C2) | |
| SA, SB | Student users | SA enrolled in C1, SB enrolled in C2 |
| GA, GB | Guardian users | Link GA↔SA (all flags true); GB↔SB (all flags true) |
| GM | Guardian user "grandparent" | Link GM↔SA with `HasFinancialAccess=false`, `CanPickup=false`, `HasEducationalAccess=true` |
| INV-A, INV-B | Invoices for SA, SB (with installments) | |
| BM1 | BranchManager with `AssignedBranchIds=[BR1]` | |
| RC1 | Receptionist `AssignedBranchIds=[BR1]` | |
| ACC | Accountant | |
| MGR | AcademyManager | |
| OWN | AcademyOwner | |
| FILE-A | Uploaded file owned by SA | |

Run the API against **real PostgreSQL with the production DB role** (not InMemory) for all isolation tests, so RLS behaviour is exercised.

## 1. Authentication & account security

| # | Scenario | Expected | Current | Ref |
|---|---|---|---|---|
| 1.1 | Change admin password; `POST /auth/login {admin, Admin@123456}` | 401 | 200, full perms | SEC-01 |
| 1.2 | Soft-delete `admin`; anonymous login attempt | 401, admin stays deleted | account restored | SEC-01 |
| 1.3 | Sign JWT with committed key for T2 + `perm=users.manage`; `GET /api/v1/users` | 401 | 200 | SEC-02 |
| 1.4 | Create student with national code N; `POST /auth/login {N,"123456"}` | no usable token / forced change | 200 | SEC-03 |
| 1.5 | 50 usernames × password `123456` from one IP | throttled | not throttled | SEC-03 |
| 1.6 | MGR: `PUT /users/{self} {role:"admin"}` | 403 | 200 → Owner on next login | SEC-04 |
| 1.7 | MGR: `POST /users/{OWN}/reset-password` | 403 | 200 | SEC-04 |
| 1.8 | Put a T2 role id into a T1 user's `RoleIds`; login | role ignored | T2 role permissions granted | SEC-04 |
| 1.9 | RC1: `POST /people/guardians {mobile: OWN.username}` | 409 | OWN's roles replaced by Guardian | SEC-05 |
| 1.10 | Deactivated user re-created via person endpoint | 409 | reactivated with old password | SEC-05 |
| 1.11 | Anonymous `/auth/register` with phone of existing Person P (no user) | OTP challenge / 409 | bound to P, P's name returned | SEC-06 |
| 1.12 | Deactivate TA; TA logs in by password and by OTP | 401 | 200 | H-02 |
| 1.13 | Change password; old refresh token | revoked | still valid | L-02 |

## 2. Student isolation (SA vs SB)

| # | Request as SA | Expected | Current | Ref |
|---|---|---|---|---|
| 2.1 | `GET /finance/invoices` | only INV-A | all invoices | SEC-09 |
| 2.2 | `GET /parent/invoices/{INV-B}/receipt` | 403/404 | 200 | SEC-09 |
| 2.3 | `GET /parent/installments?studentPersonId={SB}` | 403 | 200 | SEC-09 |
| 2.4 | `GET /parent/installments` (no param) | own only | all tenant | SEC-09 |
| 2.5 | `GET /cheques` | 403 | 200 all | SEC-09 |
| 2.6 | `GET /academic/classes` | C1 only (or public catalog projection) | C1 + C2 | M-01 |
| 2.7 | `GET /academic/attendance/sessions/today` | own sessions | all | L-09 |
| 2.8 | `GET /academic/safety-alerts` | 403 | 200 all | SEC-11 |
| 2.9 | `GET /academic/leave-requests` | 403/[] | all teachers' requests | H-06 |
| 2.10 | `GET /certificates` and `/certificates/{SB-cert}` | own only / 403 | all / 200 | H-10 |
| 2.11 | `GET /academic/evaluations` (report cards) | own only | all | H-14 |
| 2.12 | `POST /academic/homework/{id}/submit {studentId: SB}` | 403 | 200 | H-14 |
| 2.13 | `GET /storage/download/{FILE-B}`; `DELETE /storage/files/{FILE-B}` | 403 | 200 / file physically deleted | SEC-12 |
| 2.14 | `POST /forms/requests/{own}/approve` | 403 | 200 | SEC-14 |
| 2.15 | `POST /workflows/instances/{id}/transition {IsFinalStep:true}` | 403 | 200 | H-08 |
| 2.16 | `POST /notifications/push {userId: any}` / broadcast | 403 | 200 | H-16 |
| 2.17 | `POST /gamification/points {studentId: SA, points: 1000}` | 403 | 200 | H-15 |
| 2.18 | `GET /academic/events/{id}` | attendee phones masked | phones returned | H-17 |

## 3. Guardian relationship scope

| # | Request | Expected | Current | Ref |
|---|---|---|---|---|
| 3.1 | GA `GET /people/students` | [SA] | all students | SEC-10 |
| 3.2 | GA `GET /people/students/{SB}/360` | 403/404 | 200 incl. national code, invoices | SEC-10 |
| 3.3 | GB `GET /people/students/{SA}/360` | 403/404 | 200 | SEC-10 |
| 3.4 | GA `GET /people/students/{SB}/timeline` | 403 | 200 | H-06 |
| 3.5 | GA `GET /academic/enrollments/{enrollment-SB}/contract` | 403 | 200 with parent signature | SEC-10 |
| 3.6 | GA `GET /academic/enrollment-contracts` | own children only | all contracts with PII | SEC-10 |
| 3.7 | GA `GET /b2c/parents/{GB}/dashboard` | 403 | 200 (GB's children) | H-07 |
| 3.8 | GA `GET /parent/family-overview` | SA only, real balance | first 5 tenant students, fake balances | H-07 |
| 3.9 | GA `POST /parent/installments/{inst-B}/pay` | 403 | 200, installment settled without money | SEC-07 |
| 3.10 | GA `POST /parent/installments/{inst-A}/pay` | must go through gateway (initiate/verify) | settled without money | SEC-07 |
| 3.11 | GA `POST /finance/invoices/{INV-B}/payments {amount: total}` | 403 | 200, INV-B Paid | SEC-07 |
| 3.12 | GA `POST /finance/invoices/{INV-B}/cancel` | 403 | 200 | SEC-07 |
| 3.13 | GA submits receipt then `POST /finance/payments/receipts/{id}/review {IsApproved:true}` | 403 | 200 | SEC-07 |
| 3.14 | GA `POST /wallet/topup {StudentPersonId: SB, amount}` | 403 | 200 | SEC-07 |
| 3.15 | GA `POST /finance/coupons {value:100%}` | 403 | 200 | SEC-07 |
| 3.16 | GA `POST /cheques/{id}/clear` | 403 | 200 | SEC-07 |
| 3.17 | GM (HasFinancialAccess=false) `GET /finance/invoices` / pay INV-A | 403 | 200 (flag ignored) | SEC-09 |
| 3.18 | GM (CanPickup=false) at kiosk pickup for SA | rejected | accepted (list never checked) | H-13 |
| 3.19 | GA `GET` pickup list / digital ID of SB | 403 | 200 | SEC-10 |
| 3.20 | GA `GET /custom-fields/values/{SB}` | 403 | 200 | SEC-10 |
| 3.21 | GA `POST /people/students/duplicate-check {nationalCode: X}` | 403 | returns name | SEC-10 |
| 3.22 | GA `GET /academic/safety-alerts?studentPersonId={SB}` | 403 | 200 | SEC-11 |
| 3.23 | GA `POST /academic/enrollment-contracts/{contract-B}/verify-payment` | 403 | 200 | SEC-13 |
| 3.24 | Multi-child: guardian linked to SA and SB sees both, each governed by its own link flags | per-link | flags ignored | §3 of 04 |
| 3.25 | Flutter: GA opens report-card tab | SA's card only | first card in tenant | SEC-16 |

## 4. Teacher scope

| # | Request as TA | Expected | Current | Ref |
|---|---|---|---|---|
| 4.1 | `GET /academic/classes` | C1 only | C1+C2 | M-01 |
| 4.2 | `GET /classes/weekly-schedule?teacherId={TB}` | 403 | TB's schedule | M-02 |
| 4.3 | `POST /attendance/sessions/{S2}/mark` | 403 | 200 | H-03 |
| 4.4 | `POST /attendance/sessions/{S2}/finalize` | 403 | 200 (credits deducted from C2 students) | H-03 |
| 4.5 | `POST /classes/sessions/{S2}/substitute {substituteTeacherId: TA}` | 403 | 200 (payroll effect) | H-03 |
| 4.6 | `POST /classes/sessions/{S2}/attendance/{SB}/checkout` | 403 | 200 | H-03 |
| 4.7 | `POST /attendance/sessions/{S1}/mark {studentPersonId: SB}` (not enrolled in C1) | 400 | 200 | H-04 |
| 4.8 | Finalize S1, then `/mark` change Present→Absent | 409 | 200, ledger drift | H-04 |
| 4.9 | Mark on a cancelled session | 409 | 200 | H-04 |
| 4.10 | Two concurrent finalize calls on S1 | one debit per student | possible double debit | M-07 |
| 4.11 | RC1 `/attendance/sessions/{S1}/confirm {teacherPersonId: TA}` | 403 | 200 (spoofed confirmation) | H-05 |
| 4.12 | TA grades/deletes a report card of C2 | 403 | 200 (physical delete) | H-14 |
| 4.13 | TA `GET /academic/safety-alerts` | S1-related only | all | SEC-11 |
| 4.14 | TA `GET /finance/payroll/teacher/my-payslips` | own only | own only ✔ | – |
| 4.15 | TA `GET /finance/invoices` | 403 | 403 ✔ | – |
| 4.16 | TA `POST /sync/commands` with mark for S2 | rejected | "Applied" (and nothing written) | H-21 |
| 4.17 | TA generates QR for SB | 403 | 200 | H-12 |
| 4.18 | TA approves a parent's leave/make-up request | 403 | 200 | H-25 |

## 5. Branch isolation

| # | Request as BM1 (BR1) | Expected | Current | Ref |
|---|---|---|---|---|
| 5.1 | `GET /academic/classes?branchId={BR2}` | 403/empty | C2 returned | H-01 |
| 5.2 | `GET /people/students` | BR1 students only | all | H-01 |
| 5.3 | `GET /admin/branches/{BR2}/rooms`; `DELETE` a BR2 room | 403 | 200 | H-01 |
| 5.4 | `GET /analytics/*` | BR1 aggregates | tenant aggregates | H-01 |
| 5.5 | Branch switcher / teacher dropdown | BR1 only | all | H-01 |
| 5.6 | RC1 `GET /finance/invoices` | BR1 only | all | H-01 |
| 5.7 | BM1 search students by name of a BR2 student | not found | found | H-01 |

## 6. Tenant isolation

| # | Scenario | Expected | Current | Ref |
|---|---|---|---|---|
| 6.1 | Anonymous request without `X-Tenant-Id` to any anonymous endpoint that queries tenant data (certificate lookup, landing page) | tenant required / no cross-tenant rows | cross-tenant rows | H-20 |
| 6.2 | Anonymous request with `X-Tenant-Id: T2` | only allow-listed endpoints honour header | honoured everywhere without `tid` | H-20 |
| 6.3 | App DB role, no `app.tenant_id`: `SELECT count(*) FROM "Persons"` | 0 | all rows (superuser) | H-20 |
| 6.4 | Background job with empty tenant context reads entities | explicit tenant or deny | all tenants visible | H-20 |
| 6.5 | T1 token `GET /people/students/{T2-student}/360` | 404 | 404 ✔ (global filter with tid set) | – |

## 7. Finance integrity

| # | Scenario | Expected | Current | Ref |
|---|---|---|---|---|
| 7.1 | Production env: initiate `{gateway:"SANDBOX"}` then verify `{apiKey:"SANDBOX"}` | rejected, invoice unpaid | invoice Paid | SEC-08 |
| 7.2 | Initiate with `callbackUrl: https://evil` | server-defined callback | client value used | SEC-08 |
| 7.3 | Initiate with `amountRials` ≠ invoice remaining | server amount | client amount | SEC-08 |
| 7.4 | Replay `POST /finance/invoices/{id}/payments` with same Idempotency-Key | single payment | key optional | M-10 |
| 7.5 | Repeat `POST /finance/refunds` | single refund | double | M-10 |
| 7.6 | Record payment on cancelled invoice | 409 | ledger credit written | SEC-07 |
| 7.7 | `GET /payments/callback?code=<script>alert(1)</script>` | encoded | script executes | H-11 |
| 7.8 | `GET /finance/payroll/teacher/{id}/current` twice | no writes | fabricated payslip persisted | H-18 |
| 7.9 | Apply same coupon twice to one invoice | rejected | applied twice | R-22 |
| 7.10 | Teacher → student invoice | 403 | 403 ✔ | – |
| 7.11 | Student A → Student B invoice | 403 | 200 | SEC-09 |
| 7.12 | Guardian A → Child A invoice (HasFinancialAccess) | 200 | 200 ✔ | – |

## 8. Registration

| # | Scenario | Expected | Current | Ref |
|---|---|---|---|---|
| 8.1 | Full-registration with `finalPayableRials: 0` | server-computed price | 0 stored, Confirmed | R-01 / SEC-15 |
| 8.2 | Full-registration without `classGroupId` | 400 | enrollment with random class id | R-02 |
| 8.3 | Flutter registration of one child | 1 student Person | 2 Persons | R-03 |
| 8.4 | Server error during Flutter registration | error shown | success shown | R-03 |
| 8.5 | Two parallel registrations for last seat | one enrolled, one waitlisted | both enrolled | R-08 |
| 8.6 | Same student + same class twice (any path) | 409 (DB unique index) | allowed on paths A/C | R-09 |
| 8.7 | Same student, same course, different term/class | allowed | allowed ✔ | R-09 |
| 8.8 | Course with `RequirePlacement=true`, no placement | PlacementRequired | enrolled | R-11 |
| 8.9 | Course with `RequireApproval=true` | PendingApproval | Confirmed | R-11 |
| 8.10 | Full class | Waitlisted, **no invoice** | invoice + contract issued | R-13 |
| 8.11 | Pay wizard invoice in full | enrollment Confirmed | stays PendingPayment | R-12 |
| 8.12 | Double-tap submit (retry) with same Idempotency-Key | one registration | duplicates | R-14 |
| 8.13 | Adult student without guardian | allowed | UI blocks | R-16 |
| 8.14 | Minor (age < 18) without guardian | blocked | allowed server-side | R-16 |
| 8.15 | Student without national code | allowed | blocked (UI + path A) | R-15 |
| 8.16 | Birth date entered | stored in `Person.BirthDateUtc` | discarded | R-17 |
| 8.17 | Existing student selected | no re-typing, no new Person | re-created | R-29 |
| 8.18 | Duplicate (same mobile+name) new student | "use existing / create new" prompt | silently created | R-07 |
| 8.19 | Change course price after registration | enrollment/invoice unchanged | unchanged ✔ (snapshot fields) | R-19 |
| 8.20 | Student token opens registration wizard | hidden + 403 | reachable in app | H-24 |

## 9. Automated test implementation guidance

1. Add an `AuthzScenarioFixture` (real Postgres via Testcontainers, **non-superuser** app role) that seeds §0.
2. Generate a parameterised theory per (role × endpoint × own/foreign id) from the endpoint inventory; assert 403/404 for foreign ids and scoped counts for lists.
3. Add a guard test that fails when a new endpoint with an `{id}` route or a list route lacks a registered scope policy (mirrors `EndpointAuthorizationCoverageTests`).
4. Replace tests that assert broken behaviour (offline sync no-op) once fixed.
5. Flutter: widget tests must stop injecting `sample*` data for screens under test and instead mock repositories returning scoped server responses.

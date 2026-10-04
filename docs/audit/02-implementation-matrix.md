# 02 — Implementation Matrix & Spec Compliance

> Audit date: 2026-09-25 · Commit `8315d75` · Read-only. Sources of truth used: AGENTS.md, docs/02-DOMAIN-MODEL.md, docs/04/05/07/09/14 module specs, docs/Acadora – Data & Form Specification.md, BUILD-CHECKLIST.md (status claims verified against code).

Paths are relative to `D:\Project\Acadora\`. `P.cs` means `src/backend/Acadora.Api/Program.cs` (13,853 lines). `MFE.cs` means `src/backend/Acadora.Api/Endpoints/ManagementAndFinanceExtensions.cs`. **Update (2026-10-04, Round 2):** rows below were re-verified against the current code; endpoints/screens retired since the audit are marked "(removed 2026-10-04)". `P.cs` line numbers have shifted as the file shrank from ~13,853 to ~13,500 lines.

---

## 1. Which documents are authoritative

| Doc | Role | Verdict |
|---|---|---|
| `AGENTS.md` (11 rules) | Governing rules. `GEMINI.md` is a copy of it. | **Authoritative for rules.** README lists only 10 rules and leaves out rule 11 (online-only except attendance). |
| `docs/02-DOMAIN-MODEL.md` | Calls itself the "source of truth for the domain model". It defines Family/BillingAccount, Person≠User, the state machines, I-1..I-17 and the events. | **Authoritative for invariants.** The code diverges from it in many places (see below). |
| `docs/04,05,07,09,14` | Attendance, finance, offline-sync, security and PayPing specs | Authoritative module specs |
| `docs/Acadora – Data & Form Specification.md` (v1.0, 27 modules) | Form, field and entity spec for a generic academy (Department, CourseOffering, Registration, Custom fields) | **Authoritative for forms and fields.** It is the newer layer: the BUILD-CHECKLIST sections "منطبق بر Data & Form Specification" (lines 248+) implement it. |
| `docs/BUILD-CHECKLIST.md` | Backlog/status. Revised in place many times (entries dated 1405/06/10–22) with honest "claimed [x] was false" notes. Last touched in commit `80cf95e` on 2026-09-23. | **The most current status record, but unreliable.** Items are marked `[x]` even where their own note says PARTIAL or not done (examples in §3). |
| `docs/MASTER-BUILD-CHECKLIST.md` | Product-scope checklist written as a Codex prompt. 569 `[x]`, 8 `[ ]` (the 7 OUT items plus "Smart Scheduling"). | **Scope inventory only.** The ticks are wholesale; there is no evidence behind each item. |
| `docs/implementation_plan-final.md` | States that "all 1,138 MASTER checkboxes are unticked". It references `c:/Kplus_Project/...` and quotes 317 endpoints / 347 tests. | **Obsolete.** It contradicts the current MASTER file (569 `[x]`). |
| `docs/WEDGE-12-WEEKS.md` | Execution plan for the 12-week wedge. All 6 acceptance criteria are `[ ]`. | Authoritative for MVP acceptance. It contradicts BUILD-CHECKLIST P1-082 ("Pilot deployed [x]"). |
| `README.md` | Claims "Golden Master v1.0.0", "248/248 tests", `.github/workflows/ci.yml` | **Inaccurate.** `.github/workflows/` is empty. The test counts differ from the checklist's own figures (315 / 347 / 476 / 487). |
| `Document/Archive/**` (≈40 `implementation_plan*` files, filesV01–v04, txt dumps) | Historical | **Obsolete.** Ignored except to confirm lineage. |

### Conflicts between documents
1. **Billing owner.** 02 §3 requires `BillingAccount{owner_type: Family|Student|Organization}` and a `Family` aggregate. Data&Form §4 puts Finance under Student. In the code, `BillingAccount.OwnerPersonId` exists (`Acadora.Modules.Finance/Domain/FinanceEntities.cs:71-76`) but **there is no `Family` entity** anywhere, and invoices carry `StudentPersonId`.
2. **Enrollment states.** 02 §4.2 requires Trial states (TrialRequested…Renewed, Suspended). The code has `PendingPayment|Confirmed|Waitlisted|Cancelled|Transferred|Dropped|Completed` (`Acadora.Modules.Academic/Domain/EnrollmentAndPlacement.cs:19-28`), so the Trial funnel (the "key ICP metric") is absent. Data&Form adds a separate `Registration` entity; the code has none (the wizard is a single endpoint).
3. **Session states.** 02 has Started/AttendanceOpen/AttendanceFinalized/Closed/CancelledByTeacher/CancelledByAcademy. The code has `Scheduled|InProgress|Held|Finalized|Cancelled|Rescheduled` (`Attendance.cs:6-14`). AttendanceStatus lacks Pending/LeftEarly/Cancelled (`Attendance.cs:16-23`).
4. **Order of teacher confirmation.** BUILD-CHECKLIST P1-027a and 16-FEATURE-CATALOG say confirmation happens *after* Finalize and gates Payroll. The code *requires* confirmation *before* Finalize (`P.cs:5176-5184`).
5. **OUT scope vs code.** 01-SCOPE lists online classrooms as OUT, and MASTER marks "Online Classroom" `[ ]`. Yet commit `5a20948` ("Phase 25: Interactive Online Classrooms") added `/api/v1/online-classrooms` (`P.cs:9894`), `/tenant/settings/online-classroom` (`MFE.cs:401`) and Flutter `features/online/*`, including `OnlineClassroomScreen`, which is routed in the shells.
6. **Schema source of truth.** 02 says `db/schema.sql` must mirror the model. The deployed schema comes from EF (single squashed migration `Acadora.Infrastructure/Migrations/20260924211851_init.cs`) with PascalCase columns (`"TenantId"`). `db/schema.sql` (67 tables, snake_case, `EXCLUDE USING gist` at lines 258/264) is not what runs, and EF has no exclusion constraint. That leaves two drifting schemas. I-11 (room/teacher overlap enforced in the DB) is not enforced.
7. **Rule count.** AGENTS/GEMINI have 11 rules; README has 10.

---

## 2. Implementation matrix

Status legend: IMPLEMENTED / PARTIAL / BROKEN / PLACEHOLDER (returns hardcoded or fake data) / UNUSED (code with no caller) / DUPLICATED / MISSING / UNCLEAR.
Scale: about 431 `Map*` endpoints (386 in P.cs, 40 in MFE.cs, 5 in StorageEndpoints) across roughly 110 route groups. About 75–80 endpoints never touch `AppDbContext` and return static or echoed data (heuristic: 99 raw hits including false positives).

### 2.1 Platform, tenancy, auth

| Module | Feature | Expected (spec) | Implemented (evidence) | Status | Problems |
|---|---|---|---|---|---|
| Tenancy | Tenant context from JWT | 09, P0-014 | `Middleware/TenantMiddleware.cs:21-29` | **BROKEN (security)** | Falls back to the **client-supplied `X-Tenant-Id` header** when there is no JWT claim, so anonymous callers can choose a tenant. |
| Tenancy | EF global query filters | I-1 | `Infrastructure/Persistence/AppDbContext.cs:299,310,323…` (110 filters for 118 DbSets) | **BROKEN (fail-open)** | The filter is `_tenantContext.TenantId == Guid.Empty \|\| x.TenantId == …`. With no tenant (anonymous caller or background job) **every tenant's rows are visible**. About 8 DbSets have no filter. |
| Tenancy | Postgres RLS | P0-015/016, I-1 | Applied at startup `P.cs:13269-13298`; interceptor `PostgresTenantCommandInterceptor.cs:29-42` | **PARTIAL** | Policies exist, but the app connects as a superuser (`appsettings.json:11` = `postgres`; the checklist note on P0-016 admits `BYPASSRLS`), so RLS is bypassed in real traffic. The interceptor uses session-level `SET` (not `SET LOCAL`) and skips when the tenant is empty. Pooled-connection reset behaviour is UNCLEAR. |
| Tenancy | Onboarding / provisioning | P0-028 | `/api/v1/platform/tenants/onboard` `P.cs:759-797` → `TenantDatabaseProvisioner` | IMPLEMENTED | Anonymous and rate-limited per mobile number only. |
| Tenancy | Tenant settings GET | Data&Form M01 | `P.cs:799-831` | PARTIAL / PLACEHOLDER | Falls back to a hardcoded "آموزشگاه نمونه" object (`P.cs:819-830`). |
| Branches / rooms | CRUD, transfer | P1-010, P3-008 | `/admin/branches` `P.cs:871`, rooms `P.cs:994`, transfer `P.cs:9372` | IMPLEMENTED (CRUD) / PLACEHOLDER (multi-branch) | `/finance/multi-branch/transfer-student` echoes the DTO, and `/inter-branch-ledger` is a static list (`P.cs:12869-12891`). |
| Auth | Password login | — | `P.cs:328-414` | **BROKEN (backdoor)** | `admin` with password `admin` or `Admin@123456` is accepted **regardless of the stored hash** (`P.cs:374-377`). Admin lockout is 100 attempts (`P.cs:340`). A missing or soft-deleted admin is auto-restored or **re-seeded on login** (`P.cs:352-368`). |
| Auth | OTP send/verify | P0-025 | `P.cs:416-542` | **BROKEN in prod** | `IIranSmsGateway` is registered as `MockIranSmsGateway` (`P.cs:64`), so the SMS is never sent. The mock is a singleton that keeps **every OTP code in memory forever** (`IranSmsGateways.cs:54-69`). Codes come from `Random.Shared` (not a CSPRNG, `P.cs:431`). A phone is resolved to the *first* Person across all tenants (`P.cs:521-525`). |
| Auth | Refresh rotation and reuse detection, device binding | P0-026/029 | `IssueRefreshToken` `P.cs:307-314`; refresh `P.cs:~680-739` | IMPLEMENTED | Access token lasts 8h. The JWT key falls back to a hardcoded default (`P.cs:163`). Issuer and audience are not validated (`P.cs:173-174`). |
| Auth | Public self-register | — | `P.cs:544-677` | **BROKEN** | Attaches the new user to the **first active tenant in the DB** (`P.cs:586-587`). |
| Auth | WebAuthn | — | `P.cs:9942-9972` | PLACEHOLDER | No persistence. |
| RBAC | Capability policies | P0-027 | `Authorization/CapabilityAuthorization.cs`; guard test `EndpointAuthorizationCoverageTests.cs` | PARTIAL | About 13 `TODO(authz)` mappings (`P.cs:3891,6350,6635,6920,7042,7753,8826,8892,9821,9891,10851,11123,11472`). **The default Guardian role holds `StudentsRead`, `FinanceRead` and `FinanceCollect`** (`Modules.Core/Domain/AppRole.cs` "Guardian" block). Combined with the absence of object-level checks, a parent can list all students, record invoice payments (`P.cs:5677`), cancel invoices (`P.cs:5767`), approve card receipts (`P.cs:6256`), mark any installment paid without paying (`P.cs:10126`, `P.cs:5826`) and top up wallets (`P.cs:9140`). |
| RBAC | Roles list / create | Data&Form | `P.cs:1108-1140` | PLACEHOLDER | GET returns freshly built default roles, not DB roles. POST creates a role but **never saves it**. |
| Users | CRUD | — | `MapUserEndpoints` `P.cs:1579-1580` | IMPLEMENTED (not deep-checked) | Mapped twice (`/users` and `/admin/users`), so DUPLICATED. |
| Audit | Interceptor | P0-030 | `Infrastructure/Persistence/AuditSaveChangesInterceptor.cs:23-32,118+` | PARTIAL | Serialises **all scalar properties**, including `AppUser.PasswordHash` and `Person.NationalCode`, into the audit log, which is readable over the API. Physical deletes are logged as "SoftDelete" (line 89). |
| Audit | `/admin/audit-logs` | — | `P.cs:1585-1593` | PLACEHOLDER | Two hardcoded sample rows. The real reads are `/audit/logs` (`P.cs:8420`) and `/security/audit-vault/alerts`, which is static (`P.cs:12895`). This makes three audit surfaces, so DUPLICATED. |
| Storage | IFileStorage, presigned URLs | P0-035 | `Endpoints/StorageEndpoints.cs`; `LocalStorageAdapter.cs`; tests | PARTIAL | Local disk only. No MinIO/ArvanCloud S3 adapter, although P0-035 promises one. |
| Locale | Jalali, normaliser, national ID, IBAN | P0-012/013, 08 | `/api/v1/locale/*` `P.cs:8316-8395`; SharedKernel; `Phase14IranLocaleTests` | IMPLEMENTED | `JalaliCalendarHelper` still exists as a wrapper. |
| l10n | fa source, en parity, no hardcoded strings | AGENTS (Flutter) | `lib/l10n/app_fa.arb` and `app_en.arb`: 35 keys each, 0 diff | **BROKEN (rule)** | Parity holds only because there are 35 keys. **4,352 Persian string literals** in `lib/**/*.dart`; `AppLocalizations` is used at 2 call sites. |

### 2.2 People

| Module | Feature | Expected | Implemented | Status | Problems |
|---|---|---|---|---|---|
| Students | CRUD, search, 360 view, timeline, duplicate check | P1-001, Data&Form M10 | `/people` `P.cs:1596-2468`; duplicate check `P.cs:1795`; `StudentAndGuardian360ApiTests` | IMPLEMENTED | Trigram search and the <200ms target: UNCLEAR (no index evidence in EF). |
| Students | Merge duplicates | P1-006 | detection only | PARTIAL | No merge endpoint. |
| Students | Import Wizard Excel/CSV | **P1-005 [BLOCKER]** | `Modules.Core/Domain/ExcelImportWizardService.cs:30` | **UNUSED / MISSING** | No endpoint or UI references it. The checklist marks it `[x]`. |
| Guardians | Multi-guardian links, permissions | P1-002, M11 | `/people/students/{id}/guardians` `P.cs:1946-2055` | PARTIAL | `user_person_link` was never built (the checklist admits this). Unlink was a **physical delete** — now a soft delete (2026-10-04, Rule 4 resolved). No Family aggregate. |
| Pickup | Authorised persons, verify | P2-035 | `P.cs:10639-10710` | IMPLEMENTED (backend) | Flutter `ChildPickupManagementScreen` is **unrouted** (UNUSED). |
| Teachers / staff | Profiles, contracts, leave | P1-003 | `/people/teachers`, `/people/staff`, leave `P.cs:3927` | IMPLEMENTED | — |
| Staff time | Clock in/out → hours | P2-036 | `/access/staff/clock` `P.cs:8759-8770` | **PLACEHOLDER** | Clock-out is invented as `clockIn + 8h35m` ("sample 8.5 hours"). |
| Custom fields | Definitions and values | Data&Form M26 | `/custom-fields` `P.cs:6718` | IMPLEMENTED | — |

### 2.3 Academic

| Module | Feature | Expected | Implemented | Status | Problems |
|---|---|---|---|---|---|
| Catalog | Department, Term, Category, Course, Level, CourseOffering | P1-010, Data&Form M03–07 | `/academic` `P.cs:2469-3310`; `EducationalHierarchyApiTests` | IMPLEMENTED | — |
| Classes | CRUD, patterns, status | P1-011 | `/academic/classes` `P.cs:3311-3893` | IMPLEMENTED | `MapDelete` exists (`P.cs:3503`); soft-delete not verified, so UNCLEAR. |
| Sessions | Generator + holidays + conflicts | P1-012/013/014 | `P.cs:3657` (generate), `P.cs:2801-2830` (holidays) | PARTIAL | Student and capacity conflicts are incomplete. No official Iranian calendar import (checklist admits). No DB exclusion constraint (I-11). |
| Sessions | Cancel / reschedule | P1-015 | `P.cs:3724, 3779` | PARTIAL | Session-credit effect on cancel is not evidenced. |
| Scheduling | Weekly calendar | P1-017 | `P.cs:3831` | IMPLEMENTED | — |
| Scheduling | Smart slot suggestion | AI phase | `/academic/scheduling/suggest-slots` `P.cs:10503` | IMPLEMENTED (heuristic) | Flutter `SmartScheduleOptimizerScreen` is unrouted. |
| Registration | Wizard (student → guardian → class → capacity → invoice → contract) | Data&Form M12 | `/academic/enrollments/wizard` `P.cs:4367`; `RegistrationWizardApiTests` (1 test) | IMPLEMENTED | A second path, `/academic/enrollment-contracts/full-registration` (`P.cs:12027-12095`), invents `studentPersonId`, `classGroupId` and `courseId` with `Guid.NewGuid()` when they are missing (`P.cs:12083-12088`), creating orphan enrollments. DUPLICATED/BROKEN. |
| Enrollment | Capacity, waitlist | P1-016, P2-029 | enrollments `P.cs:4169`; `/waitlist` `P.cs:8894` | PARTIAL | Trial states missing (conflict #2). No automatic waitlist-notification job. |
| Placement | Test bank, auto-score | P2-041 | `/academic/placements` (DB); `/placement/*` **(removed 2026-10-04)** | IMPLEMENTED | The hardcoded `/placement/tests` + `/submit` endpoints were deleted; the DB-backed `/academic/placements` flow remains. |
| Contracts | Digital enrollment contract, sign | P2-026 | `/academic/enrollments/{id}/contract/sign` (real); `/contracts/*` **(removed 2026-10-04)** | IMPLEMENTED | The fake `/contracts/*` group (random-ID signature) was deleted in Round 2; only the real signing flow remains. |
| Makeup | Request, approve, book | P2-028 | `P.cs:10159-10270` | PARTIAL | No `MakeupCredit` with `expires_at` (I-8). The Flutter `MakeupBookingScreen` uses hardcoded sessions and is unrouted. |
| Homework / assignments | Create, submit, grade | — | `/academic/homework` `P.cs:10849`; `/academic/assignments` `MFE.cs:498` | DUPLICATED, IMPLEMENTED | Assignment delete was a **physical delete** — now a soft delete returning real 404 for unknown ids (2026-10-04, Rule 4 resolved). |
| Evaluations / report cards | Report card, skills | P2-042 | `/academic/evaluations` `MFE.cs:871-1050` (DB); `/assessments` `P.cs:7751-7806`; `/academic/students/{id}/report-card` `P.cs:12279`; skills **(removed 2026-10-04)** | DUPLICATED resolved; `/assessments` now real | `POST /assessments` persists (`StudentAssessment`). `GET /assessments/report-cards/{id}` computes from real assessments + attendance for the active term (404 without data). The hardcoded `GET /academic/students/{id}/report-card` and the unpersisted skills group were deleted in Round 2. Evaluation delete was a **physical delete** — now a soft delete with real 404 (unknown id) and 400 (non-GUID id) instead of the former fake 200 (2026-10-04, Rule 4 resolved). No PDF on the server; Flutter has the `pdf` package. |
| Certificates | Issue, verify via QR | P2-029e/043 | `/certificates` (issue; `/verify/{code}` anonymous, real DB); `/public/certificates/{no}` | IMPLEMENTED (revoke fixed 2026-10-04) | The always-authentic anonymous `GET /certificates/{id}/verify` was removed in Round 1. `POST /{id}/revoke` now persists via `Certificate.Revoke` (was a fake 200), invalidates the cache, fires `certificate.revoked`, and public verify reflects `Revoked`. Covered by the `CertificateRevoke_*` API tests. |
| Events / workshops | Events and registration | P2-029c | `/academic/events` `P.cs:13450`; `/academic/workshops` `P.cs:11192`; event types `MFE.cs:772-808` | PARTIAL | Event types are static and in-memory (`MFE.cs:774-808`). Workshops duplicate events. Flutter `WorkshopsAndEventsScreen` is unrouted and has no data layer. |
| Excursions | Consent | — | — **(removed 2026-10-04)** | RESOLVED | The static excursion-consent endpoint and the unrouted `ExcursionConsentScreen` were deleted. |
| Gallery / portfolio | Teacher approval + consent gate | P2-029d, I-9 | `/academic/gallery` `P.cs:11373`; `/exhibition` `P.cs:8989` | PARTIAL | No `StudentWork`/`MediaConsent` entity (a `CanConsentMedia` flag on the guardian link is used instead). The `gallery_enabled` feature flag (I-17) is not evidenced. |
| Gamification | Points, badges, rewards | — | `/gamification` (DB) | IMPLEMENTED | The fake `/gamification/raffle/spin` and the unrouted `RewardRaffleWheelScreen` were removed in Round 2. |
| Online classroom | — | **OUT of scope** | `P.cs:9894-9940`; `MFE.cs:401`; Flutter `features/online` | PLACEHOLDER / OBSOLETE | Out of scope and not persisted. |

### 2.4 Attendance

| Module | Feature | Expected | Implemented | Status | Problems |
|---|---|---|---|---|---|
| Attendance | Today, mark, quick-mark | P1-020 | `/academic/attendance/sessions/today`, `/mark`, `/quick-mark-all` `P.cs:4908-5132` | IMPLEMENTED (server) | — |
| Attendance | Teacher confirmation | P1-027a | `P.cs:5133-5165` | IMPLEMENTED | Order is inverted relative to the spec (conflict #4). |
| Attendance | Finalize → credit consumption | P1-046, I-5, rule 6 | `P.cs:5166-5278` (adds a −1 `SessionCreditLedgerEntry` for Present/Late) | PARTIAL | Written inline, not through a consumer of `attendance.session.finalized` (the only domain event, `Attendance.cs:221`; the outbox forwards it to webhooks only). No idempotency or concurrency guard. The ledger is keyed by student + class, not enrollment. |
| Attendance | Correction | P1-024, I-7 | `P.cs:5279-5378` | PARTIAL / **violates I-7** | `record.Update(...)` mutates the finalized record (`P.cs:~5316`). The credit rule is inconsistent with finalize (MakeupScheduled counts as attended here). |
| Attendance | Auto-finalize job, teacher reminder | P1-023 | only `ScheduledReminderBackgroundService` and `OutboxProcessorBackgroundService` are registered (`P.cs:211-212`) | **MISSING** | No auto-finalize logic anywhere. |
| Offline sync | `POST /sync/commands` | P1-037, 07 | `P.cs:8215-8276` + `Modules.Core/Domain/OfflineSyncEngine.cs:18-59` | **BROKEN** | The engine returns `Applied` for every command **without writing any attendance** (`OfflineSyncEngine.cs:54-58`). "attendance.finalize" is also only "Applied" (no finalize). Only the log row is saved. |
| Offline sync | Flutter outbox | P1-036 | `lib/features/attendance/data/attendance_repository.dart`, `lib/core/sync/offline_sync_engine.dart`, `/api/v1/sync/commands` | **FIXED (Rounds 1–2)** | (a) The client posts to `/sync/commands` with the server's real routes; (b) commandId is a real GUID; (c) the server applies attendance commands via `OfflineAttendanceCommandHandler` with a persistent, idempotent, race-safe `sync_command_log`; (d) 404 is no longer treated as "offline success". |
| Offline sync | Pull with cursor | P1-038 | `P.cs:8278-8313`; `SyncChangeFeed.Add` only in finalize and correct | PARTIAL | — |
| Offline sync | Conflict UI / hub | P1-039, rule 7 | `/api/v1/sync/conflicts/*` **(removed 2026-10-04)** | RESOLVED | The fake static conflict hub was deleted; `/sync/commands` returns per-command `Conflict` status from the real handler, and the unrouted `OfflineConflictResolutionScreen` was removed from Flutter. |
| Offline sync | Drift scope | rule 11 | `lib/core/database/app_database.dart:11-107` | PARTIAL / rule violation | `LocalUsers` and `LocalEquipmentAssets` tables go beyond attendance. |
| Kiosk / QR | Dynamic TOTP QR, device binding | P2-032/033 | `P.cs:8596-8760` | **BROKEN (security)** | TOTP secrets are **global string constants** (`"dynamic-qr-student-secret"`, `"dynamic-qr-kiosk-user-secret"`, `P.cs:8598, 8622`), so anyone can forge tokens for any user. |
| NFC | Bind, scan | P3-004 | `P.cs:9489-9535` | PLACEHOLDER | Bind is not persisted. Scan checks against a hardcoded sample card (`P.cs:9519-9524`). |
| Safety alerts | Absent without notice | 13, SafetyMonitor | `/academic/safety-alerts` `P.cs:5379` | PARTIAL | Generation trigger UNCLEAR. |
| Private sessions | Geofence | — | `P.cs:9561` | PLACEHOLDER | Not persisted. |

### 2.5 Finance

| Module | Feature | Expected | Implemented | Status | Problems |
|---|---|---|---|---|---|
| Ledger | account_ledger append-only, balance = last balance_after | P1-045, I-6, I-13 | `FinanceEntities.cs:71-200` (private setters) | PARTIAL | Immutable in C#, but no DB grant or trigger. `SessionCreditLedgerEntry` has public setters and no `balance_after` (`AppDbContext.cs:33-43`). No reconciliation job for I-13. `/system/integrity/verify-ledgers` verifies an **empty list** (`P.cs:9743-9756`), so it is a PLACEHOLDER. |
| Invoices | Create, items, issue, gapless numbering | P1-047 | `P.cs:5445-5580`; `/finance/invoices/{id}/receipt` `MFE.cs:849` | IMPLEMENTED | — |
| Installments | Plan, pay | P2-015 | `P.cs:5580, 5800-5870, 10106-10157` | **BROKEN** | `/finance/installments/{id}/pay` marks the installment and the invoice paid **without a payment, ledger entry or idempotency** (`P.cs:10126-10156`). `/parent/installments/{id}/pay` credits the ledger with no gateway charge and uses `IdempotencyKey ?? NewGuid` (`P.cs:5826-5868`). These are duplicate paths. Late fee: UNCLEAR. |
| Discounts / coupons | Coupon, sibling, prepay | P2-016 | `/finance/coupons` `MFE.cs:134-340`; `P.cs:5620-5676` | IMPLEMENTED | Prepayment and multi-course discounts: UNCLEAR. |
| Payments | Cash, card-to-card receipt review | P1-048 | `P.cs:6220-6316` | IMPLEMENTED | FinanceCollect, which Guardians hold, lets a parent approve their own receipt. |
| Gateway | PayPing initiate/verify, idempotent settle | P1-049, 14 | `P.cs:5934-6187`; `Infrastructure/Services/PayPingPaymentGateway.cs` | PARTIAL | Infrastructure `IPaymentGateway` is bound to **`PayPingSandboxPaymentGateway`** (`P.cs:146`). There are four gateway classes across two interfaces (`Adapters.cs:24`, `Services/PayPingPaymentGateway.cs:12`, `Finance/Domain/Gateways/PayPingGateway.cs`, `PayPingSandboxGateway.cs`), so DUPLICATED. The callback (`P.cs:6188`) only renders HTML. |
| Gateway | ZarinPal | 08 | `Infrastructure/Services/ZarinPalPaymentGateway.cs` | **UNUSED** | 0 references in the API. |
| Gateway | Tenant BYOG config, encrypted | P0-038b | `/finance/gateways/config` `P.cs:5900-5920` | **PLACEHOLDER** | `TenantPaymentConfig` has **no DbSet** and is never saved. `ApiKeyEncrypted = cleanKey` is plaintext (`Finance/Domain/PaymentGatewayEntities.cs:~86`). `/gateways/test` calls the sandbox with `"SAMPLE-KEY"` and always reports success (`P.cs:5922-5931`). |
| Refunds | Refund plus reversal | P2-020 | `P.cs:6376-6440` | PARTIAL | No approval workflow (checklist admits). |
| Wallet | Top-up, pay invoice, refund | P2-018 | `/wallet/*` `P.cs:9125-9210` | PARTIAL / BROKEN | `pay-invoice` debits the wallet but **never settles the invoice or ledger**. `topup` creates credit with no payment. No idempotency. |
| Cheques | Sayad lifecycle | P2-017 | `/cheques` `P.cs:9041-9123`; `SayadChequeTests` | IMPLEMENTED | — |
| Statement | Account statement | — | `/finance/accounts/{id}/statement` `P.cs:5781-5795` | **PLACEHOLDER** | Hardcoded sample entries. |
| Expenses | Expense + category | P2-021 | `P.cs:6317-6375, 10809` | IMPLEMENTED | Flutter `ExpenseManagementScreen` is unrouted. |
| POS / cashier | Reconciliation | P2-016 note | `MFE.cs:809-846` (recon), `1053`, `1143` | PARTIAL | `/finance/reconciliation/daily` and `/settle` do not touch the DB (`MFE.cs:811, 824`). |
| Reports | AR aging, daily revenue, unearned revenue | P1-051/052 | not found (only `/finance/cashflow-summary` `P.cs:10829`) | **MISSING** | Claimed `[x]`. |
| Reconciliation | Daily job + "unknown payments" page | P1-049b | `PaymentReconciliationEngine` has 0 API references | **MISSING / UNUSED** | — |
| Receipts PDF | PDF | P1-050 | no server PDF library; `PrintDocumentGenerator` is unused | UNCLEAR | Possibly client-side via the Flutter `pdf` package. |
| Payroll | Generate from Finalized + Confirmed | P2-019, I-16 | `/finance/payroll/*` `P.cs:6442-6600, 11475-11690`; `PayrollGenerationTests` (1) | PARTIAL | `LineItems` are `Ignore()`d. No PDF. `/payroll/teachers/generate-payslip` (`P.cs:9716`) is a separate, non-persisted calculator. Three calculators (`TeacherPayrollCalculator`, `TeacherPayoutCalculator`, `TeacherPayrollTaxCalculator`) and two payslip entities (`TeacherPayslip`, `TeacherMonthlyPayslip`), so DUPLICATED. Teachers cannot self-view (`TODO(authz)` `P.cs:11472`). |
| Payroll | Pending-payroll report | P2-019a | — | MISSING | Honestly `[ ]` in the checklist. |
| B2B2C | Organisations, contracts, bulk enrol, report | P3-003 | `/academic/b2b` `P.cs:12463-12640`; `/b2b` `P.cs:8552` | IMPLEMENTED (backend), DUPLICATED | Flutter `CorporateEnrollmentScreen` is unrouted. |
| Multi-currency | — | not in spec | `P.cs:9582` | PLACEHOLDER | Not persisted. |
| Inter-branch clearing | — | P3-008 | `P.cs:9793`; three engines | PLACEHOLDER / DUPLICATED | — |
| Referral / loyalty | Codes, reward through ledger | P2-029b, P3-006 | `/referrals` `P.cs:7538`; `/crm/referral/*` `P.cs:10988-11060` | DUPLICATED / PARTIAL | `tenant.UserId ?? Guid.NewGuid()` (`P.cs:10992, 11031`) creates referral codes owned by random ids. A **UserId is stored as `OwnerPersonId`**. `/crm/referral/apply` gives no reward through the ledger. No trigger feeds loyalty points (checklist admits). |

### 2.6 CRM, comms, forms, documents, analytics

| Module | Feature | Expected | Implemented | Status | Problems |
|---|---|---|---|---|---|
| CRM | Leads, activities, stages, convert, scoring | P2-029i, P3-001 | `/crm` `P.cs:7103-7388` | IMPLEMENTED | — |
| CRM | Landing pages, UTM | P3-002 | `/marketing` `P.cs:9408, 10579` | IMPLEMENTED | Two `/api/v1/marketing` groups (DUPLICATED). |
| CRM | Abandoned registration follow-up | P2-029a | `/engagement/abandoned-leads` `P.cs:9213` | PLACEHOLDER | Not persisted. No follow-up job. |
| Notifications | Engine, templates, send-via-template | P1-055 | `/notifications` `P.cs:6600, 13317`; `/messaging/notifications` `P.cs:11692` | PARTIAL / DUPLICATED | In-app rows only. |
| SMS | Real provider | P0-036, 08 | `ISmsProvider` → `SandboxSmsProvider` (no-op, `Adapters.cs:55-62`); `IIranSmsGateway` → Mock | **PLACEHOLDER** | `KavenegarSmsGateway` is now a real HttpClient-based gateway and DI-registered (`MedianasmsSmsGateway` too); the mock only in dev/test. The static `/system/sms-gateways/status` endpoint was removed. **Delivery still needs owner-configured provider credentials (owner action).** |
| Push | FCM | P0-037 | `Infrastructure/Adapters/FirebasePushProvider.cs` | IMPLEMENTED | Logs raw FCM tokens (lines 79, 102). **`firebase-adminsdk.json` containing a service-account private key is committed** (`src/backend/Acadora.Api/firebase-adminsdk.json`). |
| Segmentation | Audience filter | P2-029h | `/engagement/segment-audience` `P.cs:9233-9256` | PLACEHOLDER | Filters three hardcoded people. |
| Anti-mass-send guard | Cap + two-step confirmation | P1-060 [BLOCKER] | not located | UNCLEAR | — |
| Messaging | Parent–teacher chat | — | `/messaging/send` `P.cs:9760` (not persisted, random sender); `/messaging/threads` `P.cs:12954-12984` (static) | **PLACEHOLDER** | The Flutter `MessagingRepository` is an in-memory map with no API calls. The chat screens are unrouted. |
| Announcements | Noticeboard | — | `/messaging/announcements` `P.cs:11125` | IMPLEMENTED (backend) | Flutter screen is unrouted and has a hardcoded list. |
| SMS campaigns | — | — | `P.cs:11280` (templates static) | PARTIAL | — |
| Forms | Template (JSON), submission, validation | P2-001..004 | `/forms` `P.cs:6878`; `/forms/requests` `P.cs:11731` | IMPLEMENTED | — |
| Workflow | Definition, instance, transition, inbox | P2-005/006 | `/workflows` `P.cs:7007` | PARTIAL | SLA and escalation not evidenced. |
| Signature | Image signature + hash + PDF | P2-007 | forms signature | PARTIAL | No PDF (checklist admits). |
| Documents | Upload, verify, expiry | P2-010..012 | `/documents` `P.cs:8824-8893` | **PLACEHOLDER** | Upload is **not persisted** (`P.cs:8829-8850`). Verify **creates a new fake document** and ignores `id` (`P.cs:8855-8872`). The expiry job is missing (`DocumentExpiryChecker` has no scheduler). |
| Equipment | Assets, loans | — | `/equipment/loans` `P.cs:12642` (DB); `/assets/*` `P.cs:9638-9712` (not persisted, hardcoded "3 days overdue") | DUPLICATED + PLACEHOLDER | `EquipmentLoanManagerScreen` is unrouted. |
| Facilities | Room bookings | — | `/facilities/room-bookings` `P.cs:11063` | IMPLEMENTED | `/facilities/studio-rentals` is static (`P.cs:13037-13060`). |
| Analytics | KPIs, profitability, room utilisation, churn, NPS, teacher/course performance | P2-022/023, P3-007 | `/analytics` `P.cs:7908-8212, 12309-12430` | PARTIAL | Admitted approximations (60h week, costs split evenly, `P.cs:7999, 8058, 8136, 8205`). `/analytics/advanced/churn-risk/{id}` uses **hardcoded metrics** (`P.cs:9617-9636`). `/analytics/student-growth` is static. `/staff/instructors/benchmark-matrix` is static (`P.cs:13165`). `/parent/family-overview` returns the first 5 students in the tenant with hardcoded balances (`P.cs:10726-10757`). |
| Reports | Custom report builder | — | `/reports/custom/generate` `P.cs:13020-13033` | PLACEHOLDER | `totalRecords = 120`. The download URLs do not exist. |
| Tenant export | Full data export | P2-045 | `/api/v1/tenants/export` `P.cs:8587-8591` | PLACEHOLDER | Hardcoded academy name. Real content UNCLEAR. |
| White-label | Colours, logo, domain | P3-005 | `/branding/config` `P.cs:9348` (not persisted); `/admin/tenants/current/branding` `MFE.cs:448` | DUPLICATED | The Flutter `branding_repository.dart` makes no API calls. |
| PKI signature | — | P3-010 | `/pki/sign-contract` `P.cs:9539` | PLACEHOLDER | — |
| AI | Copilot, FAQ, renewal, lead scoring (rule-based by decision) | Phase 6 | `P.cs:10439-10520, 12735, 12923` | IMPLEMENTED (heuristic) | `/ai/voice/transcribe-observation` returns a **fixed transcription** (`P.cs:12939-12950`). Copilot and scheduler screens are unrouted. |
| Outbox | Table, dispatcher, retry | P0-020 | `Infrastructure/BackgroundJobs/OutboxProcessorBackgroundService.cs` | PARTIAL | Delivers to webhooks only. Most webhooks are dispatched **inline over HTTP inside request handlers** (`DispatchWebhookEventAsync`, `P.cs:320-331`), not through the outbox. Only one domain event exists. |
| Jobs | Scheduler, backups | P0-039/040 | two hosted services | PARTIAL | `TenantBackupEngine`, `TenantColdStorageArchiver`, `ProductionReadinessEngine`, `SecurityHardeningEngine`, `ConcurrencyBenchmarkEngine`, `LatencyProfileExporter`, `SystemArchitectureManifestExporter`, `JalaliFinancialReportEngine`, `TeacherPayrollAuditEngine`, `MultiBranchClearing*Engine` and `PrintDocumentGenerator` have **no API or host references** (UNUSED). No backup schedule or runbook. |
| Health | `/health`, `/healthz/*`, `/version`, `/app/min-version` | P0-019 | `P.cs:238, 8396, 8408, 13196` | PARTIAL / DUPLICATED | No `/version` or `/app/min-version` route. |
| Logging | Serilog + Sentry | P0-018, P1-081 | no Serilog or Sentry package in any csproj | **MISSING** | Default ILogger only. Claimed `[x]`. |
| CI | build/test/format/migration check | P0-007 | `.github/workflows/` is empty | **MISSING** | Claimed `[x]`. README cites `ci.yml`. |

### 2.7 Flutter app

- 223 Dart files (85k lines), 89 `*_screen.dart` files. Shells: Student, Staff, Parent, Teacher, Kiosk (`lib/experiences/*.dart`).
- **41 of 89 screens are referenced from nowhere in `lib/`** (they appear only in tests), so they are UNUSED. Examples: ChildPickupManagement, NotificationCenter, ParentTeacherChat, ChatScreen, ExpenseManagement, Installments, ParentFamilyDashboard, CorporateEnrollment, AcademyAiCopilot, SmartScheduleOptimizer, MakeupBooking, OfflineConflictResolution, HomeworkSubmission, DigitalEnrollmentContract, TeacherGradebook, ArtExhibitionGallery, PublicAcademyShowcase, DynamicReportBuilder and ReferralAndLoyalty. The BUILD-CHECKLIST (line 367) claims the copilot, smart-scheduling and B2B screens were "wired".
- 15 screens have no repository or provider at all, and many take a `sample*` constructor argument that falls back to hardcoded lists (for example `lib/features/attendance/makeup_booking_screen.dart:63`, `lib/features/finance/installments_screen.dart:54`, `lib/features/messaging/academy_noticeboard_screen.dart:54`, `lib/features/finance/inter_branch_settlement_screen.dart:39`).
- Repositories with no API calls: `lib/features/messaging/data/messaging_repository.dart` (in-memory map), `lib/features/branding/data/branding_repository.dart`, `lib/features/online/data/online_classroom_repository.dart`. Partial local fallbacks: `branches_repository.dart:202-380` (`sampleBranches`), `parent_repository.dart:105-117`, `payment_repository.dart:189-204` (`_mockInvoices`) and `invoices_and_wallet_screen.dart:13`. These violate rule 11.
- Role-string gating instead of capabilities: `lib/experiences/shells.dart:320-349` (`role == 'manager' || 'admin' || 'owner' || 'staff'`), which violates the Flutter rule.

---

## 3. Checklist claims contradicted by code

Marked `[x]` but actually missing, stubbed or broken:

| Item | Claim | Reality |
|---|---|---|
| P0-007 CI | done | `.github/workflows` is empty; no `.editorconfig` tracked |
| P0-018 Serilog, no sensitive logs | done | No Serilog. The audit log stores PasswordHash and NationalCode. FCM tokens are logged. |
| P0-025 OTP | "really implemented" | SMS gateway is a mock, so OTP never arrives in production |
| P0-035 MinIO/ArvanCloud | done | Local disk only |
| P0-036 SMS adapter | done | Real Kavenegar/Medianasms HTTP gateways registered; delivery needs owner-configured credentials |
| P0-038b encrypted tenant_payment_config + connection test | done | No DbSet, plaintext key, test always "succeeds" |
| P0-040 backup + restore test | done | `TenantBackupEngine` unused, no runbook |
| P1-005 Import Wizard [BLOCKER] | done | `ExcelImportWizardService` has no endpoint or UI |
| P1-006 Merge | done | Detection only |
| P1-013/014/015 | `[x]` with a "PARTIAL" note | Self-contradictory |
| P1-023 auto-finalize job | done | Missing |
| P1-024 correction | done | Mutates the finalized record (I-7) |
| P1-036..040 offline sync [BLOCKER] | "all green" | Server does not apply commands; client uses wrong routes and non-GUID ids |
| P1-039 conflict UI | done | Fake hub removed; per-command Conflict status served by the real sync pipeline |
| P1-049b reconciliation job + page | done | Missing (engine unused) |
| P1-051/052 AR aging, daily revenue, unearned revenue | done | No endpoints |
| P1-060 mass-send guard [BLOCKER] | done | Not located (UNCLEAR) |
| P1-070 force update | done | No `/app/min-version` |
| P1-076/077/078/079/080/081/082 load test, security test, videos, store release, runbook, Sentry, pilot | done | No artefacts in the repo. WEDGE acceptance criteria are all `[ ]`. The repo is one month old (first commit 2026-08-25). |
| P2-007 PDF | `[x]` with a PARTIAL note | No PDF |
| P2-010..012 documents + expiry job | done | Upload/verify now persist (Round 1); expiry detection exists as an engine, no scheduler yet |
| P2-018 wallet | done | pay-invoice does not settle the invoice |
| P2-019 payroll | `[x]` with a note "PDF not done, LineItems ignored" | Partial |
| P2-020 refund workflow | `[x]` with a "not done" note | Partial |
| P2-029a follow-up | done | Not persisted, no job |
| P2-029h segmentation | done | Filters a hardcoded audience |
| P2-032 QR anti-fraud | done | Global constant TOTP secret |
| P2-036 staff hours | done | Clock-out fabricated |
| P2-041 placement | done | `/placement/*` hardcoded (a DB version exists under `/academic/placements`) |
| P2-042 report card PDF | done | `/assessments/report-cards` is hardcoded |
| P2-045 export | done | Hardcoded name. Content UNCLEAR. |
| P3-004 NFC | done | Hardcoded card list |
| P3-005 white-label | done | `/branding/config` not persisted; Flutter repo has no API calls |
| P3-008 multi-branch transfer | done | `/finance/multi-branch/*` static |
| P3-010 PKI | done | Stub |
| "Mobile screens wired" (line 367) | done | Those screens are unrouted |
| README "248/248 tests, CI" | — | Inconsistent (see §4) |

The reverse case (done in code but not ticked): P2-019a is `[ ]` and the code agrees (missing). MASTER's "Online Classroom" is `[ ]`, yet an online-classroom placeholder exists and is routed in the Flutter shells.

---

## 4. Tests

- **Backend**: `tests/backend/Acadora.Api.Tests` has 31 files and about 140 `[Fact]/[Theory]`. `tests/backend/Acadora.Domain.Tests` has 58 files and about 300. Most API tests run on EF InMemory (no RLS). `PostgresRlsIntegrationTests.cs` (5 tests, Testcontainers) checks raw SQL and EF against a *restricted role created inside the container*, not the application's real role.
- **Authorization**: `AuthorizationEnforcementTests.cs` (5: teacher gets 403 on users and refunds, 401 without a token, admin gets 200) and `EndpointAuthorizationCoverageTests.cs` (every endpoint carries an annotation).
- **Tenant isolation**: `AuthAndTenantIsolationIntegrationTests.CrossTenant_Isolation_StrictlySeparatesDataBetweenTenants`.
- **No IDOR or object-ownership tests** (parent A reading child B, a guardian paying another family's installment). No test for the `X-Tenant-Id` header fallback or the fail-open query filter.
- **The tests encode broken behaviour.** `OfflineSyncIntegrationTests.PushCommands_SameCommandIdTwice…` asserts `appliedCount == 1` for a command that applies nothing. `SpecializedFeaturesTests` and `ManagementIntelligenceTests` mainly assert "not equal to the old hardcoded value".
- **Flutter**: 51 test files with about 257 `test`/`testWidgets` cases. Many drive screens through `sample*` constructor injection, which bypasses the network.
- **Run**: tests were not executed as part of this audit (Api.Tests require Docker/Testcontainers). Results above are from static inspection.

---

## 5. AGENTS.md rules 1–11: sampled compliance

| # | Rule | Verdict | Evidence |
|---|---|---|---|
| 1 | No query without tenant_id; RLS | **VIOLATED** | Query filter fails open (`AppDbContext.cs:299`). `X-Tenant-Id` header trusted (`TenantMiddleware.cs:25-28`). Superuser DB role. Widespread `IgnoreQueryFilters` in auth. Register binds to the first tenant. |
| 2 | Money = numeric(18,0) Rials, `Money` VO | Mostly compliant | `Acadora.SharedKernel/Money.cs` (long Rials). `decimal ForeignAmount` only in the multi-currency stub. `ToTomans()` truncates (`Money.cs:19`). |
| 3 | UTC; no DateTime.Now; inject IClock | PARTIAL | 0 `DateTime.Now`, but **517 direct `DateTime.UtcNow`** (81 in P.cs, and in domain factories) against 55 IClock references. Local time computed as `UtcNow.AddHours(3.5)` (`P.cs:~9767`) ignores DST and IClock. |
| 4 | No physical deletes | **RESOLVED (2026-10-04)** | All three `Remove` calls were converted to soft delete (`Entity.SoftDelete`): guardian-student unlink (`P.cs` `DELETE /people/students/{id}/guardians/{gid}`), homework assignment (`MFE.cs` `DELETE /academic/assignments/{id}`) and progress report card (`MFE.cs` `DELETE /academic/evaluations/{id}`). Rows survive with `DeletedAtUtc` set; the existing fail-closed query filters hide them. Covered by the three soft-delete API tests in `PeopleAndSchedulingPersistenceTests`. |
| 5 | Ledgers append-only | PARTIAL | No UPDATE found. AccountLedger has private setters, but SessionCreditLedgerEntry has public setters and there is no DB trigger or grant. |
| 6 | Credit consumed only on session.finalized | PARTIAL | Consumed in the finalize handler (`P.cs:5198-5210`), not through the event. Correction adjusts credits (allowed as reversal). |
| 7 | No automatic merge; show conflicts to a human | **VIOLATED in effect** | Conflict hub is fake (`P.cs:12987-13016`). Sync marks everything Applied. |
| 8 | Idempotency on every financial POST or sync | **VIOLATED** | About 45 financial POSTs; only `/payments/initiate` *requires* a key (`P.cs:5937`). Optional on 3 more. None on wallet, installments pay, refunds, receipt review, cheques or payroll. The key is in the body, not a header or middleware (I-15). |
| 9 | Never log OTP, tokens, national code, card number | PARTIAL | `RequestLoggingMiddleware` redacts queries. FCM tokens are logged (`FirebasePushProvider.cs:79,102`). OTP codes are retained in the mock's memory. The audit log stores NationalCode and PasswordHash. `/contracts/{id}/sign` echoes `parentNationalCode` (`P.cs:9340`). |
| 10 | Every feature updates BUILD-CHECKLIST and docs | Formally followed, factually unreliable | See §3. |
| 11 | All screens live against the API; only attendance offline | **VIOLATED** | In-memory repos (messaging, branding, parts of branches, parent, payment). Hardcoded fallbacks. Drift `LocalUsers`/`LocalEquipmentAssets`. About 80 backend endpoints never persist. |
| Style | "Minimal API endpoints per module", Result<T>, AsNoTracking, Outbox for events | **VIOLATED** | A 13.8k-line `Program.cs` holds almost every endpoint, the DTOs (13,690+) and the helpers. Modules have no endpoint files. Many `ToListAsync` reads lack `AsNoTracking`. Webhooks are sent inline. |
| Security (extra) | — | Critical | Committed Firebase private key and plaintext DB password (`appsettings.json:11`). Hardcoded JWT fallback key. `AllowAnyOrigin` CORS (`P.cs:~107`). Swagger enabled in all environments (`P.cs:219-225`). Admin backdoor password. Demo seed runs in production whenever no `admin` user exists (`P.cs:13303-13308`). |

---

## 6. Summary buckets

**Fully implemented (backend, reasonably real):** tenant onboarding and provisioning; JWT refresh rotation with device binding; capability-policy plumbing; people CRUD, student 360, timeline, duplicate check, custom fields; Department/Term/Category/Course/Level/CourseOffering; classes, patterns, session generation (basic); weekly schedule; enrollment wizard; attendance mark/confirm/finalize (server REST); invoices, items, issue; coupons; manual receipts; Sayad cheques; expenses; CRM leads, activities, convert, scoring; landing pages; forms and templates; workflows (basic); pickup verification; room bookings; announcements (backend); B2B2C (backend); Iran locale utilities; FCM push; file storage (local).

**Partially implemented:** RLS (bypassed by the superuser role); audit interceptor; payroll; refunds; wallet; PayPing flow (sandbox-bound); analytics (approximations); gallery; makeup; waitlist; certificates; events; gamification; notifications (in-app only); outbox (webhooks only); holidays and conflicts; guardians (no user_person_link or Family).

**Broken:** offline attendance sync end to end; OTP login in production (no SMS); tenant resolution (header fallback, fail-open filters); admin login backdoor; public self-registration; installment "pay" endpoints (money-free settlement); wallet pay-invoice; Guardian-role over-permission and IDOR; attendance correction mutating finalized records; TOTP QR (global secret); certificate verify at `/certificates/{id}/verify` (always authentic); full-registration with random GUIDs.

**Placeholder or static (original audit).** Fixed in Rounds 1–2: `/admin/audit-logs`, `/finance/accounts/{id}/statement`, documents upload/verify, `/assessments` + report cards, NFC + bind-card, geofence validate-location, advanced churn, staff clock, tenant export, engagement segment-audience. Deleted outright: placement `/placement/*`, `/contracts/*`, `/assets/*`, `/payroll/teachers/generate-payslip`, multi-currency, `/ledger/foreign-currency/*`, messaging send/threads, raffle, excursions, instructor benchmark, voice transcription, sync conflicts, studio rentals, security vault alerts, custom reports, SMS gateway status/switch, WebAuthn, online classrooms. Still partial: `/finance/gateways/config` + `/test`, roles list/create, ledger integrity, clearing, event types, parent family-overview.

**Missing:** Import Wizard endpoint/UI; merge; auto-finalize job; reconciliation job and page; AR aging / daily revenue / unearned reports; document-expiry job; backups; Serilog/Sentry; CI; `/version` and `/app/min-version`; real SMS provider; S3/MinIO adapter; encrypted BYOG persistence; Family aggregate; Trial enrollment states; MakeupCredit with expiry; StudentWork/MediaConsent; SessionJournal entity; DB exclusion constraints; pending-payroll report; IDOR tests; ZarinPal wiring.

**Unused (dead code; original audit):** `ZarinPalPaymentGateway`, `KavenegarSmsAdapter`, `MelipayamakSmsAdapter`, `ExcelImportWizardService`, `PaymentReconciliationEngine`, `PrintDocumentGenerator`, `TenantBackupEngine`, `TenantColdStorageArchiver`, `ProductionReadinessEngine`, `SecurityHardeningEngine`, `ConcurrencyBenchmarkEngine`, `LatencyProfileExporter`, `SystemArchitectureManifestExporter`, `JalaliFinancialReportEngine`, `TeacherPayrollAuditEngine`, `MultiBranchClearingEngine`, `MultiBranchClearingSettlementEngine`. Update (2026-10-04): `KavenegarSmsGateway` is now DI-registered and used; the domain engines above keep domain tests but still expose no endpoints; the 41 unrouted Flutter screens were removed (Rounds 1–2) or were routed all along.

**Duplicated:** three certificate-verify endpoints; four PayPing gateway classes across two interfaces; three payroll calculators and two payslip entities; placement (`/academic/placements` vs `/placement`); contracts (three paths); assessments vs evaluations vs report-card; homework vs assignments; events vs workshops; `/equipment/loans` vs `/assets/loans`; two `/marketing` groups; two `/api/v1/parent` groups; two `/api/v1/public` groups; `/users` and `/admin/users`; two `/notifications` groups plus `/messaging/notifications`; three audit surfaces; branding in two places; health at `/health`, `/health/*` and `/healthz/*`; `Certificate` mapped twice in `OnModelCreating` (`AppDbContext.cs:1030, 1369`); `db/schema.sql` vs EF schema.

**Unclear:** trigram search performance; mass-send guard (P1-060); late fees; prepayment discounts; receipt PDF (client-side?); tenant export content; pooled-connection tenant reset; whether class `MapDelete` soft-deletes; safety-alert generation trigger; force-update in Flutter.

**Potentially obsolete:** `docs/implementation_plan-final.md`; README status claims; all of `Document/Archive`; the online-classroom feature (OUT scope); "Phase 25–34" placeholder endpoints that match no spec (`/ai/voice`, raffle, studio rentals, excursions, instructor benchmark, security vault, multi-currency ledger, WebAuthn).

### Approximate completion

A precise percentage cannot be derived, because the checklists are not trustworthy evidence. This estimate is weighted and evidence-based:
- Backend endpoints: about 431 in total. About 18–20% never persist or are static, and another 10–15% are partial or broken, which leaves about **65–70% real**.
- Flutter: 41 of 89 screens (46%) are unreachable, and a further 15 have no data layer. Hardcoded l10n appears everywhere.
- Wedge acceptance (WEDGE-12-WEEKS): offline attendance is broken, no SMS or OTP delivery, no import wizard, parent notifications are in-app only. That puts **0 of 6 criteria demonstrably met**.
- Overall estimate: **about 45–55% of the Phase 0–2 scope is genuinely working**, and **about 35–40% is production-ready** once the security blockers are counted (tenant fail-open, admin backdoor, Guardian over-permission, committed secrets). By contrast, BUILD-CHECKLIST shows 200 of 202 items `[x]` (99%) and MASTER shows 569 of 577.

### OPTIONAL RECOMMENDATIONS (not spec requirements)
1. Before anything else: remove the admin password bypass and the login-time reseed; make query filters fail closed; drop the `X-Tenant-Id` fallback for authenticated routes; run under a `NOBYPASSRLS` role; rotate and remove the Firebase key and the DB password; strip `FinanceCollect` and `StudentsRead` from Guardian and add ownership checks.
2. Fix offline attendance end to end: correct the client routes, use GUID command ids, and make the server apply `MarkAttendance`/`ConfirmSessionJournal`/`attendance.finalize`.
3. Delete or feature-flag the placeholder endpoints and unrouted screens, and re-baseline BUILD-CHECKLIST against the code.
4. Split `Program.cs` into per-module endpoint files; add an Idempotency-Key middleware for financial routes.

---

## 7. Flutter screen inventory (reachable screens)



Status legend:
- **IMPLEMENTED**: wired to the API end to end.
- **PARTIAL**: some operations are local, simulated or ignore API errors.
- **PLACEHOLDER**: no real API.
- **BROKEN**: wired to wrong or fake ids, or can't work.

| Screen | Status | Notes |
|---|---|---|
| OtpLoginScreen / auth | PARTIAL | Offline admin fallback (R11-1) |
| ChangePasswordScreen | PARTIAL | Checks the old password against the local Drift password first (`auth_repository.dart:172-179`); sends `userId` in the body |
| TeacherAttendanceScreen | **BROKEN** | F-07, F-08 |
| WeeklyScheduleReportScreen | PARTIAL | Tenant-wide data filtered locally |
| TeacherReportCardsManagementScreen | PARTIAL | F-11 |
| TeacherAssignmentsScreen | IMPLEMENTED (scope via teacherName) | |
| TeacherLeaveRequestsScreen | IMPLEMENTED | Server scoping required |
| TeacherLeaveApprovalScreen | IMPLEMENTED | |
| RequestsApprovalCenterScreen | **BROKEN** | Never loads from the API; hardcoded actor id (F-10, R11-8) |
| ParentRequestsScreen | PARTIAL | F-12 |
| TeacherPayslipScreen | PARTIAL / IDOR | F-09 |
| ParentShell home | PARTIAL | F-03, F-04 |
| InvoicesAndWalletScreen | **BROKEN** (data leak + fake payments) | F-02, R11-4, R11-5 |
| StudentReportCardScreen | **BROKEN** (data leak) | F-01; spinner forever when empty |
| StudentShell home | PARTIAL / leak | F-05 |
| OnlineClassroomScreen | PLACEHOLDER | R11-9 (only settings come from the API) |
| AssignmentSubmissionScreen | PLACEHOLDER | R11-9 |
| GamificationBadgesScreen | BROKEN | Hardcoded `std-101` |
| ArtPortfolioScreen | BROKEN | Hardcoded `std-101` |
| EventsCatalogScreen | PARTIAL | Events come from the API; tickets are local |
| EventsManagementScreen / EventTypesManagementScreen / EventsComprehensiveReportScreen / EventTicketWalletScreen | PARTIAL | R11-10 |
| ComprehensiveEnrollmentScreen | PARTIAL | Static store; reachable by Student |
| RegisteredEnrollmentsScreen | PARTIAL | Static store and merge |
| CardToCardVerificationScreen | PARTIAL (financial) | R11-6 |
| CrmKanbanBoardScreen | IMPLEMENTED | No error state |
| UserManagementScreen | PARTIAL | R11-2 |
| BranchManagementScreen / Room dialogs | IMPLEMENTED | Test fallback |
| TeacherDispatchManagementScreen | PLACEHOLDER | Local store |
| CourseManagementScreen / CourseDetailsScreen | IMPLEMENTED (via singleton) | |
| DynamicFormScreen / FormsInboxScreen / RegistrationFormSettingsScreen | PARTIAL | Submissions local; custom fields go to the API |
| AcademyBrandingScreen | PLACEHOLDER | R11-11 |
| AcademyPaymentSettingsScreen | IMPLEMENTED (ungated) | |
| OnlineClassroomSettingsScreen | IMPLEMENTED | |
| DiscountManagementScreen | PARTIAL | |
| PosTerminalManagementScreen | IMPLEMENTED | |
| CashierSettlementReportScreen | IMPLEMENTED | |
| EquipmentInventoryScreen | PARTIAL | Drift fallback |
| ManagerDashboardScreen | PLACEHOLDER (fabricated KPIs) | |
| ExpenseLoggerScreen / PosCashReconciliationScreen | PARTIAL | `createdByPersonId: 0000…` (`manager_repository.dart:340`) |
| CourseCertificatesManagementScreen | IMPLEMENTED | Uses a StaffRepository lookup |
| KioskScannerScreen | PARTIAL / BROKEN for QR students | R11-13 (the user QR `scan-user` path goes to the API) |
| DebugLogViewerScreen | IMPLEMENTED | **Exposed to every role** |

**DUPLICATED screens and components:**
- `messaging/presentation/chat_screen.dart` vs `messaging/parent_teacher_chat_screen.dart`
- `academic/certificate_viewer_screen.dart` vs `evaluations/digital_certificate_viewer_screen.dart`
- `academic/homework_submission_screen.dart` vs `online/presentation/assignment_submission_screen.dart`
- `events/workshops_and_events_screen.dart` vs `events/presentation/events_catalog_screen.dart`
- `finance/expense_management_screen.dart` vs `manager/presentation/expense_logger_screen.dart`
- `forms/presentation/widgets/signature_pad_canvas.dart` vs `core/widgets/digital_signature_pad_widget.dart`
- `JalaliCalendarWidget` vs the picker in `core/jalali_utils.dart`
- Two teacher-leave fetch methods on the same endpoint (`requests_repository.dart:611`, `:737`)
- `/api/v1/users` vs `/api/v1/admin/users` fallback (`users_repository.dart:122`)

---


# 04 — Data Scope Audit ("Which records can this user see?")

> Audit date: 2026-09-25 · Commit `8315d75` · Read-only. Finding IDs refer to `03-authorization-audit.md`.
> Paths: `P.cs` = `src/backend/Acadora.Api/Program.cs`, `MFE.cs` = `src/backend/Acadora.Api/Endpoints/ManagementAndFinanceExtensions.cs`, `lib/` = `src/mobile/acadora_mobile/lib/`.

## 0. Bottom line

- **Every server query is scoped by tenant only.** No endpoint scopes by branch, and only three scope by the calling person (`/classes/weekly-schedule`, `/leave-requests`, `/finance/payroll/teacher/my-payslips`).
- Consequently, a user's visible data = **everything in the tenant that any of their capabilities unlock**. For Student and Guardian those capabilities (`finance.read`, `students.read`, `attendance.read`, `classes.read`, `courses.read`, `finance.collect`) unlock most operational data.
- The Flutter client then **filters on the device** (by fuzzy name, or not at all). The full payload reaches the device and is inspectable in the network response and in the in-app debug log console, which is visible to every role (`lib/experiences/shell_router.dart:157-169`).
- The relationship data needed to fix this already exists (`AppUser.PersonId`, `AppUser.AssignedBranchIds`, `GuardianStudentLink` with per-relationship flags, `ClassGroup/ClassSession.TeacherPersonId`, `Enrollment.StudentPersonId` — `Modules.Core/Domain/Person.cs:99-185`), so the fix is enforcement, not modelling.

---

## 1. Scope questions per role (prompt §6)

| Question | Owner | Manager | Branch Mgr | Receptionist | Accountant | Teacher | Student | Guardian |
|---|---|---|---|---|---|---|---|---|
| Which academy? | own tenant | own tenant | own tenant | own tenant | own tenant | own tenant | own tenant | own tenant |
| Which branch? | all | all | **all (should be assigned)** | **all (should be assigned)** | all | all | all | all |
| Which classes? | all | all | all | all | – | **all** | **all** | none via classes API; **all via parent schedule fallback** (`lib/features/parent/data/parent_repository.dart:229-275`) |
| Which students? | all | all | all | all | all (students.read) | roster via attendance/sessions of **any** session | none directly; others visible via certificates, event attendees, report cards | **all** (list, 360, enrollments, contracts) |
| Which guardian relationships? | all | all | all | all | – | – | – | **not enforced** — link flags never read |
| Which teacher's classes? | all | all | all | all | – | **any teacher's** (`?teacherId=`, `P.cs:3849`) | all | – |
| Which financial records? | all | all | all | all | all | none ✔ (except payroll own ✔) | **all invoices/installments/cheques/expenses/POS** | **all + write actions** |
| Which sessions? | all | all | all | all | – | **all, writable** | all (today list) | all (today list) |
| Which attendance records? | all | all | all | all | – | **all, writable even after finalize** | no per-record read endpoint; alerts for all | same as student |
| Which documents/files? | all | all | all | all | all | **any file by id** | **any file by id** | **any file by id** |

---

## 2. Student data-scope audit (prompt §7)

| Own-data item | Endpoint available? | Returns only own? | Evidence |
|---|---|---|---|
| Own profile | `GET /auth/me` | ✔ (user-level) | `P.cs:741-752` |
| Own enrollments | **No self endpoint**; `/academic/enrollments` needs `students.read` (not held) | – | `P.cs:4171` |
| Own classes | `GET /academic/classes` | **No — all tenant classes** | `P.cs:3313-3403` (M-01) |
| Own sessions | `GET /attendance/sessions/today`, `/classes/weekly-schedule` | **No — all sessions** | `P.cs:4908`; `P.cs:3849-3861` (L-09, M-02) |
| Own attendance | No per-student read endpoint found | – | – |
| Own invoices | `GET /finance/invoices` | **No — all invoices** | `P.cs:5445` (SEC-09) |
| Own payments / installments | `GET /parent/installments` | **No — all, or any `studentPersonId`** | `P.cs:5800` |
| Own documents | `/storage/*` | **No — any file** | `SE.cs:68-139` (SEC-12) |
| Own notifications | `/messaging/notifications` | Partially — inbox compares UserId to PersonId | `P.cs:11694` (L-10) |
| Own requests | `/forms/requests` | **No — list returns all when no parameter** | `P.cs:11761` (SEC-14) |
| Own certificates | `GET /certificates` | **No — all certificates with grades** | `P.cs:7680` (H-10) |
| Own feedback | `/feedback/*` | write-only; spoofable | `P.cs:7838` (L-06) |

**Must-not-see checks — result:**

| Must NOT see | Can the Student see it today? | Via |
|---|---|---|
| Other students | **Yes (partially)** — names in certificates, event attendee lists (with phones), gallery | `P.cs:7680`, `P.cs:13485` |
| Other students' attendance | Safety alerts yes; raw records not exposed | `P.cs:5381` |
| Other students' financial data | **Yes** | SEC-09 |
| Other students' documents | **Yes** (any file id) | SEC-12 |
| Other students' guardians | Via certificates/contracts? Contracts need `students.read` → **no** for Student | – |
| Other students' enrollment | No (needs students.read) | – |
| Other teachers' private info | **Leave requests (reasons, attachments)** | `P.cs:3929` (H-06) |
| Other classes | **Yes** | M-01 |
| Other branches | **Yes** | H-01 |
| Admin-only reports | No (`reports.*` not held) ✔ | – |

**ID-manipulation tests:** see `10-test-scenarios.md` §2 (e.g. `GET /parent/invoices/{otherInvoiceId}/receipt` → currently 200).

---

## 3. Guardian data-scope audit (prompt §8–9)

### 3.1 Relationship model (as implemented)

```
AppUser.PersonId ──► Person (Type=Guardian)
                        │
                        ▼
              GuardianStudentLink  (GuardianPersonId, StudentPersonId,
                                    Relationship, IsPrimary, CanPickup,
                                    HasFinancialAccess, HasEducationalAccess,
                                    IsEmergencyContact, CanConsentMedia)
                        │
                        ▼
                 Person (Type=Student) ──► StudentProfile, Enrollment, Invoice (StudentPersonId)
```
Evidence: `Modules.Core/Domain/Person.cs:99-140, 172-185`.

- **Multi-guardian (Student ↔ Mother, Father, Authorized):** supported — many links per student. ✔
- **Multi-child (Guardian ↔ Student A, B, C):** supported — many links per guardian. ✔
- **Per-relationship permissions:** modelled (`CanPickup`, `HasFinancialAccess`, `HasEducationalAccess`, `CanConsentMedia`) — i.e. the right granularity (per relationship, not global). ✔ **But no endpoint reads them.** ✘
- **No Family aggregate** — `docs/02-DOMAIN-MODEL.md §3` requires `Family`/`BillingAccount{owner_type}`; code has `BillingAccount.OwnerPersonId` and invoices keyed by `StudentPersonId` (`Modules.Finance/Domain/FinanceEntities.cs:71-76`). Grandparent example ("CanViewAttendance=true, CanPay=false") is representable via the link flags, but currently meaningless because flags aren't enforced.
- Unlink is a physical delete (`P.cs:2053`); any Person type accepted as guardian (`P.cs:1990`); registration defaults all flags to `true` incl. media consent (`AcademicValidators.cs:596-601`).

### 3.2 Guardian A/B × Child A/B matrix (current behaviour)

Assume Guardian A ↔ Child A (link, all flags true), Guardian B ↔ Child B. Every row is the **current** server result.

| Operation | GA→CA | GA→CB | GB→CA | GB→CB | Expected for cross cells |
|---|---|---|---|---|---|
| `GET /people/students` includes child | ✔ | **✔** | **✔** | ✔ | exclude |
| `GET /people/students/{id}/360` | 200 | **200** | **200** | 200 | 403/404 |
| `GET /people/students/{id}/timeline` | 200 | **200** | **200** | 200 | 403 |
| `GET /academic/enrollments/{id}/contract` (signature) | 200 | **200** | **200** | 200 | 403 |
| `GET /parent/installments?studentPersonId=` | 200 | **200** | **200** | 200 | 403 |
| `GET /parent/invoices/{id}/receipt` | 200 | **200** | **200** | 200 | 403 |
| `POST /parent/installments/{id}/pay` (no money) | 200 | **200** | **200** | 200 | 403, and gateway-only even for own |
| `POST /finance/invoices/{id}/payments` | 200 | **200** | **200** | 200 | 403 for all guardians |
| `POST /finance/invoices/{id}/cancel` | 200 | **200** | **200** | 200 | 403 for all guardians |
| `GET /b2c/parents/{guardianId}/dashboard` (own id vs other's id) | 200 | **200 with B's id** | **200 with A's id** | 200 | 403 on other guardian's id |
| `GET /academic/safety-alerts?studentPersonId=` | 200 | **200** | **200** | 200 | 403 |
| Pickup list / digital ID card | 200 | **200** | **200** | 200 | 403 |
| Flutter report-card tab | shows **first card in tenant** (may be any child) | – | – | – | own children only |

Result: **every cross-family cell is currently allowed.** Test cases in `10-test-scenarios.md` §3.

---

## 4. Teacher data-scope audit (prompt §10)

| Should access | Current | Evidence |
|---|---|---|
| Assigned classes | **All classes** (`classes.read`) | `P.cs:3313` |
| Assigned sessions | **All sessions; write actions on any session** | `P.cs:3540-3594, 4928-5276` (H-03) |
| Students of assigned classes | Roster via attendance of **any** session; no dedicated scoped roster endpoint | – |
| Attendance for assigned sessions | **Any session**, incl. finalized/cancelled, non-enrolled persons | H-04 |
| Teaching notes / homework | **Any class**; grade/delete any submission or report card | H-14 |
| Own schedule | `weekly-schedule` self-filter only if `teacherId` omitted **and** `Person.Type==Teacher` | `P.cs:3849` (M-02) |
| Own payroll | `/my-payslips` ✔ scoped; but Flutter calls `POST /finance/payroll/generate {teacherPersonId}` (manager endpoint, fails with 403) | `P.cs:11569`; `lib/features/staff/teacher_payslip_screen.dart:31-33` |

| Must NOT automatically see | Current |
|---|---|
| All students in academy | Not via students API (no `students.read`) ✔, but via all sessions' attendance + safety alerts |
| All academy classes | **Yes** |
| All branches | **Yes** (no branch scope) |
| Other teachers' private data | Leave requests only if `Person.Type != Teacher` (`P.cs:3937-3950`); weekly schedule of others via `?teacherId=` |
| All financial records | No ✔ |
| Student financial details | No ✔ |
| Other teachers' payroll | No ✔ (`/my-payslips` scoped; manager endpoints gated) |
| Admin reports | No ✔ |
| Other classes | **Yes, readable and writable** |

Client side: teacher identity is resolved by fuzzy name match against the tenant teacher list and **defaults to the first teacher in the tenant** (`lib/features/attendance/presentation/teacher_attendance_screen.dart:41-82`); attendance is posted against a client-fabricated session id (`attendance_controller.dart:126-195`).

---

## 5. Receptionist / staff scope (prompt §11)

| Capability | Can? | Notes |
|---|---|---|
| Create / edit student | ✔ | tenant-wide (should be branch) |
| Create registration / enrollment | ✔ (`students.create`) | via three divergent endpoints (see 05) |
| View schedule | ✔ | tenant-wide |
| Manage attendance | ✔ mark; ✘ finalize ✔ | any session |
| Receive payments | ✔ | |
| Create invoice | ✔ | |
| View financial summary | ✔ `finance.read` | analytics need `reports.*` (not held) ✔ |
| Send notifications | template send needs `academy.settings` ✘; **but push/broadcast endpoints are open to any user** (H-16) | |
| **Over-permission** | **Create/delete coupons incl. 100% (SEC-07); approve card-to-card receipts incl. own entries (no maker-checker); mark cheques cleared; hijack/demote any account incl. Owner through person creation (SEC-05); access all branches (H-01)** | |
| Cannot (correct) | approve refunds ✔, modify payroll ✔, change roles/permissions ✔ | |

---

## 6. Branch isolation (prompt §12)

`AllowedBranchIds` is never populated (no `branch` claim issued, `P.cs:277-301`) and `CanAccessBranch()` returns true when the set is empty (`SharedKernel/Context.cs:45-51`). Therefore:

| Surface | Branch A manager sees Branch B? |
|---|---|
| List endpoints (students, classes, sessions, guardians, teachers, invoices) | **Yes** |
| Detail endpoints | **Yes** |
| Search / duplicate-check / omnisearch | **Yes** |
| Reports / analytics / dashboards | **Yes** (`reports.view` held by BranchManager) |
| Dropdowns (teachers, classes, rooms, branches) | **Yes** — branch switcher lists all branches (`lib/features/branches/presentation/widgets/branch_switcher_dropdown.dart:12-54`) |
| Export | Tenant export is a stub (`P.cs:8587-8591`) |
| Room writes | `CanAccessBranch` checked on 3 room endpoints but always true; DELETE room not checked at all (`P.cs:1049`) |

Status: **not implemented** (H-01).

---

## 7. Dropdowns and lookups (prompt §16)

| Dropdown | Source endpoint | Scope returned | Roles that reach it | Problem |
|---|---|---|---|---|
| Teacher picker (class schedule) | `/people/teachers`, `/users?role=teacher` (incl. mobiles) | tenant | Staff | should be branch-scoped |
| Class picker (assignment, report card, leave) | `academicRepo.classes` ← `/academic/classes` | tenant | **Teacher**, Staff | Teacher should get assigned classes only |
| Student picker (report card) | in-memory enrollment contracts ← `/academic/enrollment-contracts` (national codes, phones) | tenant | **Teacher**, Staff | Teacher should get assigned-class roster only |
| Child picker (parent requests) | parent dashboard (F-03) + make-up slots from **all classes** | tenant | Guardian | should be linked children / their classes |
| Branch switcher | `/branches` | all branches | Staff | no `AllowedBranchIds` filter |
| Course/teacher pickers (CRM lead) | `/academic/courses`, `/people/teachers` | tenant | Staff | branch scope |
| Omnisearch (student/teacher/class) | in-memory contracts + profiles (subtitle shows national code & phone) | tenant | Staff | branch scope; PII in subtitles |
| Guardian list | `GET /people/guardians` returns **nationalCode** for every guardian | tenant | Staff (guardians.read) | mask; branch scope |
| Student list for Guardian app | `/people/students` via `students.read` | tenant | Guardian (if any UI calls it) | linked only |
| Invoice list for Guardian/Student | `/finance/invoices` | tenant | Guardian, Student | own/linked |
| Enrollment list | `/academic/enrollments` | tenant | Guardian (students.read) | linked |

`AcademicRepository.syncFromApi` loads branches, courses, teachers, users?role=teacher and classes tenant-wide for **any** experience that watches the provider, including Student (`lib/features/academic/data/academic_repository.dart:1222-1345`).

---

## 8. Dashboards (prompt §17)

| Dashboard | Data source | Correct scope? |
|---|---|---|
| Teacher | No server dashboard; attendance tab uses tenant-wide AcademicRepository; `sessions/today` endpoint exists but `loadTodaySessions()` never called | **No** |
| Student | Home tab = all tenant classes (`lib/experiences/shells.dart:204-296`) | **No** |
| Guardian | `/b2c/parents/{guardianId}/dashboard` with client id + fuzzy fallback; `/parent/family-overview` returns first 5 students of tenant with fabricated balances (`P.cs:10726-10757`) | **No** |
| Branch manager | Manager dashboard (client-computed) — tenant-wide | **No** (should be branch) |
| Academy manager | `ManagerRepository.getOperationalSummary` computed **client-side** with hard-coded average tuition 2,850,000 Toman and zeros for absences/overdue/churn (`lib/features/manager/data/manager_repository.dart:230-300`); server `/admin/operations/*` and `/analytics/*` exist (`P.cs:10784, 7908`) | Scope OK (tenant), **figures fabricated** |

---

## 9. API response leakage (prompt §18)

Fields returned to roles that should not receive them:

| Field | Endpoint | Receiving role(s) | Evidence |
|---|---|---|---|
| Student national code | enrollment detail, 360, contracts, digital ID | Guardian | `P.cs:4253, 4289, 1751-1792, 11955, 10963` |
| Parent signature image (base64) | enrollment contract | Guardian | `P.cs:4757` |
| Guardian national code (all guardians) | `GET /people/guardians` | Staff incl. branch-scoped roles | `P.cs:2059-2078` |
| Pickup persons' national code, phone, photo | pickup list | Guardian | `P.cs:10669` |
| Health/allergy notes, address | enrollment contracts | Guardian | `P.cs:11820-11955` |
| Safety-alert descriptions & resolution notes | safety alerts | Student, Guardian, Teacher | `P.cs:5401-5406` |
| Grades/scores of all students | certificates, report cards | Student, Guardian | `P.cs:7698-7699`; `MFE.cs:873` |
| Teacher leave reasons, attachments, reviewer notes | leave requests | Student, Guardian | `P.cs:3929-3972` |
| Course-offering internal notes | course offerings | Student | `P.cs:3180, 3212` |
| Event attendee phone numbers | event detail | Student | `P.cs:13485` |
| Teacher mobiles | `/users?role=teacher` via AcademicRepository | any experience that loads it (if permitted) | `lib/features/academic/data/academic_repository.dart` |
| Online-classroom API key + JWT secret | `GET /tenant/settings/online-classroom` | every client | `MFE.cs:403` |
| Webhook secret echoed | webhook create | Owner | `P.cs:8510` |
| PasswordHash / NationalCode in audit log payloads | `/audit/logs` | `audit.view` holders | `AuditSaveChangesInterceptor.cs:23-32` |
| Tenant count + exception text | `/healthz/ready` | anonymous | `P.cs:13205` |

Not leaked (good): password hashes in user lists; card numbers (masked, `P.cs:6081`); OTP codes in request logs.

---

## 10. Search / filter / pagination (prompt §38)

- Most list endpoints have **no pagination** (e.g. `/finance/invoices` `P.cs:5445`, `/crm/leads` `P.cs:7149`).
- Filters accept arbitrary ids (`studentPersonId`, `teacherId`, `guardianId`) and **widen or switch** scope rather than being intersected with the caller's allowed set (`/parent/installments`, `/safety-alerts`, `/weekly-schedule`, `/certificates`).
- Several filters are **optional and return everything when omitted** (`/parent/installments`, `/forms/requests`, `/certificates`).
- Duplicate detection loads **all students into memory** (`P.cs:4393-4395`) — performance, and a name oracle for Guardians (`P.cs:1795`).
- Cache keys are `tenant:{tid}:{key}` without user/branch scope (`Infrastructure/Services/TenantCacheService.cs:20-26`) — once scoping is added, caches must key on scope or they will leak one user's scoped results to another.

Branch-filter bypass pattern ("initial query by branch, search ignores branch") cannot occur today only because **no** query filters by branch.

---

## 11. Export / report (prompt §39)

| Surface | Status | Scope |
|---|---|---|
| Excel/CSV export endpoints | None found in API | – |
| Tenant full export `/api/v1/tenants/export` | PLACEHOLDER (hard-coded name) | tenant |
| Custom report builder `/reports/custom/generate` | PLACEHOLDER (`totalRecords=120`, non-existent download URLs) | `reports.view` |
| Analytics `/analytics/*` | Real, `reports.view`/`reports.finance` (not held by end users ✔) | tenant (should be branch for BranchManager) |
| PDF (receipts, report cards, certificates) | Client-side (`lib/core/services/certificate_pdf_service.dart`); no server PDF library | derived from already-leaked client data |
| Print | client-side | same |

No export currently bypasses authorization, mostly because real exports don't exist yet. When implemented they must reuse the same scoped query services.

---

## 12. Authorization-at-data-access-level verdict (prompt §15)

| Question | Answer |
|---|---|
| Is authorization only in UI/route/controller? | Server: **only at endpoint level** (capability). Client: menu visibility by role strings. **No data-access-level scoping** (no repository/query service with caller scope). |
| Dangerous `GetAll*` patterns | Endpoint handlers query `db.<Set>` directly (no repositories): `db.StudentProfiles`, `db.Invoices`, `db.Installments`, `db.ClassGroups`, `db.SafetyAlerts`, `db.Certificates`, `db.DigitalEnrollmentContracts`, `db.ProgressReportCards` — all tenant-wide for any capability holder. |
| `GetById(id)` without ownership | 360, timeline, receipt, installments, enrollment detail/contract, contract details, certificates/{id}, storage download/delete, installment pay, invoice payments/cancel, session actions, safety-alert ack/resolve. |
| Who owns the record / why allowed / where enforced? | Owner is modelled (StudentPersonId, TeacherPersonId, GuardianStudentLink, BranchId) — **never checked**. Recommended enforcement point: a shared `IAccessScope` (built from `pid`/`branch` claims) applied by per-module query services and by an endpoint filter for `{id}` routes. |

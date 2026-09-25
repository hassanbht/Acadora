# 03 — Authorization Audit (Role, Permission, Object-Level Access)

> Audit date: 2026-09-25 · Commit audited: `8315d75` (branch `main`) · Mode: read-only (no production code changed)
> Paths: `P.cs` = `src/backend/Acadora.Api/Program.cs`; `MFE.cs` = `src/backend/Acadora.Api/Endpoints/ManagementAndFinanceExtensions.cs`; `SE.cs` = `src/backend/Acadora.Api/Endpoints/StorageEndpoints.cs`. Line numbers refer to the audited commit.
> Raw per-endpoint inventories (≈440 endpoints) were produced in three passes (P.cs 1–4170, 4169–8046, 8000–13853 + Endpoints/*.cs). Their findings are merged and de-duplicated here under consolidated IDs (`SEC-xx`, `H-xx`, `M-xx`); the original pass IDs (A-xx, B-xx, C-xx, R-xx, F-xx) are kept in brackets for traceability.

---

## 1. How authorization actually works today

| Layer | Implementation | Evidence | Assessment |
|---|---|---|---|
| Authentication | JWT bearer, HMAC-SHA256 | `P.cs:163-177` | Key committed in `appsettings.json:14` **and** a hard-coded fallback string (`P.cs:163`); `ValidateIssuer=false`, `ValidateAudience=false`. |
| Token claims | `sub`, `uid`, `tid`, `username`, `role` (**only `roles[0].Name`**), `perm` × N | `P.cs:277-301` | **No `pid` (person id), no `branch` claims.** The server cannot tell *which* student/guardian/teacher the caller is without an extra DB lookup that almost no endpoint performs. |
| Capability check | `.RequireCapability(p)` → policy `perm:p` → `perm` claim present? | `Api/Authorization/CapabilityAuthorization.cs:25-36, 78-83` | Answers only **"may this user call this endpoint?"** — never **"which rows?"**. |
| Fallback policy | none (`builder.Services.AddAuthorization()`) | `P.cs:180` | Endpoints without an annotation would be anonymous. A coverage test (`EndpointAuthorizationCoverageTests.cs`) confirms every endpoint currently has one. |
| Role checks | none | `grep Roles.Contains P.cs` → 0 hits | No role-specific branching on the server. |
| Branch scoping | `TenantMiddleware` reads `branch` claims → `AllowedBranchIds`; `CanAccessBranch()` | `Api/Middleware/TenantMiddleware.cs:52-61`; `SharedKernel/Context.cs:45-51` | Claims are never issued ⇒ `AllowedBranchIds` is always empty ⇒ `CanAccessBranch()` **always returns true**. Used in only 3 places (`P.cs:998, 1021, 1067`). |
| Tenant scoping | EF global filter + Postgres RLS + interceptor | `Infrastructure/Persistence/AppDbContext.cs:299…`; `PostgresTenantCommandInterceptor.cs:29-42`; `P.cs:13269-13298` | Filter is `TenantId == Guid.Empty OR x.TenantId == tid` (**fail-open**). App connects as `postgres` superuser (`appsettings.json:11`) ⇒ RLS bypassed. `X-Tenant-Id` header honoured when no `tid` claim (`TenantMiddleware.cs:25-28`). |
| Identity links usable for row scope | `AppUser.PersonId`, `AppUser.AssignedBranchIds`, `GuardianStudentLink`, `ClassGroup.TeacherPersonId`, `ClassSession.TeacherPersonId/SubstituteTeacherPersonId`, `Enrollment.StudentPersonId` | `Modules.Core/Domain/Person.cs:99-109, 172-185` | **The data needed for row-level scoping exists** but is used only by `/classes/weekly-schedule` (`P.cs:3837-3858`), `/leave-requests` (`P.cs:3937-3950…`) and `/finance/payroll/teacher/my-payslips` (`P.cs:11569`). |
| Guardian relationship permissions | `GuardianStudentLink.CanPickup`, `HasFinancialAccess`, `HasEducationalAccess`, `IsEmergencyContact`, `CanConsentMedia` | `Person.cs:99-109` | **Modelled per relationship but never enforced by any endpoint.** |

**Root causes (every access finding below traces to one or more of these):**

1. **RC-1 — No caller identity in the request.** No `pid`/`branch` claim and no shared `ICurrentPerson` resolver, so endpoints cannot filter by "own" rows.
2. **RC-2 — Coarse, over-granted default roles.** `AppRole.CreateDefaultSystemRoles` (`Modules.Core/Domain/AppRole.cs:115-204`) gives end-user roles staff-grade capabilities:
   - Guardian: `students.read`, `attendance.read`, `finance.read`, **`finance.collect`**
   - Student: `courses.read`, `classes.read`, `sessions.read`, `attendance.read`, **`finance.read`**
   - Teacher: `classes.read`, `sessions.read`, `attendance.read/mark/finalize`, `finance.payroll.view_own`
   Because the same capabilities gate staff endpoints, a parent inherits the receptionist's tenant-wide views and cashier actions.
3. **RC-3 — Actor identity taken from the request body.** `StaffPersonId`, `TeacherPersonId`, `SignerPersonId`, `ActorPersonId`, `ApprovedByStaffPersonId`, `SubmitterPersonId`, `StudentPersonId` are accepted from DTOs instead of claims.
4. **RC-4 — Tenant isolation fails open** (empty tenant ⇒ all rows; superuser DB role; header fallback).
5. **RC-5 — Many endpoints only require `RequireAuthorization()`**, i.e. *any* logged-in user including Student/Guardian.

---

## 2. Role inventory and permissions (as implemented)

Source: `Modules.Core/Domain/AppRole.cs:115-204`, `SharedKernel/AppPermissions.cs`.

| Role (system name) | Display (fa) | Permissions granted | Intended scope (per display text) | Actual scope |
|---|---|---|---|---|
| AcademyOwner | مالک آموزشگاه | `*` (expanded to `AppPermissions.All` at login, `P.cs:270-272`) | Whole tenant | Whole tenant ✔ |
| AcademyManager | مدیر کل | branches, rooms, users.manage, roles.read, students/guardians/teachers/staff, courses, classes, sessions, attendance (incl. correct), finance.read/invoices.manage/collect/payroll.manage, crm, reports, audit | Whole tenant | Whole tenant ✔ — but can escalate to Owner (SEC-04) |
| BranchManager | مدیر شعبه | branches.read, rooms, students CRUD, guardians, teachers.read, courses.read, classes, sessions, attendance mark/finalize, finance.read/collect, crm, reports.view | **Assigned branch only** | **Whole tenant** (H-01) |
| Receptionist | منشی و پذیرش | branches.read, rooms.read, students CRUD, guardians, courses.read, classes.read, sessions.read, attendance.read/mark, finance.read/invoices.manage/collect, crm | Assigned branch | Whole tenant (H-01) |
| Accountant | حسابدار | students.read, finance.read/invoices.manage/collect/refund/payroll.manage, reports.finance | Academy/branch finance | Whole tenant |
| Teacher | مدرس | classes.read, sessions.read, attendance.read/mark/finalize, finance.payroll.view_own | Own classes/sessions | **Whole tenant** for reads; any session for writes (H-03) |
| Student | هنرجو | courses.read, classes.read, sessions.read, attendance.read, finance.read | Own data | **Whole tenant** for classes, invoices, installments, certificates, safety alerts, leave requests |
| Guardian | ولی | students.read, attendance.read, finance.read, finance.collect | Linked children | **Whole tenant** students/enrollments/contracts/invoices + cashier actions on any invoice |
| Organization Admin (B2B) | — | **No such role exists.** B2B endpoints are gated by `finance.read` / `finance.invoices.manage` (`P.cs:8552, 12463`). | — | MISSING (see §6) |
| "Member" (fallback) | — | none | — | Assigned when a user has no role (`P.cs:265-268`) |

### Role duplication / naming (prompt §36)

| Observation | Evidence | Recommendation |
|---|---|---|
| Server roles use PascalCase system names; the Flutter client checks **different** strings (`staff`, `manager`, `admin`, `owner`, `parent`) | `lib/experiences/shells.dart:316-375`, `shell_router.dart:73-78` | Canonical roles = the 8 server system roles. Client must switch on capabilities, not role strings. |
| `role: "admin"` in the users API maps to `AcademyOwner` | `P.cs:1346-1369, 1462-1479` | Remove alias; require explicit role id. |
| Only first role is put in the token (`roles[0].Name`) | `P.cs:274` | Emit all roles or none (capabilities are what matter). |
| `GET /admin/roles` returns freshly generated default roles with random ids; `POST /admin/roles` never persists | `P.cs:1108-1141` | Admins cannot see or manage real roles → fix before any permission redesign. |
| Canonical set proposed: `AcademyOwner`, `AcademyManager`, `BranchManager`, `Receptionist`, `Accountant`, `Teacher`, `Student`, `Guardian` (+ OPTIONAL `OrganizationAdmin` if B2B self-service is in scope). No overlapping duplicates exist server-side; the duplication is client/server naming drift. |

### Permission naming (prompt §35)

- Server constants are consistent: lowercase `resource.action` (`students.read`, `finance.payroll.view_own`) — `SharedKernel/AppPermissions.cs:6-62`. ✔
- The Flutter client invents capabilities that the server never issues: `student.manage`, `finance.view`, `course.manage`, `teacher.manage`, `kiosk.access`, `kiosk.checkin`, `events.manage` (`lib/core/capabilities.dart`, `lib/features/auth/application/auth_controller.dart:34-73`). The `Capability` enum is never used.
- ~13 endpoints carry `// TODO(authz)` placeholder mappings (e.g. `P.cs:3891, 6350, 6635, 6920, 7042, 7753, 8826, 8892, 9821, 9891, 10851, 11123, 11472`).
- **Recommended canonical standard:** `<resource>.<action>[.<scope>]`, plural resource, lowercase, e.g. `students.read.all` (staff) vs `students.read.own` / `students.read.linked` (self/guardian); `finance.payments.record_offline`, `finance.receipts.review`, `finance.discounts.manage`, `finance.cheques.manage`, `safety.read`, `forms.review`. The client must consume exactly these strings.

---

## 3. Authorization matrix — permission **and** data scope

Legend: **Current** = what the code does today (capability + effective scope). **Expected** = per role description / spec (`docs/09-SECURITY-MULTITENANCY.md`, Data & Form Spec). `T` = entire tenant, `B` = assigned branch(es), `Own` = caller's own records, `Linked` = children linked via `GuardianStudentLink` with the relevant flag, `Assigned` = classes/sessions where caller is teacher or substitute. ❌ = should be denied.

| Resource | Owner | Manager | Branch Mgr | Receptionist | Accountant | Teacher | Student | Guardian |
|---|---|---|---|---|---|---|---|---|
| **Students** (list/detail/360) | R/W · T ✔ | R/W · T ✔ | R/W · **T** → expected B | R/W · **T** → B | R · T (fin. fields) | **none today** (no students.read) but roster via other endpoints → Assigned | ❌ today none ✔ (own profile via /auth/me only) | **R · T (all students, 360, national codes)** → Linked (`HasEducationalAccess`) |
| **Guardians** | R/W · T | R/W · T | R/W · **T** → B | R/W · **T** → B | ❌ | ❌ | ❌ | ❌ today (no guardians.read) ✔ — but other guardians' names/signatures leak via contracts & pickup lists |
| **Teachers** | R/W · T | R/W · T | R · **T** → B | ❌ | ❌ (payroll only) | Own profile | Public name only | Public name only |
| **Courses / catalog** | R/W · T | R/W · T | R · T | R · T | – | – | R · T (catalog OK; internal `notes` leak, `P.cs:3180`) | – |
| **Classes** | R/W · T | R/W · T | R/W · **T** → B | R · **T** → B | – | **R · T** → Assigned | **R · T** → Own enrolled (or public catalog projection) | ❌ today → Linked children's classes |
| **Sessions** (today/weekly) | T | T | **T** → B | **T** → B | – | **T; `?teacherId=` bypass** → Assigned | **T** → Own | **T** (attendance.read) → Linked |
| **Session actions** (start/complete/substitute/checkout) | ✔ | ✔ | ✔ | – | – | **any session** → Assigned; substitute → ❌ (manager only) | ❌ | ❌ |
| **Attendance mark/confirm** | ✔ | ✔ | ✔ · T → B | ✔ · **T** → B | – | **any session, any person, even finalized** → Assigned, enrolled, open session | ❌ ✔ | ❌ ✔ |
| **Attendance finalize** | ✔ | ✔ | ✔ · T → B | ❌ ✔ | – | **any session** → Assigned | ❌ | ❌ |
| **Attendance correct** | ✔ | ✔ | ❌ | ❌ | – | ❌ | ❌ | ❌ |
| **Attendance read / safety alerts** | T | T | T → B | T → B | – | **all alerts** → Assigned | **all alerts** → ❌ / Own | **all alerts** → Linked |
| **Invoices** (list/detail/receipt) | T | T | T → B | T → B | T | ❌ ✔ | **R · T** → Own | **R · T** → Linked (`HasFinancialAccess`) |
| **Record offline payment / cancel invoice** | ✔ | ✔ | ✔ | ✔ | ✔ | ❌ | ❌ | **✔ on any invoice** → ❌ |
| **Online payment (gateway)** | – | – | – | – | – | – | Own | **any invoice + sandbox bypass** → Linked (`HasFinancialAccess`) |
| **Installments** | T | T | T | T | T | ❌ | **R · T** → Own | **R · T + "pay" without money** → Linked, via gateway only |
| **Receipt (card-to-card) review** | ✔ | ✔ | ✔ | ✔ | ✔ | ❌ | ❌ | **✔ (can approve own receipt)** → ❌ |
| **Wallet top-up / spend / refund** | ✔ | ✔ | ✔ | ✔ | ✔ | ❌ | ❌ | **✔ any student, no payment** → spend on Linked only |
| **Coupons / discounts** | ✔ | ✔ | **✔ (finance.collect)** | **✔** | ✔ | ❌ | ❌ | **✔ create 100% coupons** → ❌ |
| **Cheques** | ✔ | ✔ | ✔ | ✔ | ✔ | ❌ | **R · T** → ❌ | **R · T + mark Cleared** → ❌ |
| **Refunds** | ✔ | ❌ (no finance.refund) | ❌ | ❌ | ✔ | ❌ | ❌ | ❌ ✔ |
| **Expenses / POS / cashier** | ✔ | ✔ | R | R/W | R/W | ❌ | **R (expenses/POS via finance.read)** → ❌ | **R/W POS & settlements** → ❌ |
| **Payroll (manage)** | ✔ | ✔ | ❌ | ❌ | ✔ | ❌ | ❌ | ❌ |
| **Payroll (own payslips)** | – | – | – | – | – | `/my-payslips` Own ✔ | payroll *periods* visible (`P.cs:6584`) → ❌ | same → ❌ |
| **Enrollments / contracts** | T | T | T → B | T → B | – | ❌ | ❌ | **R · T incl. national codes, signatures; sign/verify-payment/delete by any user** → Linked read-only |
| **Certificates** | T | T | – | – | – | – | **R · T (grades)** → Own | – (public verify) |
| **Homework / report cards** | T | T | – | – | – | **grade/delete any** → Assigned | **R all report cards & submissions; submit as anyone** → Own | same → Linked |
| **Documents / files (storage)** | T | T | T | T | T | **any file, incl. hard delete** | **any file, incl. hard delete** → Own | **any file** → Linked |
| **Notifications / push / announcements** | ✔ | ✔ | – | – | – | **push/broadcast to anyone** → ❌ | **push/broadcast to anyone** → ❌ | same → ❌ |
| **Workflows / self-service requests** | ✔ | ✔ | – | – | – | **transition any instance** | **approve own request / final step** → ❌ | same → ❌ |
| **Reports / analytics / dashboards** | T | T | T → B | – | finance T | ❌ ✔ (reports.* not granted) | ❌ ✔ | ❌ ✔ — but `/parent/family-overview` returns first 5 students of tenant (`P.cs:10726`) |
| **Users / roles** | ✔ | **✔ incl. self-promotion to Owner** → cannot exceed own privileges | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| **Export** | tenant export stub (`P.cs:8587`) | – | – | – | – | – | – | – |

Per-role action summary (Can View / Create / Edit / Archive / Approve / Pay / Correct / Export) is in §5 below.

---

## 4. Consolidated findings

Severity scale per the audit brief (§42). Each CRITICAL/HIGH finding lists: Endpoint · Current · Expected · Why unsafe · Fix · Test. MEDIUM/LOW are tabulated.

### 4.1 CRITICAL (16)

#### SEC-01 — Hard-coded admin backdoor, anonymous auto-restore and auto-seed [A-01]
- **Endpoint:** `POST /api/v1/auth/login` — `P.cs:336-377`; `Infrastructure/.../DbSeeder.cs:79-91`; startup seed `P.cs:13303-13308`.
- **Current:** username `admin` + password `admin` or `Admin@123456` succeeds **regardless of stored hash** (`P.cs:374-375`); lockout reset for those passwords and 100 attempts allowed (`P.cs:341-346`); a soft-deleted admin is **restored by any anonymous login attempt** (`P.cs:357-364`); a missing admin causes the endpoint to **seed the database** (`P.cs:367`). Seeded admin = AcademyOwner (`*`).
- **Expected:** no password bypass; deleted accounts stay deleted; anonymous requests never seed; seeding only in Development.
- **Why unsafe:** full owner access to the first tenant for anyone on the internet; changing the admin password does not help.
- **Fix:** delete the bypass branches; gate `DbSeeder` behind `IsDevelopment()`; force password change on first login.
- **Test:** change admin password → `POST /auth/login {admin, Admin@123456}` must return 401 (today 200).

#### SEC-02 — Committed secrets and forgeable tokens [A-02, G §5]
- **Where:** JWT key in `src/backend/Acadora.Api/appsettings.json:14` + fallback literal `P.cs:163`; issuer/audience unchecked (`P.cs:173-174`); **Firebase service-account private key committed** (`src/backend/Acadora.Api/firebase-adminsdk.json`, tracked in git); DB password committed (`appsettings.json:11`); QR/TOTP secrets hard-coded (`P.cs:8598, 8621, 8639, 8688`); storage presign secret hard-coded (`Infrastructure/Adapters/LocalStorageAdapter.cs:14`).
- **Current:** anyone with repo access can mint a JWT for any tenant with any `perm`, send push notifications as the academy, and forge kiosk passes.
- **Expected:** secrets only from environment / secret store; startup fails if missing; issuer+audience validated.
- **Fix:** rotate **all** of the above immediately (git history retains them); move to env/secret store; validate iss/aud.
- **Test:** sign a JWT with the committed key for another `tid` with `perm=users.manage` → `GET /api/v1/users` must be 401.

#### SEC-03 — Default passwords with predictable usernames; spraying not throttled [A-03, R-06]
- **Where:** student `P.cs:1684-1686, 1718` (username = national code, password `123456`); guardian `P.cs:2106, 2127`; teacher `P.cs:2230, 2250`; staff `P.cs:2402, 2422`; users POST default `Admin@123456` (`P.cs:1222-1224`); login throttle keyed on username only (`P.cs:337, 347`); `isInitialPassword=false` always returned (`P.cs:401, 410`).
- **Current:** every auto-provisioned account (created on each registration) has a known password; one attempt per username is never throttled.
- **Why unsafe:** mass takeover of Guardian/Teacher accounts, chaining into SEC-07…SEC-10.
- **Fix:** OTP-only first login or random one-time password; enforce `MustChangePassword`; per-IP + global throttling.
- **Test:** create student with national code N → `POST /auth/login {N, "123456"}` must not issue a usable token.

#### SEC-04 — Privilege escalation via user management; cross-tenant role ids honoured [A-04]
- **Endpoints:** `POST/PUT/DELETE /api/v1/users` and `/admin/users`, `POST /users/{id}/reset-password` — `P.cs:1346-1369, 1457-1479, 1504-1576`; role loading `P.cs:263` (`IgnoreQueryFilters`).
- **Current:** an AcademyManager (`users.manage`) can `PUT /users/{self} {role:"admin"}` and becomes Owner on next login; can reset the Owner's password, disable or delete the Owner. Role ids from another tenant in `RoleIds` are honoured at login.
- **Expected:** a caller may only grant roles whose permissions ⊆ own; nobody but Owner can grant Owner/`*`; cannot modify self or higher-privileged users; RoleIds must belong to the tenant.
- **Test:** as Manager `PUT /users/{self} {role:"admin"}` → 403; `POST /users/{ownerId}/reset-password` → 403.

#### SEC-05 — Person-creation endpoints hijack, re-enable and re-role existing accounts [A-13, R-06]
- **Where:** `P.cs:1689-1713` (students), `2107-2120` (guardians), `2231-2243` (teachers), `2403-2415` (staff), `1227-1291` (users POST guardian branch).
- **Current:** if a user already exists with the username derived from the supplied mobile/national code — **including soft-deleted or deactivated users** — reflection clears `DeletedAtUtc`, sets `IsActive=true`, **re-points `PersonId`** and **replaces roles**; old password kept. A Receptionist can enter the Owner's mobile as a guardian and demote the Owner to Guardian; a registration that uses the parent's mobile turns the parent's own account into a Student account.
- **Expected:** 409 on username collision; never re-link/re-role from a people flow.
- **Test:** Owner username = mobile M; as Receptionist `POST /people/guardians {mobile:M}` → 409 (today Owner's roles become [Guardian]).

#### SEC-06 — Anonymous `/auth/register`: no phone proof, arbitrary tenant, cross-tenant person claim [A-07, R-05]
- **Endpoint:** `POST /api/v1/auth/register` — `P.cs:544-677` (tenant = first active tenant `P.cs:586-587`; person lookup across tenants `P.cs:572-584`; bind `P.cs:599-625`).
- **Current:** no OTP; attaches the new login to any existing Person (any tenant) with that phone and returns the person's name.
- **Why unsafe:** identity hijack — once row scoping by PersonId is added, the attacker inherits the victim's data.
- **Fix:** OTP-verified phone; explicit tenant (slug/invite); tenant-scoped lookup; never bind to an existing Person without verification.
- **Test:** staff creates Person P (phone X, no user); attacker registers with X → must get 409/challenge.

#### SEC-07 — Guardian holds cashier powers (`finance.collect`) on any invoice / wallet / cheque / coupon / POS [B-01, B-02, B-04, B-05, C-03, C-04, C-05, C-11, C-24]
| Action | Endpoint | Evidence |
|---|---|---|
| Record arbitrary payment on any invoice (even cancelled; ledger credit) | `POST /finance/invoices/{id}/payments` | `P.cs:5677-5764` (Result ignored `5714`) |
| "Pay" any installment with no gateway | `POST /parent/installments/{id}/pay`; `POST /finance/installments/{id}/pay` | `P.cs:5826-5870`; `P.cs:10126-10156` |
| Submit and **self-approve** manual receipt; approver id from body | `POST /finance/payments/receipts`, `/receipts/{id}/review` | `P.cs:6220, 6256-6315` |
| Cancel any unpaid invoice | `POST /finance/invoices/{id}/cancel` | `P.cs:5767-5779` |
| Top up / spend / refund any student's wallet without payment | `/api/v1/wallet/*` (group = FinanceCollect) | `P.cs:9125-9209` |
| Register cheque, mark **Cleared** | `/api/v1/cheques/*` | `P.cs:9043, 9091` |
| Create/toggle/delete coupons incl. 100% | `/api/v1/finance/coupons` | `MFE.cs:136-297` |
| Edit POS terminals, approve cashier settlements | `/finance/pos-terminals`, `/finance/cashier-settlements` | `MFE.cs:1062-1138, 1165, 1203` |
- **Expected:** Guardian may only *initiate online payment* for a linked child's invoice when `HasFinancialAccess`; all offline recording, cancellation, approval, coupon, cheque and POS operations are staff-only.
- **Fix:** remove `finance.collect` from Guardian; introduce `finance.pay_online.linked` for guardians and staff-only permissions (`finance.payments.record_offline`, `finance.receipts.review`, `finance.discounts.manage`, `finance.cheques.manage`, `finance.pos.manage`); derive actors from claims; maker ≠ checker.
- **Test:** Guardian → `POST /finance/invoices/{otherFamilyInvoice}/payments {amountRials: total}` → 403 (today 200 and invoice `Paid`).

#### SEC-08 — Client can force the always-successful sandbox gateway in production [B-03]
- **Endpoints:** `POST /finance/payments/initiate` (`P.cs:5934-6051`), `POST /finance/payments/verify` (`P.cs:6054-6185`).
- **Current:** `isSandbox` is true if `dto.Gateway=="SANDBOX"` or `dto.ApiKey` is blank / starts with "SANDBOX" (`P.cs:5969-5974, 6095-6100`); `PayPingSandboxGateway.VerifyPaymentAsync` always returns success (`Modules.Finance/Domain/Gateways/PayPingSandboxGateway.cs:29-48`); verify then records payment and credits ledger. `CallbackUrl` and `AmountRials` also come from the client (open-redirect / amount override). Additionally the DI binding for the infrastructure gateway is `PayPingSandboxPaymentGateway` (`P.cs:146`).
- **Expected:** gateway mode/key from tenant config only; sandbox disabled outside Development; server-defined callback and amount.
- **Test:** in Production, initiate with `gateway:"SANDBOX"` then verify with `apiKey:"SANDBOX"` → 400/403, invoice unpaid.

#### SEC-09 — Student and Guardian read the whole tenant's financial data (`finance.read`) [B-06, B-07, B-08, C-04, C-05, C-20, B-30]
| Data | Endpoint | Evidence |
|---|---|---|
| All invoices (student id, totals, paid, remaining) | `GET /finance/invoices` | `P.cs:5445-5464` |
| All installments, or any student's by `?studentPersonId=` | `GET /parent/installments` | `P.cs:5800-5824` |
| Any invoice's installments | `GET /finance/installments?invoiceId=` | `P.cs:10106` |
| Any invoice receipt (name, amounts) | `GET /parent/invoices/{id}/receipt` | `P.cs:5872-5897` |
| All cheques (Sayad id, amount) | `GET /cheques` | `P.cs:9077` |
| Expenses, POS terminals, cashier settlements | | `P.cs:10809`; `MFE.cs:1055, 1145, 1220` |
| Payroll periods | `GET /finance/payroll/periods` | `P.cs:6584` |
- **Expected:** Student → own; Guardian → linked children with `HasFinancialAccess`; staff finance data staff-only.
- **Test:** Student token → `GET /finance/invoices` returns only rows with `StudentPersonId == self`.

#### SEC-10 — Guardian (`students.read`) reads every child's personal data, contracts and signatures [A-05, A-06, B-09, B-19, C-06 (reads), C-08, A-17]
| Data | Endpoint | Evidence |
|---|---|---|
| All students + mobile + emergency contact | `GET /people/students` | `P.cs:1599-1631` |
| Any student 360 (national code, phone, invoices, balance, notes) | `GET /people/students/{id}/360` | `P.cs:1751-1792` |
| All enrollments; detail with `studentNationalCode`; contract with **parent signature base64**; installment plan | `GET /academic/enrollments[/{id}[/contract|/installments]]` | `P.cs:4171-4828` (NC `4253, 4289`; signature `4757`) |
| Enrollment contracts: national codes, address, health/allergy notes, signatures (cached tenant-wide) | `GET /academic/enrollment-contracts[/…]` | `P.cs:11820, 11903, 11955` |
| Authorized pickup persons (national code, phone, photo); digital ID card | `/parent/...pickup`, `/digital-id` | `P.cs:10669, 10963` |
| Custom-field values of any entity (often PII/medical) | `GET /custom-fields/values/{entityId}` | `P.cs:6822` |
| Name oracle by national code / mobile | `POST /people/students/duplicate-check` | `P.cs:1795-1814` |
- **Expected:** linked children only (`HasEducationalAccess`), national code masked for non-staff, signatures via audited endpoint only.
- **Test:** Guardian with one child → `GET /people/students` returns 1 row; `/360` for unrelated id → 403/404.

#### SEC-11 — Child-safety alerts for the whole tenant readable by Students/Guardians/Teachers [B-11]
- **Endpoint:** `GET /api/v1/academic/safety-alerts` (`attendance.read`) — `P.cs:5381-5408`. Returns name, description, resolution notes; filterable by any `studentPersonId`.
- **Expected:** staff safety role; guardian → linked; teacher → own sessions.
- **Test:** Student token → 403.

#### SEC-12 — File storage: any user downloads or permanently deletes any file [C-01, C-02]
- **Endpoints:** `GET /storage/download/{fileId}`, `GET /storage/files/{id}/metadata`, `DELETE /storage/files/{id}`, `POST /storage/presigned-url` — `SE.cs:68, 99, 119, 139` (login only; `File.Delete` physical). `VerifyPresignedDownloadSignature` is never called; HTML/SVG served inline (stored XSS).
- **Expected:** file metadata with owner/entity; `CanAccessFile`; soft delete; signed-URL verification; `Content-Disposition: attachment` for active types.
- **Test:** Student B downloads Student A's upload → 403.

#### SEC-13 — Enrollment-contract write endpoints open to any logged-in user [C-06 (writes), R-04]
- **Endpoints:** `POST /academic/enrollment-contracts/{id}/verify-payment` (`P.cs:12198-12236`, `ApprovedBy` free text), `POST …/{id}/sign` (`P.cs:12168-12196`, re-sign overwrites), `DELETE …/{id}` (`P.cs:12238-12277`, also soft-deletes the student's *first* enrollment), `GET …/{studentId}` creates a contract on read (`P.cs:11903-11915`). All `RequireAuthorization()` only.
- **Expected:** staff permission for verify-payment/delete; guardian self-sign only for own linked child, once; no writes on GET.
- **Test:** Student token → `POST …/verify-payment` → 403.

#### SEC-14 — Self-service form requests: self-approval and tenant-wide listing [C-07]
- **Endpoints:** `/api/v1/forms/requests` submit/list/approve/reject — `P.cs:11733, 11761, 11789, 11803` (login only; list without parameter returns all; approve takes `StaffPersonId` from body).
- **Test:** Student submits and approves own request → 403 on approve.

#### SEC-15 — Registration trusts client price, fabricates ids, confirms without payment [R-01, R-02]
- **Endpoint (used by Flutter):** `POST /academic/enrollment-contracts/full-registration` — `P.cs:12027-12166`; DTO `Modules.Academic/Validation/AcademicValidators.cs:549-576`.
- **Current:** `TuitionFeeRials/DiscountRials/FinalPayableRials` from client stored as-is; `ClassGroupId ?? Guid.NewGuid()`, `CourseId ?? Guid.NewGuid()`, `studentPersonId = Guid.NewGuid()` on person failure (`P.cs:12083-12091`); enrollment `Confirmed` immediately (`P.cs:12102`); no invoice, capacity or duplicate check. Detailed in `05-registration-audit.md`.
- **Test:** any `students.create` holder registers with `finalPayableRials: 0` → must be rejected / server-priced.

#### SEC-16 — Guardian app displays other families' data (client manifestation of SEC-09/10) [F-01, F-02, F-03]
- Report-card tab shows `list.first` of **all tenant evaluations** (`lib/features/evaluations/application/evaluations_controller.dart:50-59`; `evaluations_repository.dart:224-252`).
- Invoices tab lists **all tenant invoices**; wallet uses hard-coded person id `00000000-…-0001` (`lib/features/finance/presentation/invoices_and_wallet_screen.dart:51-70`; `payment_repository.dart:202-228`).
- Dashboard fetched by client-supplied `guardianId`, with fuzzy name-substring fallback over in-memory contracts that matches all forms with an empty parent name (`lib/features/parent/data/parent_repository.dart:137-222`).
- **Fix:** server `/me/...` endpoints (depends on RC-1) + remove client-side filtering.

> CRITICAL count = **16** (SEC-01…SEC-16).

### 4.2 HIGH (25)

| ID | Finding | Endpoint / evidence | Expected | Test |
|---|---|---|---|---|
| **H-01** | **No branch scoping anywhere** — BranchManager/Receptionist see and modify all branches [A-09] | `TenantMiddleware.cs:52-61`, `Context.cs:45-51`, `P.cs:277-301`; all lists tenant-only; room DELETE skips `CanAccessBranch` (`P.cs:1049`) | Emit `branch` claims from `AppUser.AssignedBranchIds`; empty set = no access for branch roles; filter by `BranchId` on list/detail/search/dropdown/report | BranchManager(B1) → `GET /academic/classes?branchId=B2` → 403/empty |
| **H-02** | Deactivated users can still log in (password & OTP) [A-08] | `P.cs:353-354, 377, 509-511` | Reject `!IsActive`; revoke refresh tokens | Deactivate T → login → 401 |
| **H-03** | Teacher can act on **any** session: start/complete/substitute/checkout, mark/quick-mark/confirm/finalize [A-12, B-12] | `P.cs:3540-3594, 4928, 4984, 5133, 5166` | Caller == `session.TeacherPersonId`/substitute unless `sessions.manage`; substitute assignment = `classes.schedule` | Teacher A finalizes B's session → 403 |
| **H-04** | `/mark` rewrites attendance on **finalized/cancelled** sessions and for **non-enrolled** persons, bypassing correction + ledger reversal [B-13] | `P.cs:4928-4981, 4996`; `Modules.Academic/Domain/Attendance.cs:268-283` | Reject non-open session; require active enrollment | Finalize → `/mark` change → 409 |
| **H-05** | Teacher confirmation that gates finalize/payroll is spoofable (teacher id from body; receptionist can confirm) [B-14] | `P.cs:5133-5164, 5103-5116, 5176` | Confirmer from claims == session teacher | Receptionist confirm → 403 |
| **H-06** | Guardian reads any student's timeline [A-10]; Students/Guardians read all teachers' leave requests [A-11] | `P.cs:1817-1856`; `P.cs:3929-3972` | Linked / own / reviewer | Student → `GET /leave-requests` → 403/[] |
| **H-07** | Parent dashboards trust path ids / return wrong children [B-10, C-10] | `GET /b2c/parents/{guardianId}/dashboard` `P.cs:7391-7474`; `/parent/family-overview` returns `StudentProfiles.Take(5)` with fabricated balances `P.cs:10726-10757` | `/me` dashboard from claims | Guardian A with B's id → 403 |
| **H-08** | Workflow inbox/transition by any authenticated user; next step & final flag from client [B-16] | `P.cs:7045, 7065-7100` | Role/capability per step from definition | Student transition `IsFinalStep=true` → 403 |
| **H-09** | Form signatures and submitter identity forgeable [B-17] | `P.cs:6923, 6971-6991`; `P.cs:4761` | Signer = authenticated person; IP/UA from HttpContext | A signs B's submission → 403 |
| **H-10** | Certificates: students list all (grades); anonymous `/certificates/{id}/verify` says **any id is authentic**; revoke not persisted; cross-tenant anonymous lookup with ~32-bit codes and no rate limit [B-18, C-18, B-27] | `P.cs:7680, 7711`; `P.cs:13064-13079`; `P.cs:7735-7748`; `P.cs:10762`; `Modules.*/CertificateEntities.cs:56` | Own certs; single real verifier; persisted revoke; rate limit; tenant-bound codes | `GET /certificates/{randomGuid}/verify` → not authentic |
| **H-11** | Reflected XSS on anonymous payment callback page; always shows "success" [B-29] | `P.cs:6188-6218` (interpolation `6212-6213`) | HTML-encode; static page | `?code=<script>` → encoded |
| **H-12** | Kiosk/QR: global TOTP secrets, optional token on scan, teacher generates any student's QR, cross-tenant user load [C-12] | `P.cs:8596-8760` | Per-tenant/per-user secrets from secret store | Forged token → rejected |
| **H-13** | Child pickup verification never checks the authorized list; kiosk client fabricates pickup persons and `confirmChildPickup` is a no-op [C-09, F R11-13] | `P.cs:10687`; `lib/features/kiosk/data/kiosk_repository.dart:95-180` | Verify against `GuardianStudentLink.CanPickup` / authorized persons | Unlisted name → rejected |
| **H-14** | Homework & report cards: students/guardians read all; submit as any student; any teacher grades/deletes any; physical deletes [C-13] | `MFE.cs:681, 703, 726, 873, 961-1048, 664, 1042`; `P.cs:10882, 10914` | Own/linked/assigned; soft delete | Student lists `/academic/evaluations` → own only |
| **H-15** | Acting on behalf of others (login only): renewal offers accept/decline, makeup requests, waitlist, NPS, gamification points/redemptions, B2C requests [C-14, C-16, B-22] | `P.cs:10314, 10342, 10175, 8896, 10580, 9825, 9858, 7476` | Person from claims; linked check | Student A files for B → 403 |
| **H-16** | Any user can push to any user / raw FCM token / broadcast to tenant [C-19] | `P.cs:13368, 13422, 11127` | Staff comms permission | Student broadcast → 403 |
| **H-17** | Event/workshop tickets issued with client-supplied paid amount; event detail exposes attendee phones to students [C-21] | `P.cs:13618, 11249, 13485` | Server price + payment; mask PII | Register with `paid=0` for paid event → rejected |
| **H-18** | Payroll: a **GET** persists a fabricated 5.6M-toman payslip that can then be approved/paid; hard-coded IBAN fallback [C-23] | `P.cs:11480, 11612` | No writes on GET; no fake data | GET twice → no new payslip rows |
| **H-19** | B2B share calculation writes a contract under `finance.read` [C-15] | `P.cs:8554` | Write perm | Student → 403 |
| **H-20** | Tenant isolation fail-open: empty tenant ⇒ all rows; RLS bypassed by superuser; `X-Tenant-Id` header trusted; anonymous endpoints read cross-tenant [A-14, C-32] | `AppDbContext.cs:299…`; `PostgresTenantCommandInterceptor.cs:31`; `appsettings.json:11`; `TenantMiddleware.cs:25-28` | Deny when tenant empty; `NOBYPASSRLS` app role; header only on allow-listed anonymous routes | App role without `app.tenant_id` → 0 rows |
| **H-21** | Offline sync accepts any command from any role, marks it "Applied" without applying, idempotency by CommandId only, `/pull` returns tenant-wide feed; conflict resolve is a no-op (rule 7) [C-17, G] | `P.cs:8215-8313, 12987-13016`; `Modules.Core/Domain/OfflineSyncEngine.cs:22-58` | Apply commands with session-ownership checks; scope by (tenant,user,device) | Teacher pushes mark for other teacher's session → rejected |
| **H-22** | Flutter offline login fallback to seeded `admin/admin` (`*` capabilities) on any connectivity failure; plaintext passwords in unencrypted SQLite [F R11-1, R11-2] | `lib/features/auth/data/auth_repository.dart:101-161`; `lib/core/database/app_database.dart:194-233`; `users_repository.dart:231-243` | No offline login except for cached attendance session of the same user | Airplane mode + admin/admin → denied |
| **H-23** | Flutter simulates payment success on any server error; wallet pay/top-up only changes local state [F R11-4, R11-5] | `lib/features/finance/data/payment_repository.dart:254-356`; `payping_payment_sheet.dart:70-106`; `invoices_and_wallet_screen.dart:415-527` | Show real server result | Force 500 on verify → UI shows failure |
| **H-24** | Flutter role mapping is wrong: AcademyManager/BranchManager land in Teacher shell, Receptionist/Accountant in Parent shell, Guardian's allowed experiences include staff+kiosk; unknown experience falls through to StaffShell; many staff modules ungated (card-to-card approval, discounts, IBAN settings); **debug log console visible to all roles**; Student can open staff registration wizard [F §1-2] | `lib/experiences/shell_router.dart:73-78, 157-169, 190-199`; `auth_controller.dart:34-73, 223-240`; `shells.dart:257-262, 1294-1458` | Capability-driven navigation from server perms | Log in as Guardian → no staff/kiosk switch, no debug console |
| **H-25** | Teacher app gets the parents' request approval center with approve/reject, using hard-coded `staffPersonId 1111…` [F-10] | `lib/experiences/teacher_shell.dart:81`; `lib/features/requests/data/requests_repository.dart:490-531` | Hide; server must reject | Teacher approve → 403 |

### 4.3 MEDIUM (24)

| ID | Finding | Evidence |
|---|---|---|
| M-01 | Student/Teacher list every class in tenant; course-offering internal `notes` exposed [A-15] | `P.cs:3313-3403, 3180, 3212` |
| M-02 | Weekly schedule `?teacherId=` bypass; students get all [A-16] | `P.cs:3849-3861` |
| M-03 | OTP: 5-digit `Random.Shared`; in-memory per-instance limiter; **mock SMS gateway registered unconditionally and keeps all OTPs in memory** [A-18] | `P.cs:64, 431, 481`; `IranSmsGateways.cs:54-69` |
| M-04 | User enumeration (`register.user_exists` across tenants), per-username-only throttle [A-19] | `P.cs:580-583, 337` |
| M-05 | Anonymous tenant onboarding without owner-mobile verification [A-20] | `P.cs:757-796` |
| M-06 | Guardian link management: physical delete (rule 4), any Person accepted as guardian, pickup rights toggled without dual control/reason [A-21] | `P.cs:1990, 2032-2053` |
| M-07 | Finalize: no concurrency guard (double debit), cancelled sessions accepted, Result ignored [B-15] | `P.cs:5166-5276`; `AppDbContext.cs:891` |
| M-08 | Enrollment POST integrity: no dup/capacity on simple POST, uncapped discount, `CountAsync()+1` invoice numbers [B-20] | `P.cs:4318-4364, 4586, 4617` |
| M-09 | Referral apply credits any account repeatedly; user id stored as person id [B-21, C-28] | `P.cs:7566-7614, 10992, 11011-11031` |
| M-10 | Idempotency missing/optional on ≈45 financial POSTs (rule 8); only `/payments/initiate` requires it; key in body, not header [B-24] | table in B-24; `P.cs:5937` |
| M-11 | Any teacher/receptionist acknowledges/resolves any safety alert [B-26] | `P.cs:5410, 5424` |
| M-12 | Stubs reporting success on security-relevant operations (cert revoke, gateway config w/ ApiKey, SMS wallet charge, statement fabricated) [B-27] | `P.cs:5781, 5900, 5922, 6691, 7735` |
| M-13 | Gallery: upload as any student; featured list skips media-consent (I-9); unlimited likes [C-22] | `P.cs:11375, 11401, 11429` |
| M-14 | Anonymous landing-lead endpoint without rate limit/captcha; cross-tenant page lookup [C-25] | `P.cs:9457` |
| M-15 | Webhook SSRF (any absolute URL incl. internal) and secret echoed [C-27] | `P.cs:8510`; `AutomationAndB2BValidators.cs:47` |
| M-16 | Geofence trusts client coordinates [C-29] | `P.cs:9563` |
| M-17 | Audit interceptor serialises `PasswordHash` and `NationalCode` into audit log readable over API; physical deletes logged as "SoftDelete" [G] | `Infrastructure/Persistence/AuditSaveChangesInterceptor.cs:23-32, 89, 118+` |
| M-18 | CORS `AllowAnyOrigin`; Swagger in all environments [A-23] | `P.cs:105-113, 219-226` |
| M-19 | Teacher reads tenant-wide evaluations/classes filtered client-side; assignments scoped by name string [F-11] | `lib/features/evaluations/presentation/teacher_report_cards_management_screen.dart:37-51` |
| M-20 | Guardian requests submitted with client ids; invalid ids replaced by `1111…`/`0000…` GUIDs [F-12] | `lib/features/requests/data/requests_repository.dart:308-313, 407-431` |
| M-21 | Static in-memory stores (enrollment contracts with national codes/phones) not cleared on logout → next user on shared tablet inherits data [F-13] | `lib/features/staff/data/staff_repository.dart:382-390`; `auth_controller.dart:253-256` |
| M-22 | Tenant Jitsi moderator JWT and API key delivered to every client [F-14, C-31] | `MFE.cs:403`; `lib/features/online/...config.dart:146-148` |
| M-23 | Client logs full URIs and raw error bodies; FCM tokens printed; server logs FCM tokens (rule 9) [F §6, G] | `lib/core/network/api_client.dart:141-155, 457-500`; `FirebasePushProvider.cs:79, 102` |
| M-24 | Flutter sends no Idempotency-Key and Dio auto-retries non-idempotent POSTs up to 3× [F §6] | `lib/core/network/api_client.dart:185-253` |

### 4.4 LOW (14) and INFO

| ID | Finding | Evidence |
|---|---|---|
| L-01 | Cross-tenant username resolution at login/OTP (`FirstOrDefault`) [A-22] | `P.cs:353, 505-509` |
| L-02 | Password change/reset does not revoke refresh tokens [A-24] | `P.cs:466, 1572` |
| L-03 | Timeline author always null (`ClaimTypes.NameIdentifier` with `MapInboundClaims=false`) [A-25] | `P.cs:169, 1869` |
| L-04 | FK ids in bodies not validated against tenant/type (room branch, class teacher, placement assessor, users `PersonId`) [A-26] | `P.cs:1028, 3447, 3905, 1318` |
| L-05 | Leave-request review allows self-approval [A-27] | `P.cs:4120-4167` |
| L-06 | Feedback/NPS spoofable and stuffable [B-23] | `P.cs:7838, 7863` |
| L-07 | Refund approver from body; amount unbounded [B-25] | `P.cs:6376-6440` |
| L-08 | `DateTime.UtcNow` instead of `IClock` (517 occurrences; rule 3) [B-28, G] | e.g. `P.cs:4910` |
| L-09 | Today's sessions list tenant-wide for Student/Guardian [B-31] | `P.cs:4908` |
| L-10 | Notifications inbox compares UserId to PersonId; mark-read any [C-26] | `P.cs:11694, 11718` |
| L-11 | `/healthz/ready` leaks tenant count + exception text; `/healthz/outbox` anonymous [C-30] | `P.cs:13205, 13228` |
| L-12 | Stubs: WebAuthn register any `UserId` (becomes takeover if persisted), PKI throwaway key, messaging threads without participants, documents/excursions/raffle/report builder fake [C-31] | `P.cs:9951, 9539, 12954, 8829` |
| L-13 | Cleartext HTTP base URLs in client [F R11-18] | `lib/core/network/api_endpoints.dart:2`; `flavor_config.dart:48` |
| L-14 | GET `/admin/branches` writes a branch when list empty [A-29] | `P.cs:873-885` |
| INFO | Roles/audit-log admin endpoints are fake (hide abuse) [A-28]; cache keys tenant-scoped only — must include scope once row filtering is added [A-30]; no exact route collisions but 3 divergent certificate verify routes [C-33] | `P.cs:1108-1141, 1585-1593`; `TenantCacheService.cs:20-26` |

---

## 5. Per-role access verdict (Can View / Create / Edit / Archive / Approve / Pay / Correct / Export)

| Role | View | Create | Edit | Archive/Delete | Approve | Pay | Correct | Export | Verdict |
|---|---|---|---|---|---|---|---|---|---|
| Owner | T ✔ | ✔ | ✔ | ✔ (some physical deletes) | ✔ | – | ✔ | stub | OK (but backdoor SEC-01) |
| Academy Manager | T ✔ | ✔ | ✔ | ✔ | ✔ | – | ✔ | – | **Over-permitted** via SEC-04 (can become Owner) |
| Branch Manager | **T** (should be B) | ✔ | ✔ | ✔ | leave review, finalize | collect | ❌ | – | **Over-scoped** (H-01) |
| Receptionist | **T** | students/guardians/invoices/leads | ✔ | leads soft | **coupons, receipts, cheques** | collect | ❌ | – | **Over-permitted**: can create coupons, approve card-to-card receipts, mark cheques cleared, demote Owner via SEC-05. Cannot approve refunds ✔, cannot manage payroll ✔, cannot change roles ✔ |
| Accountant | T | invoices, payroll | ✔ | – | refunds, payroll | collect | – | – | Scope T (should be per academy/branch policy) |
| Teacher | **T classes/sessions/alerts** | attendance, homework | **any session, any report card** | **delete any report card/assignment (physical)** | parents' requests (client) | – | – | – | **Over-scoped** (H-03, H-04, H-14) |
| Student | **T classes, invoices, installments, certificates, cheques, alerts, leave requests, files** | requests/NPS/submissions **as anyone** | – | **any file (hard delete)** | **own self-service request, workflow final step** | – | – | – | **Broken isolation** |
| Guardian | **T students (PII), enrollments, contracts, invoices, alerts** | receipts, requests as anyone | – | cancel any invoice; any file | **own receipt; workflows; contract verify-payment** | **any invoice; free installment settlement; wallet top-up** | – | – | **Broken isolation + financial fraud surface** |

---

## 6. Organization Admin (B2B)

No `OrganizationAdmin` role, organization-user link, or organization-scoped endpoint exists. B2B/B2B2C endpoints (`/api/v1/b2b` `P.cs:8552`, `/api/v1/academic/b2b` `P.cs:12463`) are staff-only via `finance.read` / `finance.invoices.manage`. Status: **MISSING** for self-service; not a bug unless the spec requires org self-service (Data & Form Spec lists B2B under staff operations → treat org self-service as OPTIONAL RECOMMENDATION).

---

## 7. What is already correct (keep)

- Every endpoint carries an explicit auth annotation (coverage test).
- `/finance/payroll/teacher/my-payslips` correctly scopes to the caller (`P.cs:11569`).
- Leave-request create/update/cancel check ownership (`P.cs:3974-4118`).
- Attendance correction writes compensating ledger entries and is limited to `attendance.correct` (Manager/Owner) (`P.cs:5279-5378`).
- No `UPDATE` on ledger rows was found (rule 5 holds at code level).
- Refresh-token rotation with device binding and reuse detection (`P.cs:679-739`).
- Card numbers masked in payment responses (`P.cs:6081`); request logging redacts query strings.

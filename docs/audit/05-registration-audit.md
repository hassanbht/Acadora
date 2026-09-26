# 05 — Registration Workflow Audit (Backend + Flutter)

> Audit date: 2026-09-25 · Commit `8315d75` · Read-only. Security-relevant registration findings are also consolidated in `03-authorization-audit.md` (SEC-03, SEC-05, SEC-06, SEC-13, SEC-15). Test cases: `10-test-scenarios.md` §7.

Scope: registration, enrollment, pricing, placement, waitlist and contract flows in backend and Flutter.

Paths are shortened as follows:
- `P.cs` = `src/backend/Acadora.Api/Program.cs`
- `AV.cs` = `src/backend/Acadora.Modules.Academic/Validation/AcademicValidators.cs`
- `CV.cs` = `src/backend/Acadora.Modules.Core/Validation/Validators.cs`
- `ENR.cs` = `src/backend/Acadora.Modules.Academic/Domain/EnrollmentAndPlacement.cs`
- `ES.cs` = `src/backend/Acadora.Modules.Academic/Domain/EnrollmentService.cs`
- `FIN.cs` = `src/backend/Acadora.Modules.Finance/Domain/FinanceEntities.cs`
- `CES.dart` = `src/mobile/acadora_mobile/lib/features/staff/presentation/screens/comprehensive_enrollment_screen.dart`
- `SR.dart` = `src/mobile/acadora_mobile/lib/features/staff/data/staff_repository.dart`

---

> **Status (2026-09-26) — Phase 4 implemented** (`docs/registration-domain-decision.md` §16–§28, `docs/BUILD-CHECKLIST.md` → "Remediation Roadmap — Phase 4"):
> - **R-19:** registration contracts are versioned snapshots, linked to the registration and signed before approval.
> - **R-26:** a payer or family billing account can be set on the registration.
> - **R-28:** the legacy local edit is replaced by server edit (`PUT /registrations/{id}`, immutable financial fields).
> - **Refund 500:** fixed; refunds are append-only accounting.
> - **B2C:** online checkout through SizPay/PayPing via one server pipeline. The fake client-side payment success is removed.
> - **Discounts:** sibling and referral discounts are server-side.
> - **Waitlist:** offer expiry now runs as a job.
> - **Student Number:** added.
> - **Catalog:** the N+1 is fixed.
> - **`b2b/bulk-enroll`:** retired.
> - **Still open:** R-24 (bigint money), per-tenant gateway credentials, the consolidated multi-child invoice, R-27 for legacy screens outside the new flow.

> **Status (2026-09-26) — Phase 3 implemented** (`docs/registration-domain-decision.md`, `docs/BUILD-CHECKLIST.md` → "Remediation Roadmap — Phase 3"):
> - Fixed: R-01 (server price), R-02 (no placeholder ids — legacy paths return 410), R-03 (one atomic idempotent command; Flutter no longer fakes success), R-07 (national-code/name+mobile duplicate check on quick create), R-08 (row-locked capacity), R-09 (partial unique index, created only when data is clean), R-10 (Registration persisted, Enrollment on approval), R-11 (placement/approval/installment/discount/online flags enforced), R-12 (payment approves the registration; invoice ↔ registration ↔ enrollment linked), R-13 (single waitlist, no invoice while waitlisted), R-14 (Idempotency-Key), R-15/R-16/R-17/R-18 (minimal new-student fields, guardian only for minors, birth date kept, no fabricated values in the new flow), R-21 (offering/level only; no hardcoded prices), R-22 (coupon validated/locked server-side; manual discount needs `finance.invoices.manage` + reason), R-23 (registration invoices use the locked counter), R-25 (class/course/offering/branch/term window checked; gender still missing), R-29 (scoped student search), R-06 for the registration path (no login provisioning).
> - Still open: R-04/R-05 were handled in Phase 0/1; R-19 (contract snapshot — the new flow issues no contract), R-20 partially (breakdown now on the registration), R-24 (bigint money), R-26 (Family billing), R-27 for the legacy screen (the new wizard is fully localized), R-28 (legacy edit path), `b2b/bulk-enroll`.

## VERDICT: **Needs Major Changes**

There are **three separate server-side registration paths**. The one the Flutter app actually calls (`POST /academic/enrollment-contracts/full-registration`) is the weakest:
- it trusts prices sent by the client;
- it makes up placeholder IDs;
- it confirms the enrollment with no payment and no capacity check;
- it creates no invoice.

The better path (`POST /academic/enrollments/wizard`) is only reached by tests. The spec's `Registration` entity (`RegistrationApplication`) exists in code but is never persisted. The Flutter screen is one large 5-tab form. Its problems:
- it requires national code, father's name, address, motivation and referral source;
- it types the guardian twice;
- it never runs duplicate detection;
- it fills in fake placeholder data;
- it reports success even when every server call failed.

---

## 0. Specs read and which one wins

| Spec | Scope | Authority |
|---|---|---|
| `docs/Acadora – Data & Form Specification.md` (DFS) §3, §10–§17, §21–§26, §34–§35 | Forms, required fields, wizard steps, statuses | **Authoritative for forms/UX and the Registration ≠ Enrollment split.** Its §1 says so explicitly ("all developers, AI coding agents… use the same terminology and business rules"). |
| `docs/02-DOMAIN-MODEL.md` | Aggregates, invariants I-1…I-17, state machines, BillingAccount | **Authoritative for invariants** (its header says "source of truth for the domain model"). |
| `docs/05-FINANCE-SPEC.md` | Money, invoice, installment, idempotency | Authoritative for finance rules. |
| `docs/06-FORMS-WORKFLOW-SPEC.md` | Dynamic form/workflow engine (Phase 2) | Informative only; lists a "ثبت‌نام" template. |
| `docs/implementation_plan-final.md` | Status narrative | Not normative; its claims are partly wrong (see R-33). |
| `docs/BUILD-CHECKLIST.md` | Claimed status | Not normative; several `[x]` items are false (R-33). |

**Conflicts to resolve (AGENTS rule "stop and ask" applies):**
- **Enrollment state machine.** Three versions disagree:
  - DFS §17.2: `Pending/Active/Suspended/Completed/Dropped/Cancelled`, plus a separate Registration status in §16.2 (`Draft/PendingApproval/PendingPayment/Approved/Rejected/Cancelled`).
  - 02-DOMAIN §4.2: `Lead→Trial*→Confirmed→Active→Completed/Suspended/Withdrawn`, plus `Waitlisted`.
  - Code (`ENR.cs:19-28`): `PendingPayment/Confirmed/Waitlisted/Cancelled/Transferred/Dropped/Completed`.
  - `db/schema.sql:273-275`: a fourth variant.
- **Product hierarchy.** DFS §16.1 uses `Branch→Department→Course→Offering→Class` and has no Level. 02-DOMAIN uses `Course→CourseLevel→ClassGroup`. The code has both: `ClassGroup.CourseLevelId` is required and `CourseOfferingId` is optional (`AcademicCatalog.cs:722-723`).
- **Recommendation:** DFS wins on the Registration vs Enrollment split and on form fields. 02-DOMAIN wins on invariants (I-10 capacity, I-15 idempotency, Family BillingAccount). A `domain-guardian` must merge the state machines before any code change.

---

## 1. End-to-end flow: actual vs conceptual

### 1.1 Server registration paths

| # | Endpoint | Used by | Behaviour |
|---|---|---|---|
| A | `POST /api/v1/academic/enrollment-contracts/full-registration` (`P.cs:12027-12166`) | **Flutter, the only real path** (`SR.dart:698-734`) | Always creates a new Person. Enrollment `Confirmed` immediately. No capacity, invoice, dedupe, age, prerequisite or placement checks. Price comes from the client. |
| B | `POST /api/v1/academic/enrollments/wizard` (`P.cs:4367-4733`) | Tests only (`RegistrationWizardApiTests`); **no Dart caller** | Most complete: dedupe (national code only), guardian link, duplicate-enrollment check, age, prerequisites, schedule conflict, capacity/waitlist, invoice plus installments, contract. |
| C | `POST /api/v1/academic/enrollments` (`P.cs:4318-4365`) | No UI | No capacity check, no duplicate check, no invoice. Falls back to a **hardcoded 2,500,000 Toman** price (`P.cs:4327`). |
| D | `POST /api/v1/academic/b2b/bulk-enroll` (`P.cs:12487`) | B2B screen | Out of scope; confirms immediately (`P.cs:12534`). |
| E | `POST /api/v1/auth/register` (`P.cs:544-677`) | Anonymous | Creates an account only, not a student registration. See R-05. |
| F | Public "online registration" (`public_academy_showcase_screen.dart:144-155`) | Public | **Fake.** It only shows a SnackBar saying the form opened; there is no endpoint. |
| G | `QuickEnrollmentWizardDialog` (`quick_enrollment_wizard_dialog.dart:224`, `SR.dart:989-1021`) | Not instantiated anywhere | **Fake and dead.** Hardcoded `studentId: 'std-101'`, no API call, yet shows the message "ثبت‌نام با موفقیت قطعی شد و فاکتور تسویه‌شده صادر گردید". |

### 1.2 Conceptual steps vs what the Flutter path (A) actually does

| Conceptual step (DFS §16.1, §34) | Status in the real flow (Flutter → A) | Status in wizard B (unused) |
|---|---|---|
| Student: search or create | **Partial.** A "select student" button lists *AppUsers*, not Persons (`CES.dart:352-370, 511`). Data is re-typed and a new Person is always created (`P.cs:12039-12051`). **Flutter then creates a second Person** via `POST /people/students` (`SR.dart:752-761`). | Exists (`ExistingStudentPersonId`, `P.cs:4383-4389`). |
| Placement (optional) | **Missing.** `Course.RequirePlacement` is never read. `grep` finds it only in the entity and DTO, `AcademicCatalog.cs:262`. | Missing. |
| Branch / Department / Course / Level / Offering | **Skipped.** A flat list of classes. Prices are hardcoded in `getAvailableClasses()` (`SR.dart:536-551`). | Derived from class (`P.cs:4497-4513`). |
| Class | Exists (tab 3, `CES.dart:921-1085`). Capacity shown from the local cache. | Exists. |
| Validation (capacity, age, prerequisite, duplicate, period, balance) | **None** on the server. The client only checks that a class was chosen (`CES.dart:2166-2170`). | Age, prerequisite, duplicate, capacity: yes. Registration period, balance, class status, branch-closed: **no**. |
| Price (Base + Reg fee + Material) | **Client-computed.** `tuitionFeeTomans: 3000000` hardcoded (`SR.dart:543`), fallback 3,200,000 (`CES.dart:1664, 2246`). | From Offering, else Level (`P.cs:4568-4584`). |
| Discount | **Client-computed** (coupon, referral 10%/15%/200,000, manual) (`CES.dart:1228-1330`). Server stores whatever arrives. | Arbitrary `DiscountRials` from the client (`P.cs:4586`). |
| Final amount | Client value `finalPayableRials` stored as-is (`P.cs:12094-12100`). | Computed (`P.cs:4587`). |
| Payment plan | **Missing** (no installment UI). Methods: pos/cash/card_to_card (`CES.dart:1948-1968`). | Installments 2–12 (`P.cs:4628-4638`). |
| Invoice | **Not created.** | Created and issued (`P.cs:4606-4641`). |
| Payment | "pos" is treated as paid (`P.cs:11832, 11974`; `SR.dart:289`). Card-to-card is approved through a JSON flag on the contract (`P.cs:12198-12236`). | Not recorded. |
| Approval | **Missing.** `Course.RequireApproval` is never read. The payment-approval flag is written into `FormAnswersJson` (`P.cs:12213-12219`). | Missing. |
| Enrollment | `Confirmed` at creation (`P.cs:12102`). | `PendingPayment`, **never confirmed** (R-12). |

**Form shape:** one giant 5-tab `TabBarView` form, not a guided wizard (`CES.dart:439-456`). The tabs are:
1. "۱. فردی و سکونت" (personal and residence)
2. "۲. انگیزه و سلامت" (motivation and health)
3. "۳. انتخاب دوره و استاد" (course and teacher)
4. "۴. قوانین و رضایت‌نامه" (rules and consent)
5. "۵. پرداخت و ثبت نهایی" (payment and final submit)

The file is 2,933 lines. The order is wrong: motivation and living situation come before choosing a class; pricing, discount and payment come after consent and signature. The parent therefore signs before the final amount is known.

---

## 2. Findings

### CRITICAL

**R-01 — The client sets the price and the server trusts it (CRITICAL)**
- Evidence: `ComprehensiveRegistrationRequestDto` accepts `TuitionFeeRials`, `DiscountRials` and `FinalPayableRials` from the client (`AV.cs:549-551`). These go straight into `Enrollment.Create(..., Money.FromRials(dto.FinalPayableRials))` (`P.cs:12094-12100`) and into the contract (`P.cs:12135-12137`). The only check is `FinalPayableRials >= 0` (`AV.cs:574`). The Flutter side hardcodes tuition at 3,000,000 Toman (`SR.dart:543`) and computes discounts locally (`CES.dart:1258-1330`).
- Impact: any user with `StudentsCreate` can register at a price of 0. Revenue analytics built on `Enrollment.FinalTuitionAmount` (checklist P2-022) are wrong.
- Recommendation: the server must compute price from `CourseOffering` (or Level). The client may send only a coupon code and a manual discount with a reason, checked against a permission and `Course.AllowDiscount`.

**R-02 — Enrollments with placeholder IDs and orphan records (CRITICAL)**
- Evidence:
  - `var classGroupId = dto.ClassGroupId ?? Guid.NewGuid(); var courseId = dto.CourseId ?? Guid.NewGuid();` (`P.cs:12090-12091`).
  - If `Person.Create` fails, `studentPersonId = Guid.NewGuid()` and an enrollment is still created (`P.cs:12083-12086`).
  - Flutter sends `courseId = classId` (`SR.dart:714-715`). It falls back to `classId: 'cls-1'` (`CES.dart:2272`), a string of the wrong length, so the server receives `null` and makes up a new GUID.
  - `totalSessions: 12` is hardcoded (`P.cs:12098`).
- Impact: confirmed enrollments that point at non-existent classes and students, and a data-integrity breach. There are no FKs in the EF model to stop this: the init migration has only non-unique indexes (`20260924211851_init.cs:3271-3288`).
- Recommendation: reject a missing or unknown `ClassGroupId`, load entities, and fail on a Person error. Add FK constraints.

**R-03 — The Flutter registration is not atomic, creates duplicate people, and reports success on failure (CRITICAL)**
- Evidence: `submitFullRegistration` makes four independent POSTs:
  1. full-registration, which already creates a Person (`P.cs:12039-12052`)
  2. `/people/students`, which creates a **second Person** plus an AppUser (`SR.dart:752-761`)
  3. `/people/guardians`
  4. the guardian link, attached to the **second** Person (`SR.dart:797-813`)

  The whole block is wrapped in `catch (_) {}` and always returns `Result.success` (`SR.dart:814-819`). Before sending, the model is inserted into the in-memory `_registeredForms` and `_studentProfiles` (`SR.dart:627-672`).
- Impact:
  - Every registration makes two student Persons. The enrollment and contract hang off Person #1; the guardian and login hang off Person #2.
  - Network or validation failures are hidden, so the UI shows success for data the server never saved. This violates AGENTS rule 11 (only offline attendance may work offline).
- Recommendation: one server command (a Registration aggregate) that creates student, guardian, link, registration, invoice and enrollment in one transaction. The client makes one call with an `Idempotency-Key` and shows server errors.

**R-04 — The contract endpoints are open to any logged-in user (CRITICAL)**
- Evidence: the following use `.RequireAuthorization()` only, with no capability and no ownership check:
  - `POST /enrollment-contracts/{id}/verify-payment` (`P.cs:12198-12236`). Any authenticated parent or student can mark a payment approved, and `ApprovedBy` is free text from the client (`P.cs:12215`).
  - `DELETE /enrollment-contracts/{id}` (`P.cs:12238-12277`). It soft-deletes the contract and **the first enrollment of that student**, whichever it is.
  - `POST /enrollment-contracts/{id}/sign` (`P.cs:12168-12196`). Re-signing is allowed and overwrites the signature (`DigitalContractEntities.cs:178-201`). The signer's national code is never compared with the contract's `ParentNationalCode`.
  - `GET /enrollment-contracts/{studentId}` **creates** a contract with a random `CourseId` as a side effect of a GET (`P.cs:11903-11915`).
- Recommendation: gate these with `FinanceCollect`/`StudentsUpdate`, check ownership for guardian self-sign, allow signing once only, and remove writes from the GET.

**R-05 — Anonymous `/auth/register` allows account takeover and picks a tenant arbitrarily (CRITICAL)**
- Evidence (`P.cs:544-677`):
  - No OTP proves the caller owns the phone.
  - The rate limit is keyed per phone only (`P.cs:567`).
  - The existing Person is looked up with `IgnoreQueryFilters()` **across tenants** (`P.cs:573-574`). If that Person has no user yet, the new account is linked to it (`P.cs:619-622`).
  - The tenant is `db.Tenants...FirstOrDefaultAsync(t => t.Status == Active)`, i.e. **whichever active tenant comes first** (`P.cs:587-588`).
- Impact: an attacker who knows a guardian's mobile number can claim that guardian's Person, which may belong to a different tenant.
- Recommendation: require an OTP-verified phone, an explicit tenant (slug), and a tenant-scoped lookup. Never bind to an existing Person without verification.

**R-06 — Creating a student also creates a login with a default password and can re-bind existing users (CRITICAL; affects the registration flow)**
- Evidence: `POST /people/students` (called by Flutter on every registration) creates an AppUser with username = national code, or else mobile, and password `"123456"` (`P.cs:1680-1733`). If a user with that username already exists (**including soft-deleted ones**), it is reactivated through reflection. Its `PersonId` is re-pointed to the new student and its roles are replaced by Student (`P.cs:1701-1713`).
- Why it matters: Flutter sends the student mobile or, failing that, the parent mobile (`SR.dart:681-682, 757`). A child registered with the parent's mobile can therefore **hijack the parent's own user** and turn it into a Student account. The same default password is used for guardians (`P.cs:2080-2146`, line +48).
- The UI label "کد ملی ولی / سرپرست (رمز عبور اولیا)" (`CES.dart:634`) is also misleading.
- Recommendation: registration must not silently provision logins. Invite by OTP. Never reuse or rebind an existing user.

### HIGH

**R-07 — Duplicate detection is not used in the real flow and is weak in the wizard (HIGH)**
- Evidence:
  - Flutter never calls `/people/students/duplicate-check` (no Dart reference; the only endpoint called is full-registration).
  - Full-registration always creates a new Person.
  - Wizard B blocks only on `ExactMatch` (national code) (`P.cs:4400-4403`). High/Medium matches (mobile, full name) are silently ignored, where DFS §14.3 requires a "Use Existing / Create New" decision.
  - The engine ignores birth date, although DFS §14.3 lists name + birth date (`StudentDuplicateDetectionService.cs:16-21, 106-133`).
  - The engine loads **all students into memory** (`P.cs:4395`).
  - Siblings share the parent's mobile, so a mobile match on minors is ambiguous.
- Recommendation: step 1 of the wizard must call duplicate-check and require an explicit choice when Medium or higher. Add birth date to the matching and do it in SQL.

**R-08 — Capacity check is not race-safe and is missing on two paths (HIGH)**
- Evidence:
  - Wizard: `CountAsync(Confirmed|PendingPayment) >= MaxCapacity` followed by insert, with no lock, serializable transaction or DB constraint (`P.cs:4560-4566`). Two parallel registrations for the last seat both succeed.
  - The waitlist position (`count+1`) has the same race.
  - Paths A and C do no capacity check at all.
  - I-10 requires `≤ min(capacity, usable_workstations)`; workstations are ignored.
  - Capacity is defined in four places: `Course.Capacity` (`AcademicCatalog.cs:258`), `CourseOffering.Capacity` (`CourseOffering.cs:18`), `ClassGroup.MaxCapacity` (`AcademicCatalog.cs:730`), and Room/workstation.
- Recommendation: `SELECT … FOR UPDATE` on `class_group`, or an atomic seat counter with a check constraint, inside the registration transaction. Make ClassGroup capacity the single source of truth.

**R-09 — No DB-level guard against the same student holding two active enrollments in one class (HIGH)**
- Evidence: `db/schema.sql:292-294` defines a partial unique index `enrollment_active_unique`. The EF migration only creates a **non-unique** `IX_enrollment_TenantId_ClassGroupId_StudentPersonId` (`20260924211851_init.cs:3271-3273`; `AppDbContext.cs:696`). The application check exists only in wizard B (`P.cs:4487-4495`). Paths A and C allow duplicates. Path A also creates a new Person each time, so even an application check would not catch it.
- Allowed cases: the same course in another term or class is correctly permitted, because the key is (student, class_group).
- Recommendation: add a migration with a partial unique index `(tenant_id, student_person_id, class_group_id) WHERE status IN (PendingPayment, Confirmed, Waitlisted) AND deleted_at IS NULL`.

**R-10 — The spec's Registration entity is not persisted; Registration and Enrollment are merged (HIGH)**
- Evidence: `RegistrationApplication`, with statuses `Draft/PendingReview/PlacementRequired/Approved/Rejected/Cancelled`, exists (`RegistrationFormEntities.cs:113-191`) but is **not in `AppDbContext`** and has no endpoint (grep shows only `DynamicRegistrationValidator.cs:23`). In practice `Enrollment` is created at registration time, and `DigitalEnrollmentContract.FormAnswersJson` is misused to hold approval state (`P.cs:12213-12219`).
- Spec: DFS §16 says "Registration… should not be immediately equal to Enrollment"; §35 says "Registration is not Enrollment".
- Recommendation: persist Registration with a status machine (`Draft→PendingApproval→PendingPayment→Approved|Rejected|Cancelled`). Create or activate the Enrollment only on approval (and on payment, if the policy requires it).

**R-11 — Placement, approval, installment, discount and online flags are never enforced (HIGH)**
- Evidence: `Course.RequirePlacement`, `RequireApproval`, `AllowInstallment`, `AllowDiscount` and `AllowOnlineRegistration` (`AcademicCatalog.cs:259-263`) are never read by any registration path. The only read is the showcase flag at `P.cs:12838`.
- `PlacementTest.RecommendedCourseLevelId` (`ENR.cs:36`) is never compared with the chosen class level.
- `/api/v1/placement/tests` and `/submit` are **stubs with hardcoded questions and answers** that are not persisted (`P.cs:9261-9303`). This violates AGENTS rule 11.
- Recommendation: in the Validation step, enforce: RequirePlacement → a Completed PlacementTest for (student, course) whose level matches, or else Registration=`PlacementRequired`; RequireApproval → `PendingApproval`; AllowInstallment/AllowDiscount gate the payment step.

**R-12 — Payment never confirms the enrollment; wizard enrollments stay `PendingPayment` forever (HIGH)**
- Evidence: there is no `Enrollment.Confirm()` call in payment code. Its only callers are full-registration (`P.cs:12102`) and b2b (`P.cs:12534`). `RecordPayment` (`P.cs:5677-5764`) updates the invoice and ledger only.
- Invoice and enrollment are **not linked**: `Invoice` and `InvoiceItem` have no `EnrollmentId` (`FIN.cs:200-361`), although 02-DOMAIN's ERD has `ENROLLMENT ||--o{ INVOICE_ITEM`.
- `GET /enrollments/{id}` returns "the first non-cancelled invoice of the student" and "the first contract of the student" (`P.cs:4260-4278`), which is wrong once a student has several enrollments.
- Many reports count `Confirmed` only (`P.cs:7429, 8109, 10270`).
- Recommendation: add `enrollment_id` to `invoice_item`. On `finance.payment.succeeded` (via Outbox), the Registration/Enrollment handler advances the state according to policy.

**R-13 — Waitlisted registrations are invoiced and contracted; there are two waitlist models (HIGH)**
- Evidence:
  - When the class is full, wizard B still creates **and issues** an invoice with a 7-day due date, installments and a contract (`P.cs:4597-4641, 4647-4683`). A waitlisted family is billed.
  - There are two models: `Enrollment.Status=Waitlisted` (`ENR.cs:23`) and a course-level `CourseWaitlistEntry` (`/api/v1/waitlist/*`, `P.cs:8894-8994`). `/waitlist/join` is `RequireAuthorization` only.
  - `/enrollments/{id}/promote` does not re-check capacity (`P.cs:4846-4859`).
- Recommendation: a full class means Waitlist only, with no invoice until a seat is offered and accepted (DFS §25: `Waiting→Offered→Accepted`). Keep one waitlist model.

**R-14 — No idempotency on the registration POSTs (HIGH; AGENTS rule 8 / I-15)**
- Evidence: there is no idempotency middleware (grep: `IdempotencyRecords` appears only in the payment endpoints, `P.cs:5683-5760, 5936-6015`). Wizard B (which creates an invoice) and full-registration have no key. A double tap on "ثبت نهایی" creates duplicate Person, Enrollment and Contract rows. The client does guard `isSubmitting` (`CES.dart:2225`), but that does not cover retries.
- Recommendation: require an `Idempotency-Key` on the registration command and store the response.

**R-15 — Field requirements contradict DFS; national code is required everywhere in the UI (HIGH)**
- See the table in §3. The main problems:
  - student national code is required in the UI (`CES.dart:611-618, 2124-2130`) and backend A (`AV.cs:568-569`);
  - father's name is required (`AV.cs:567`);
  - address, motivation, referral and birth date are required;
  - guardian mobile is required for every student, including adults.
- DFS §3.2 and §14.1 say create forms must be minimal, with Mobile optional for minors. National code is not listed as required anywhere.

**R-16 — No age-based guardian rule (HIGH)**
- Evidence:
  - Wizard: `Guardian` is optional regardless of age (`AV.cs:621, 645-651`). An `ExistingGuardianPersonId` that is not found is silently ignored (`P.cs:4436-4438`).
  - Path A: the guardian is only a text snapshot. `EmergencyContactInfo` reuses the same mobile (`P.cs:12060`).
  - Flutter: guardian is always required, even for adults (`CES.dart:2177-2195`).
  - `isPrimary: true` is forced (`P.cs:4468`). All permissions, including `CanConsentMedia`, default to `true` (`AV.cs:596-601`; `SR.dart:801-809`).
  - Media consent: path A sets `MediaConsentScope.SocialMedia` with no consent given (`P.cs:12066`). Default consent is a child-safety risk; see I-9.
- Recommendation: guardian is required when the computed age is under 18 (tenant-configurable), and not required for adults. Media consent defaults to `None`, and permissions are opt-in.

**R-17 — Birth date is thrown away, so age and prerequisite rules cannot run (HIGH)**
- Evidence: Flutter sends a Jalali string (`SR.dart:704`) with fallback `'1390/01/01'`. The server passes `null` as `birthDateUtc` to `Person.Create` (`P.cs:12046`) and keeps the string only in the contract. The age check (`P.cs:4515-4521`) is available only in wizard B. That check also uses `TotalDays/365.25` rather than `JalaliDate` age.
- Recommendation: convert Jalali to UTC at the presentation boundary and store `Person.BirthDateUtc`.

**R-18 — The client makes up data when fields are empty (HIGH)**
- Evidence (`SR.dart:676-701, 704-712`; `CES.dart:2249-2307`), fallbacks used when a field is empty:

  | Field | Fallback |
  |---|---|
  | mobile | `'09120000000'` |
  | national code | `'0000000000'` |
  | birth date | `'1390/01/01'` |
  | address | `'آدرس ثبت‌نامی'` |
  | motivation | `'آموزش هنر'` |
  | last name | `'ثبت‌نامی'` |
  | father's name | `'نامشخص'` |
  | signature | `'data:image/png;base64,mockSignature'` |
  | SHA hash | fixed `'e7b8a9…'` |
  | payment ref | `'POS-${ms}'` |
  | course | `'کارگاه تصویرسازی و هنر'` |
  | teacher | `'استاد منتخب'` |
  | schedule | `'روزهای زوج'` |

  The name is also split from a single full-name string (`SR.dart:676-678`).
- Impact: fake values pollute duplicate detection (a shared `09120000000` matches everyone), contracts and legal records.
- Recommendation: send null. Never substitute values.

### MEDIUM

**R-19 — Contract snapshot is incomplete and partly wrong (MEDIUM)**
- Evidence: wizard B snapshots `teacherName: course?.Title` (the **course title**, not the teacher) and schedule placeholders "طبق برنامه کلاسی" (`P.cs:4667-4670`). Path A snapshots client-sent text for course, teacher and schedule, with nothing checked against the server (`P.cs:12129-12134`). The SHA-256 seal covers only tracking code, name, national code, class name, final amount and signature. It **excludes terms text, discount, teacher and schedule** (`DigitalContractEntities.cs:171, 196`). Money fields are `long` rather than `Money` (`DigitalContractEntities.cs:50-52`).
- What is already good: `Enrollment.FinalTuitionAmount` and `DiscountApplied` (`ENR.cs:119-120`) and `InvoiceItem.Description`/`UnitPrice` are true snapshots, so later price changes do not rewrite history.
- What is missing: base/registration/material breakdown on the enrollment, the offering/term/teacher IDs at registration time, and the schedule text. `GET /enrollments` shows the **live** `ClassGroup.Title` (`P.cs:4186-4190`).
- Recommendation: snapshot a price breakdown plus the teacher and schedule resolved on the server. Hash the full canonical document.

**R-20 — Enrollment amount means different things on different paths (MEDIUM)**
- Evidence:
  - Path C stores gross level tuition as `FinalTuitionAmount` and the discount separately, without subtracting it (`P.cs:4327-4340`).
  - Wizard B stores the net amount **including** registration and material fees (`P.cs:4585-4597`).
  - Path A stores the client's net amount.
  - `CalculateDropRefund` prorates the whole `FinalTuitionAmount`, registration fee included, per session (`ES.cs:436-446`).
  - `ProcessEnrollment` can go negative with `tuition - discount` (`ES.cs:392`).
- Recommendation: store `tuition_net`, `fees`, `discount` and `total` separately, and use the tuition portion only for per-session calculations (05-FINANCE §Payroll).

**R-21 — Several price fields with no clear source of truth (MEDIUM)**
- Price fields found:
  - `CourseLevel.Tuition` (`AcademicCatalog.cs:441`)
  - `CourseOffering.BasePrice/RegistrationFee/MaterialFee` (`CourseOffering.cs:19-22`)
  - `CoursePackage.Price/DiscountAmount` and `PackageAddon.Price` (`AcademicCatalog.cs:565-626`)
  - `PlacementTest.Fee` (`ENR.cs:40`)
  - `CourseRenewalEntities.SpecialPrice`
  - `Coupon` (`FIN.cs:414-512`)
  - sibling discount (`P.cs:5652`)
  - hardcoded 2,500,000 (`P.cs:4327, 4583`)
  - Flutter hardcoded 3,000,000 / 3,200,000 (`SR.dart:543`; `CES.dart:1664`)
- `ClassGroup`, `Course`, `Branch` and `Term` have no price. `EnrollmentType.Package` and `CoursePackageId` exist but the wizard always uses `FullCourse` (`P.cs:4593`).
- Source of truth today: wizard B uses Offering, else Level (`P.cs:4572-4584`); path A uses the client; path C uses Level.
- Recommendation: Offering is the source of truth (DFS §11). Level tuition is a default only. Remove the hardcoded values. The package is chosen in the pricing step.

**R-22 — Coupons and discounts can be double-applied and break installments (MEDIUM)**
- Evidence:
  - `/invoices/{id}/discount/coupon` can apply the same coupon again to the same invoice (no per-invoice uniqueness).
  - `IncrementUsage` is not concurrency-safe.
  - Applying a coupon does not regenerate installments, so they no longer sum to the total, and does not update Enrollment or the contract (`P.cs:5620-5650`; `FIN.cs:260-268, 468-500`).
  - `Coupon.Value` is `decimal` and a fixed amount is cast from it to rials (`FIN.cs:419, 488`).
  - Coupons can be created with `FinanceCollect` (cashier level) (`ManagementAndFinanceExtensions.cs:163-214`).
  - Client-side coupon application (`CES.dart:1228-1285`) never increments usage on the server.
  - Manual discounts have no permission check, and their reason is never sent to the server (`CES.dart:1310-1330`; the DTO has no reason field).
- Recommendation: apply discounts on the server during pricing, record discount lines with a reason and approver, and regenerate the plan.

**R-23 — Invoice numbers can collide (MEDIUM)**
- Evidence: `invoiceCount = await db.Invoices.CountAsync() + 1` (`P.cs:4603-4604`), where BUILD-CHECKLIST claims "atomic numbering". Contract tracking codes are `REG-1405-` plus 6 random hex characters, with the **year hardcoded to 1405** (`DigitalContractEntities.cs:123`) and no uniqueness check. Flutter also generates its own codes (`CES.dart:2254-2258`).
- Recommendation: a per-tenant, per-year sequence with a unique index. Compute the Jalali year from `IClock`.

**R-24 — Money column type does not match rule 2 (MEDIUM)**
- Evidence: `MoneyValueConverter : ValueConverter<Money,long>` (`AppDbContext.cs:74-77, 256`). The snapshot has `FinalTuitionAmount … bigint` (`AppDbContextModelSnapshot.cs:1521-1522`). AGENTS rule 2 and I-12 require `numeric(18,0)`.
- Mitigation: `bigint` is still an integer, so there is no float error. It is a spec deviation, not a rounding bug.
- Other money values held as raw integers: `DigitalEnrollmentContract` (long), `CreateEnrollmentDto.DiscountAmountRials` (long), `Coupon.Value` (decimal).
- Recommendation: `HaveColumnType("numeric(18,0)")` in `ConfigureConventions`.

**R-25 — Missing registration-time validations (MEDIUM)**
- Not checked by any path:
  - class status (`Planned/Enrolling/Ongoing/Completed/Cancelled`, `AcademicCatalog.cs:29-36`); a Cancelled or Completed class accepts registrations;
  - `CourseOffering.IsActive`;
  - term registration window (`Term.RegistrationStartsOn/EndsOn`, DFS §8);
  - closed branch (DFS §6.3);
  - outstanding-balance policy (DFS §16.1 step 3);
  - `ClassGroup.GenderPolicy`. `Person` has **no Gender field** (`Person.cs:15-26`) although DFS §14.2 lists one.
- The schedule-conflict check only looks at sessions with existing *attendance records*, not at active enrollments (`P.cs:4540-4555`), so it misses classes that have not started.

**R-26 — Invoice owner is always the Student; minors should bill the Family (MEDIUM)**
- Evidence: the wizard always creates `BillingAccountOwnerType.Student` (`P.cs:4597-4601`). 02-DOMAIN §3 says a child or teen's billing account is owned by `Family`. `Family` is never touched in the registration flow.

**R-27 — Hardcoded strings and a hardcoded tenant brand (MEDIUM; l10n rule)**
- Evidence:
  - `CES.dart` and `quick_enrollment_wizard_dialog.dart` contain only literal Persian strings. There are no `AppLocalizations` references, and `app_fa.arb`/`app_en.arb` contain 0 enrollment or registration keys.
  - The brand "آموزشگاه سیب" is hardcoded in the UI (`CES.dart:~784`) and in link notes (`SR.dart:810`).
  - Islamic conduct text is hardcoded (`CES.dart:1217`).
  - The backend also returns hardcoded Persian messages and contract texts (`P.cs:11908`).

**R-28 — Registration data is cached in memory and edits never reach the server (MEDIUM; rule 11)**
- Evidence:
  - `updateRegistration` only mutates `_registeredForms`/`_studentProfiles`, with no API call (`SR.dart:902-937`). "Edit successful" is therefore a lie after a restart.
  - The 360 profile is fabricated: `attendanceRatePercent: 100`, invoices built as strings (`SR.dart:506-524, 646-662`).
  - `getRegisteredForms` merges the server list into a local list that can win (`SR.dart:569-600`).
  - Available classes and capacity come from the `AcademicRepository` singleton (`SR.dart:536-551`).
  - There is no server `PUT` for registrations.

**R-29 — Existing-student search looks up AppUsers, not students (MEDIUM)**
- Evidence: `_showSelectUserDialog` loads all users through `userManagementControllerProvider.loadUsers()` (`CES.dart:352-370`). Children with no login cannot be found. After selection, fields are copied and the record is still re-created (R-03). Auto-fill looks up local in-memory forms by national code or name (`CES.dart:245-300`).
- Recommendation: search `GET /people/students` with Persian-normalized name, mobile or national code, and pass `ExistingStudentPersonId`.

### LOW

**R-30 — Duplicate inputs and confusing labels (LOW/UX)**
- Evidence:
  - Guardian name and guardian national code appear on tab 1 (`CES.dart:634, 649`) and again on tab 4 (`CES.dart:1161, 1177`). They share a controller, but the user sees the fields twice.
  - "Father's name" (`CES.dart:595`) and "guardian full name" are separate required fields.
  - A single `_mobilePhoneController` is used for both "parent mobile" and `mobilePhone` (`CES.dart:2262-2263`).
  - The labels expose credential semantics: "کد ملی (نام کاربری ورود هنرجو)" and "(رمز عبور اولیا)" (`CES.dart:611, 634, 709`).
  - Validation errors appear only as SnackBars, one tab at a time (`CES.dart:2229-2238`).
  - If there are no classes, the empty state has no link to create one (`CES.dart:937-966`).

**R-31 — Payment approval is inferred from payment method (LOW)**
- Evidence: `isApproved = PaymentMethod == "pos"` (`P.cs:11832, 11974`; `SR.dart:289`). Choosing POS counts as "paid" with no receipt or terminal reference, since the fallback ref is `POS-{ms}` (`CES.dart:2280-2282`).

**R-32 — `DateTime.UtcNow` used in domain code instead of `IClock` (LOW; rule 3)**
- Evidence: `Enrollment.Create` (`ENR.cs:156, 162`), `Person.Create` (`Person.cs:62`), `Invoice.Issue` (`FIN.cs:278`), `verify-payment` (`P.cs:12214`).

### INFO

**R-33 — BUILD-CHECKLIST overstates what is done (INFO; rule 10)**
- `P2-025 … ثبت‌نام آنلاین [x]`: the public button is a SnackBar (`public_academy_showcase_screen.dart:144-155`).
- `فاز ۳ ویزارد جامع … [x]`: the backend exists but no UI calls it.
- `P1-006 Duplicate detection [x]`: not used during registration.
- The claim of atomic invoice numbering is false (R-23).
- `P2-029a` (abandoned-registration follow-up) has no persisted Registration to follow up on.

**R-34 — Positive notes (INFO)**
- Wizard B:
  - saves everything with a single `SaveChangesAsync`, so it is atomic (`P.cs:4712`);
  - rejects a duplicate active enrollment for the same class (`P.cs:4487-4495`);
  - splits installments to the exact rial (`ES.cs:323-348`);
  - fixes placement score to 0–100.
- `CreateStudentValidator` correctly makes mobile and national code optional (`CV.cs:404-414`).
- Duplicate-detection masking is correct (`StudentDuplicateDetectionService.cs:146-150`).
- The Jalali date picker is used for birth date (`CES.dart:211-215`).

---

## 3. Field requirement audit

Legend: UI = Flutter `CES.dart` validators · A = full-registration validator (`AV.cs:561-576`) · B = wizard validator (`AV.cs:630-652`) · DB = EF/migration nullability (`AppDbContext.cs:314-324`).

| Field | UI | Backend A | Backend B | DB | Recommended | Reasoning (spec) |
|---|---|---|---|---|---|---|
| First name | Required (`2115`) | Required | Required if new | NOT NULL (64) | **Required** | DFS §14.1 |
| Last name | Required (`2118`) | Required | Required if new | NOT NULL | **Required** | DFS §14.1 |
| Mobile (student) | Optional (`728-736`) | n/a (A takes one "mobile") | Optional; invalid value throws in `.Value` (`P.cs:4405`) | nullable | **Optional** | DFS §14.1: "minors may not have a phone" |
| Mobile (guardian/contact) | **Required** (`709-716, 2143-2149`) | **Required** (`AV.cs:570`) | Optional | nullable | **Conditionally required**: at least one reachable mobile (student's or guardian's) | Needed for SMS and OTP (08-IRAN-CONTEXT). DFS §15.1 makes guardian mobile optional. |
| Birth date | **Required** (`2133`) | Not validated, not stored (R-17) | Optional | nullable | **Recommended**; required if the course has Min/MaxAge or for guardian logic | DFS §14.2 lists it without `*`; age rules need it (§16.1 step 3) |
| National code | **Required** (`617, 2124-2130`) | **Required** (`AV.cs:568`) | Optional + checksum | nullable | **Optional** (validate if present); tenant may require it for certificates | DFS §14.2 has no `*`; dedupe uses it "if present" |
| Gender | Absent | Absent | Absent | **No column** | **Optional**; conditionally required if `ClassGroup.GenderPolicy ≠ CoEd` | DFS §14.2; `AcademicCatalog.cs:732` |
| Father's name | **Required** (`595, 2121`) | **Required** (`AV.cs:567`) | Absent | contract text | **Not needed during registration** (Optional) | Not in DFS §14/§15 |
| Address | **Required** (`691, 2136`) | Required by DTO shape | Absent | nullable | **Optional** (full profile, Tab 3) | DFS §14.2 Tab 3, edit form |
| Landline | Optional | Optional | Absent | contract text | **Optional** | — |
| Referral source | **Required** (`2151-2157`) | Optional | Absent | contract text | **Optional** (CRM/Lead) | Not in DFS registration |
| Motivation | **Required** (`829, 2159`) | Required by DTO shape | Absent | contract text | **Not needed during registration** | Not in DFS |
| Health / allergies | Optional | Required by DTO shape | Optional | nullable | **Recommended** for minors | 13-ICP child safety |
| Living situation | Required default value | Required by DTO shape | Absent | contract text | **Optional** | Sensitive; not in DFS |
| Guardian name | Required (`1161, 2177`) | ParentName (not validated) | Required if a guardian is given | NOT NULL on Person | **Conditionally required**: age < 18 | DFS §15.1 |
| Guardian national code | **Required** (`1177-1183, 2180-2186`) | Not validated (sign DTO requires it, `AV.cs:661-662`) | Optional | nullable | **Optional**; required only for a legally binding signature, per tenant policy | DFS §15.1: Optional |
| Guardian relationship | Implicit from father's name (`SR.dart:800`) | — | Default "Parent" | text | **Conditionally required** with the guardian (enum per DFS §15.2) | — |
| Parent signature | **Required** (`2189-2192`) | Optional (mocked by client) | Optional | text | **Conditionally required** if the tenant requires a contract | 06-FORMS signature |
| Rules accepted | Required (`2175`) | **Defaults to `true` on server** (`AV.cs:557`) | Must be true, **defaults to true** (`AV.cs:613`) | bool | **Required**; the server must not default it to true | DFS §16.1 step 6 |
| Department / Course | Implicit | `CourseTitle` text required | Derived from class | — | **Required** as navigation filters, not stored inputs | DFS §16.1 step 2 |
| Offering | Implicit | Absent | Derived | nullable FK | **Required**: price source | DFS §11 |
| Class | Required (`2166`) | **Optional (!)** (`AV.cs:543`) | Required | NOT NULL (placeholder GUID) | **Required** (or Waitlist) | DFS §17.1 `Class *` |
| Term | Absent | Absent | Derived via offering | nullable | **Derived** (display only) | DFS §11.1 optional |
| Teacher name | Display | **Required free text** (`AV.cs:573`) | Derived (wrong field, R-19) | text | **Derived**, not an input | — |
| Registration / Enrollment date | Auto `DateTime.now` display (`CES.dart:2011`) | Server `UtcNow` | Server `UtcNow` | NOT NULL | **Required, auto** (staff may back-date with Audit) | DFS §17.1 `Enrollment Date *` |
| Start date | Absent | Absent | Absent | **No column** | **Optional** (mid-term join) | DFS §17.1 |
| Discount | Optional | Client amount | Client amount | bigint | **Optional**, server-computed, with a reason if manual | DFS §24 |
| Payment method | Required default "pos" | Required default | Default "pos" | text | **Required** (Full / Installment / PayLater) | DFS §16.1 step 5 |
| Installment count | Absent | Absent | 1–12 | — | **Conditionally required** if Installment is chosen and `AllowInstallment` | DFS §23 |
| Payment ref no. | Optional; **faked** when empty | Optional | Optional | text | **Conditionally required** for card-to-card and POS | 05-FINANCE manual payment |

---

## 4. Conditional rules

| Rule | Present? | Evidence |
|---|---|---|
| Minor → guardian required | **No** on the server. The UI always requires one. | R-16 |
| Course requires placement → placement result | **No** | R-11 |
| Capacity check | Wizard B only, **not race-safe**. A and C: none. | R-08 |
| Full → waitlist | Wizard B only, but it still invoices | R-13 |
| Mandatory payment → invoice | Wizard B only. A (the real path) creates no invoice. | §1.2 |
| Installments → plan | Wizard B only. The Flutter UI has no installment option. The plan is silently skipped when generation fails (`P.cs:4631`). | — |
| Age range | Wizard B, course level. `ValidateStudentAge` on CourseLevel is unused on this path. | `P.cs:4515-4521` |
| Prerequisite | Wizard B | `P.cs:4524-4535` |
| Registration period / branch closed / class status / balance | **No** | R-25 |

Race safety: **no**. There is no transaction isolation, row lock, seat counter or unique index. See R-08 and R-09.

---

## 5. Registration vs Enrollment: current state machine

```
Actual (path A):       [none] ──create──► Enrollment.Confirmed          (no payment, no approval)
Actual (wizard B):     [none] ──create──► PendingPayment ──(never)──► Confirmed
                                     └──► Waitlisted ──promote──► PendingPayment   (invoice already issued)
Close states:          any open ──► Dropped | Transferred ; Completed (no setter found in this flow)
Spec (DFS):            Registration: Draft→PendingApproval→PendingPayment→Approved|Rejected|Cancelled
                       Enrollment:   Pending→Active→Suspended|Completed|Dropped|Cancelled
```

`Enrollment.Confirm()` accepts almost any state, including `Completed→Confirmed` (`ENR.cs:166-176`). **Verdict: merged; there is no approval or payment gating** (R-10, R-12).

---

## 6. Recommended wizard mapped to existing entities (no new requirements)

| Step | Content | Existing entities / endpoints | Gate |
|---|---|---|---|
| **1. Student** | Search (name/mobile/national code, Persian-normalized) → pick, **or** quick create (First*, Last*, Mobile, Birth date, National code, Gender). Duplicate check on blur; Medium or higher forces "Use existing / Create new". | `Person`, `StudentProfile`, `GET /people/students`, `POST /people/students/duplicate-check`, `ExistingStudentPersonId` | Name required |
| **2. Guardian** (shown if age < 18 or no student mobile) | Search or create guardian (First*, Last*, Mobile, National code), relationship enum, opt-in permissions (default Media=None) | `GuardianStudentLink` (`Person.cs:99-140`), `EnrollmentWizardGuardianDto` | Required for minors |
| **3. Educational product** | Branch → Department → Course → Offering (term, price) → Class (teacher, schedule, remaining seats). Only valid options are shown. | `Department`, `Course`, `CourseOffering`, `Term`, `ClassGroup` | Class selected, or waitlist chosen |
| **4. Validation (server)** | Capacity, age, prerequisite, duplicate enrollment, registration period, class status, placement required, balance policy. Results listed with the reason. | `EnrollmentService.ValidateCourseAge/ValidatePrerequisites`, `PlacementTest` | Blocking errors stop the flow; `PlacementRequired` or waitlist branch |
| **5. Pricing (server)** | Base + Registration fee + Material (from Offering) − discount (coupon validated on server / sibling / manual with reason and permission) = Final | `CourseOffering.TotalBasePrice`, `Coupon.ValidateAndCalculateDiscount`, sibling discount service | `AllowDiscount` |
| **6. Payment plan** | Full / Installment (2–12, if `AllowInstallment`) / Pay later; preview of Jalali due dates | `EnrollmentService.GenerateInstallmentPlan`, `Installment` | Plan valid |
| **7. Confirmation** | Summary, terms (shown after price), signatures, submit **one** idempotent command. Result shows Registration status (PendingApproval / PendingPayment / Approved / Waitlisted), invoice number and tracking code. | Wizard B endpoint (after R-01…R-14 fixes), `Invoice`, `DigitalEnrollmentContract` | `Idempotency-Key`; RulesAccepted must be explicit |

### OPTIONAL RECOMMENDATION (beyond the current spec)
- Persist `RegistrationApplication` as the aggregate for steps 1–7 in `Draft`, so a registration can be resumed. This also enables checklist P2-029a (abandoned follow-up).
- Move motivation, referral and living situation to a post-registration "profile completion" task, or to CRM Lead.
- Let each tenant configure field requirement levels through `RegistrationFieldDefinition` (the entity already exists at `RegistrationFormEntities.cs:29-111`, but is not persisted).

---

## 7. Priority fix order
1. R-04, R-05, R-06: security holes around authorization and account takeover.
2. R-01, R-02, R-03: switch Flutter to one server-priced, atomic, idempotent call (R-14), based on wizard B.
3. R-08, R-09: capacity lock and unique index (migration).
4. R-10, R-12, R-13: persist Registration, link invoice and enrollment, confirm on payment, no invoice while waitlisted.
5. R-15, R-16, R-17, R-18: field requirements, age-based guardian rule, keep birth date, no fabricated data.
6. The rest.

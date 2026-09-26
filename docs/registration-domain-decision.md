# Registration Domain Decision (Phase 3)

> Status: **implemented** (2026-09-26, branch `phase3-registration-enrollment`).
> Source prompt: `Document/Acadora — Phase 3_ Registration, Enrollment & Commercial Flow.md`.
> Resolves the spec conflicts listed in `docs/audit/05-registration-audit.md` §0 and `docs/audit/11-recommended-fix-plan.md` 5.1.
> Code: `src/backend/Acadora.Api/Registration/*`, `Endpoints/RegistrationEndpoints.cs`, `Modules.Core/Domain/RegistrationFormEntities.cs` (`RegistrationApplication`).

## 1. Registration vs Enrollment

| Concept | Meaning | Entity / table |
|---|---|---|
| **Registration** | A commercial request by (or for) **one student** for **one class**. It carries the price snapshot and the payment plan, and owns the invoice. | `RegistrationApplication` → `registration`. This existing entity was never persisted before; it is reused rather than duplicated. |
| **Enrollment** | Confirmed participation in the class. | `Enrollment` → `enrollment` (existing). |

- **An Enrollment is created only when its Registration becomes `Approved`**, through `Enrollment.CreateFromApprovedRegistration`. The new enrollment is `Confirmed` and has `RegistrationId` set.
- At most one enrollment exists per registration (unique index on `enrollment.RegistrationId`).
- A retried submit or approval can never create a second enrollment.
- The product hierarchy is **Course → CourseOffering → ClassGroup → ClassSession**, and a class belongs to exactly one `CourseLevel`.
  - Class creation now accepts `courseOfferingId`, which must match the level's course and the class branch.
  - The silent "any level / any branch" fallback was removed.

## 2. Registration status machine

```
Draft ──► PendingApproval ──► PendingPayment ──► Approved (Enrollment created)
  │            │     └───────────────────────► Approved   (free / Pay-Later exception)
  │            ├──► Rejected
  │            └──► Cancelled
  ├──► PendingPayment ──► Cancelled
  ├──► Approved   (no amount due, or staff Pay-Later)
  ├──► Waitlisted ──► PendingApproval | PendingPayment | Approved | Cancelled
  ├──► Rejected
  └──► Cancelled
Approved, Rejected, Cancelled = terminal
```

- The transition table is `RegistrationApplication.CanTransition`. Any other transition returns `409 registration.invalid_transition`, for example Cancelled→Approved or Rejected→Approved/Enrollment.
- There is no reactivation workflow; a new registration is required.
- Every transition is appended to `HistoryJson` (actor, time, from, to, reason). The entity is also audited by `AuditSaveChangesInterceptor`.
- `Draft` exists for a future save-and-resume feature. The current submit command moves Draft to the next state inside the same transaction.
- Outbox events: `registration.submitted`, `registration.approved`, `registration.rejected`, `registration.cancelled`, `enrollment.created`.

**Enrollment states** keep their existing enum. A registration-created enrollment is `Confirmed`; dropping it is the existing `Drop` (see §9).

## 3. Eligibility rules (server-side, every channel)

Implemented in `RegistrationEligibility.EvaluateAsync`. The quote and the submit both run it.

| Rule | Error |
|---|---|
| Class is Cancelled or Completed | 422 `registration.class_inactive` |
| Course not Active, or level inactive | 422 `registration.course_inactive` |
| Offering inactive | 422 `registration.offering_inactive` |
| Branch inactive | 422 `registration.branch_inactive` |
| Term Completed/Closed, outside the term registration window, or offering/class end date passed | 422 `registration.period_closed` |
| Self-service registration for a course without `AllowOnlineRegistration` | 422 `registration.online_not_allowed` |
| Course or level has an age range and the student has no birth date | 422 `registration.birth_date_required` |
| Age outside `max(course.MinAge, level.MinAgeYears)` … `min(course.MaxAge, level.MaxAgeYears)` | 422 `registration.age_not_eligible` |
| Student under 18 registered by staff with no existing or provided guardian | 422 `registration.guardian_required` |
| Student archived | 422 `registration.student_inactive` |
| Live enrollment (PendingPayment/Confirmed) in the **same class** | 409 `registration.already_enrolled` |
| Open registration for the same class | 409 `registration.already_submitted` |
| Mandatory prerequisite not completed | 422 `registration.prerequisite_missing` |
| `RequirePlacement` and no completed placement for the course | 422 `registration.placement_required` |
| Placement recommended a different level | 422 `registration.placement_level_mismatch` |
| Class full, no waitlist requested | 409 `registration.class_full` |

- **Prerequisite satisfaction** means an enrollment in the prerequisite course that is `Completed`, or `Confirmed` in a class that is `Completed`. When a prerequisite level is set, the student's level order must be at or above it.
  - The old check only accepted enrollment status `Completed`, which nothing writes, so it always failed.
- **Legitimate repeats:** the same course in another class or another term is allowed.
- **Placement override:** none. No override policy exists, so none was invented (prompt §14). A different level is rejected.
- **Gender policy:** not enforced, because `Person` has no gender field (audit R-25).

## 4. Pricing source

- The price comes **only from the server** (`RegistrationPricing.Calculate`).
  - A class in an offering uses offering `BasePrice + RegistrationFee + MaterialFee`.
  - A class without an offering uses `CourseLevel.Tuition`.
  - The hardcoded 2,500,000 / 3,000,000 toman fallbacks are gone.
- The command carries **selections only**. Any client-supplied price, discount amount, final amount or installment amount is ignored; the command has no such fields.
- **Snapshot:** the registration stores base, registration fee, material fee, subtotal, discount, final amount, discount kind/reason/authorizer, plan, and the titles of course, level and class plus the teacher.
  - Invoice items are snapshots too.
  - Later changes to the offering price, teacher, schedule or discount rules do not change existing registrations or invoices (tested).
- **Money:** the `Money` value object is stored as `bigint` rials, consistent with the whole model (audit R-24 still stands).

## 5. Discount rules

Types that exist in the code and are used here:
- **Coupon** (`Coupon`: percentage or fixed, max cap, validity window, usage limit, minimum amount).
  - Validated on the server and capped at the subtotal.
  - Usage is incremented inside the submit transaction, with the coupon row locked.
- **Manual discount:**
  - Only for staff holding `finance.invoices.manage` (the existing permission that already governs invoice discounts). Anyone else gets 403 `registration.manual_discount_forbidden`.
  - A reason is required (400 `registration.discount_reason_required`).
  - The authorizing user and the reason are stored on the registration and in its history.

Rules for both:
- At most one discount per registration (400 `registration.single_discount_only`).
- Both are gated by `Course.AllowDiscount` (422 `registration.discount_not_allowed`).
- A discount may never exceed the subtotal.

**Not applied automatically:** sibling, referral, loyalty and campaign discounts. They exist only as separate invoice-level or CRM endpoints, and auto-applying them would change prices silently.

## 6. Payment plan and installments

| Plan | Who | Registration becomes Approved when |
|---|---|---|
| `Full` | everyone | the invoice is `Paid` |
| `Installments` | everyone, if `Course.AllowInstallment` | the **first installment** (down payment) is covered |
| `PayLater` | staff with `finance.invoices.manage` only (exception) | immediately (enrollment Confirmed, invoice stays open) |

- **Installment plan:** 2–12 installments, equal split to the rial with the remainder on the first. The first is due at registration, then every 30 days.
- **Validation** (`RegistrationPricing.ValidatePlan`): sum equals the final amount exactly, every amount is greater than 0, numbering is 1..n, due dates strictly increase.
- A registration with nothing to pay (final amount 0) is approved at once, with no invoice.
- `RequireApproval` courses stay in `PendingApproval` with **no invoice**. The invoice is issued when staff approve (`students.update` plus branch scope). Teachers, students and guardians get 403 on approve.

## 7. Capacity rules

- The **single capacity source** is `ClassGroup.MaxCapacity`. `Course.Capacity` and `CourseOffering.Capacity` are informational.
- **Seats taken** = live enrollments (PendingPayment/Confirmed) + registrations in PendingApproval/PendingPayment without an enrollment + unexpired waitlist seat offers for the class.
- **Atomicity:** submit, approve, accept-offer and cancel run in one DB transaction with `SELECT … FOR UPDATE` on the `class_group` row.
  - Seat counting, the registration, the invoice and the enrollment are therefore committed together.
  - Backup guards: partial unique indexes `UX_registration_open_student_class`, `UX_enrollment_active_student_class`, `invoice.RegistrationId`, `enrollment.RegistrationId`, and `(TenantId, IdempotencyKey)`.
- Tested on real PostgreSQL with the restricted role: two concurrent requests for the last seat give exactly one success and one 409 `registration.class_full`.

## 8. Waitlist (one model)

- The class-level `CourseWaitlistEntry` (existing) is the only waitlist of the registration flow. Its states are Waiting → OfferedSeat → Enrolled (= Accepted) | Expired | Cancelled, with guarded transitions.
- The registration path no longer creates `Enrollment.Waitlisted`. Waitlisted registrations have **no invoice and no enrollment**.
- **When a seat is released** (registration cancelled or rejected, enrollment dropped):
  - stale offers are expired first;
  - the next Waiting entry gets a **48-hour offer**, which holds the seat;
  - in-app notifications go to the student and to guardians with financial access (template `registration.waitlist_offer`).
- `POST /registrations/{id}/accept-waitlist-offer` continues the registration (approval or invoice). An expired offer cancels the registration with `waitlist_offer_expired`.
- Admin `/waitlist/{id}/mark-enrolled` is refused for entries owned by a registration.
- There is no background expiry job; expiry is applied lazily. The legacy `/enrollments/{id}/promote` now re-checks capacity.

## 9. Cancellation and refund behavior

- **Cancel Registration** (`POST /registrations/{id}/cancel`, reason required): allowed in Draft, Waitlisted, PendingApproval and PendingPayment, by staff in the branch, the student, or a guardian with financial access.
  - An unpaid invoice is cancelled.
  - The waitlist entry is cancelled.
  - The seat is released and offered to the waitlist.
- **A registration with a recorded payment cannot be cancelled** (409 `registration.cancel_has_payment`). Refunds stay an explicit finance action (`FinanceRefund`). **There is no automatic refund.**
- **Cancel Enrollment** = the existing `POST /academic/enrollments/{id}/drop`, which now also releases the seat to the waitlist. No automatic refund; the registration stays `Approved`, as a historical fact.
- **Refund:** the existing `/finance/refunds` endpoint is unchanged in Phase 3.
  - Known defect: it throws when the invoice exists, because it records a negative payment (see the Phase 3 remaining issues).
  - Registration never marks payments deleted.

## 10. Invoice attribution and multi-branch finance

- **Minimal design:** `invoice.RegistrationId`, unique when set. It is the only new link.
- Branch and class are **derived** through Invoice → Registration → Class/Offering → Branch. The registration snapshots `BranchId`, so later class moves cannot rewrite revenue history. No duplicated `BranchId` or `EnrollmentId` on the invoice.
- The enrollment also carries `RegistrationId`, which completes the trace Enrollment → Registration → Invoice. `GET /academic/enrollments/{id}` now shows the invoice of **that** enrollment.
- **Analytics:** `IAccessScope.AggregateInvoices` is used by KPIs and executive summary, the dashboard overdue count, and cash flow.
  - A registration invoice counts for its registration's branch.
  - Legacy invoices without a registration keep the Phase 2 exclusive rule.
  - Tested: student A enrolled in branch A and branch B; invoice A counts only for branch A and invoice B only for branch B.
- Payments follow their invoice. A payment advances only the registration linked to **its** invoice (tested).

## 11. Payment dependency and idempotency

- The registration reacts only to **server-recorded** payments. `RegistrationWorkflow.OnInvoicePaymentRecordedAsync` runs in the same unit of work as:
  - the verified gateway settlement (`/finance/payments/verify`), which now row-locks the transaction and settles once;
  - counter payment (`/finance/invoices/{id}/payments`), which now rejects an unknown, cancelled or settled invoice and overpayment;
  - manual receipt approval;
  - installment payments.
- The anonymous `/payments/callback` only renders the return page and never approves anything (Phase 0 kept).
- **Submit idempotency:**
  - The `Idempotency-Key` header is required.
  - A replay with the same key, same body and same user returns the original registration (200).
  - The same key with a different body or user gets 409 `registration.idempotency_key_conflict`.
  - The key is re-checked after the class lock, so two concurrent identical submits give one registration and one invoice (tested on PostgreSQL).
- **Approve is idempotent.** Duplicate payment verification settles once and creates one enrollment (tested).

## 12. Channels and permissions

| Action | Staff (branch or academy) | Student | Guardian | Teacher |
|---|---|---|---|---|
| Open wizard / catalog | own branches (academy-wide: all) | public, online-registrable classes | same as student | 403 |
| Create registration | `students.create` + class and student scope | **self only** (identity from token) | **linked child with financial access only** | 403 |
| New student during registration | yes (minimal: first and last name; mobile, birth date, national code optional; no login is provisioned) | no | no | – |
| Manual discount / Pay-Later | `finance.invoices.manage` | no | no | – |
| Approve / Reject | `students.update` + branch | 403 | 403 | 403 |
| Cancel (before approval) | yes | own | linked child | – |
| View detail | branch | own | linked child (financial) | – |

- Out-of-scope objects return 404 (existence is not revealed); a missing capability returns 403.
- **B2C (student and guardian) uses the same endpoint and rules as reception.** There is no separate engine.

## 13. Retired endpoints

`POST /academic/enrollments`, `POST /academic/enrollments/wizard` and `POST /academic/enrollment-contracts/full-registration` now return **410** `registration.use_registrations_api`.
- They trusted client prices or discounts, invented placeholder ids, and confirmed or invoiced without capacity, payment or idempotency checks.
- The Flutter client no longer calls them.
- `b2b/bulk-enroll` is B2B and out of scope; it is recorded as a remaining issue.

## 14. Offline attendance conflict decision (prerequisite)

Approved default: **offline Present plus a conflicting online change by another user results in `conflict`.** There is no silent merge and no last-write-wins, and the newer server value is never overwritten. See `docs/07-OFFLINE-SYNC-SPEC.md`.

## 15. Migration notes (`Phase3RegistrationEnrollmentFlow`)

**Changes:**
- Adds the `registration` table (RLS is applied at startup like every TenantId table).
- Adds `invoice.RegistrationId` and `enrollment.RegistrationId` with unique filtered indexes.
- Adds a `course_waitlist` index.
- Drops `invoice_sequence_counter."RowVersion"`. It was a SQL-Server rowversion that PostgreSQL never fills, so the first invoice number of a tenant could not be inserted.

**`UX_enrollment_active_student_class`:** created only if no duplicate live enrollments exist; otherwise skipped with a NOTICE. Find duplicates with:

```sql
SELECT "TenantId","StudentPersonId","ClassGroupId", count(*) FROM enrollment
WHERE "Status" IN (1,2) AND "DeletedAtUtc" IS NULL GROUP BY 1,2,3 HAVING count(*) > 1;
```

A human resolves them (soft delete or drop). Then create the index as in the migration.

**Verification:** Up → Down → Up on PostgreSQL 16 with seeded data, including the duplicate case.

**Rollback:** `dotnet ef database update Phase2FileOwnershipAndBranchScope`. Take a pg_dump of `registration` first.

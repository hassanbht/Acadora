# Registration Domain Decision (Phase 3 + Phase 4)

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

**Phase 4:** sibling (automatic, from guardian links) and referral (entered code, server-validated) discounts are now part of registration pricing (§20–§21); loyalty and campaign discounts are still not applied.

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
- Phase 4: offers now expire on time through the tenant-scoped background job (§22); the legacy `/enrollments/{id}/promote` re-checks capacity.

## 9. Cancellation and refund behavior

- **Cancel Registration** (`POST /registrations/{id}/cancel`, reason required): allowed in Draft, Waitlisted, PendingApproval and PendingPayment, by staff in the branch, the student, or a guardian with financial access.
  - An unpaid invoice is cancelled.
  - The waitlist entry is cancelled.
  - The seat is released and offered to the waitlist.
- **A registration with a recorded payment cannot be cancelled** (409 `registration.cancel_has_payment`). Refunds stay an explicit finance action (`FinanceRefund`). **There is no automatic refund.**
- **Cancel Enrollment** = the existing `POST /academic/enrollments/{id}/drop`, which now also releases the seat to the waitlist. No automatic refund; the registration stays `Approved`, as a historical fact.
- **Refund:** fixed in Phase 4 (§16) — an append-only refund event that reduces the invoice's net paid amount; it never cancels the registration or the enrollment.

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
- `b2b/bulk-enroll` was retired in Phase 4 (§25).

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

---

# Phase 4 decisions — Registration Completion, B2C & Financial Integrity

> Status: **implemented** (2026-09-26, branch `phase4-registration-completion`).
> Source prompt: `Document/Acadora — Phase 4_ Registration Completion, B2C & Financial Integrity.md`.
> Code: `src/backend/Acadora.Api/Payments/*`, `Registration/*`, `Endpoints/EnrollmentViewEndpoints.cs`, `Infrastructure/Services/SizPayPaymentGateway.cs`.
> Migration: `Phase4RegistrationCompletion`.

## 16. Refund accounting behavior (P0)

**The defect:** `/finance/refunds` recorded a *negative payment*, `Money.FromRials(-amount)`. `Money` throws on negative values, so every refund of an existing invoice returned HTTP 500. A random, non-existent invoice id "worked", because the null-conditional call skipped the line.

**Model** (reuses the existing `Invoice.PaidAmount`, `RefundRecord` and `account_ledger`; no second calculation model):

| Value | Where |
|---|---|
| Captured | `PaidAmount + RefundedAmount` |
| Refunded | `Invoice.RefundedAmount` (new column, cumulative) |
| **Net paid** | `Invoice.PaidAmount` (= captured − refunds) |
| Outstanding | `Invoice.RemainingAmount` (= total − net paid) |
| Status | recomputed: net 0 after a refund → `Refunded` (new status 7); net ≥ total → `Paid`; otherwise `PartiallyPaid` |

**A refund** is an append-only event. It is stored as a `RefundRecord` (payment id optional, Idempotency-Key and request hash, executing user) plus a ledger **debit** of category `Refund` on the invoice's billing account. No payment or invoice is ever deleted or rewritten.

**Rules**, checked atomically under a row lock on the invoice:
- amount > 0;
- amount ≤ net paid;
- total refunded ≤ total captured;
- with `paymentTransactionId`: the payment must be Verified, belong to the invoice and not be deleted, and the amount must not exceed that payment minus what was already refunded against it (`refund.limit_exceeded` / `refund.invalid_refund`);
- Draft and Cancelled invoices are not refundable;
- if the ledger balance cannot cover the debit, the refund is rejected with `refund.ledger_inconsistent`. The account ledger never goes negative, so this points to a payment path that did not credit the ledger.

**Idempotency:** the Idempotency-Key header (or body field) is required. The same key, body and user replays the first result; the same key with another body returns 409 `refund.idempotency_conflict`. A concurrent duplicate is resolved by the unique index plus a replay.

**Authorization:**
- *Refund.Create:* the existing capability `finance.refund` (Accountant and Owner by default; Academy/Branch Manager and Receptionist do not have it) plus the invoice's financial scope. An unrelated or cross-tenant invoice returns 404.
- *Refund.Approve:* single step. The approver is **the caller** (from the token). The old client-supplied `approvedByStaffPersonId` is ignored.
- *Refund.View:* `GET /finance/invoices/{id}/refunds` (`finance.read` plus scope). Students and guardians see their own history through `/me/*/invoices` and cannot create refunds.

**Separation:** a refund never cancels the registration or the enrollment and never releases the seat. After a full refund the registration can be cancelled normally, because nothing is held any more. Dropping an enrollment remains a separate action.

**Supporting fixes in the same area:**
- A counter payment now settles its payment attempt (it previously stayed Pending forever and could not be refunded by id).
- Both staff "pay installment" endpoints share one idempotent, row-locked implementation. One of them used to re-pay already-paid installments and skip the ledger.

## 17. B2C online checkout (P1) — and the SizPay gateway

**One pipeline for every channel** (`Payments/OnlinePaymentService`). There is no B2C-specific pricing, registration or payment service.

```
Registration (canonical API, server price) → Invoice → POST /finance/payments/initiate {invoiceId, Idempotency-Key}
 → attempt persisted (Pending) under an invoice row lock → gateway intent → browser to the gateway
 → gateway return / app verify → server-to-server verification → SettleAsync (once, attempt row-locked):
   invoice payment + ledger credit + RegistrationWorkflow.CompleteApprovalAsync → Approved + one Enrollment
```

**The server decides:**
- the invoice (scoped);
- the amount (see below);
- the gateway;
- the return URL (`PaymentGateway:PublicBaseUrl`);
- the result.

**The client never decides:** paid amount, invoice amount, success, gateway result or approval. A callback's `invoiceId`, `amount` or "success" is never proof.

**Amount:**
- Students and guardians pay what is due now: the next open installment, otherwise the remaining balance.
- Staff with `finance.collect` may take a partial amount up to the remaining balance.
- The amount is never more than the remaining balance.

**One live attempt per invoice** (15-minute window): a parallel attempt gets 409 `payment.pending_exists` (no overpayment). Stale attempts expire, and a failed or expired attempt allows a new one with a new key.

**Callback idempotency:**
- Repeated or duplicate verifications and callbacks settle once (row lock plus status re-read).
- A settled attempt is never downgraded.
- A Failed attempt is not re-verified from the app.
- A later gateway return still settles, but only if the server-to-server Confirm confirms the capture.

**States returned to the app:** `PaymentPending`, `PaymentSucceeded`, `PaymentFailed`, `PaymentExpired` (from `PaymentTransaction.Status`), plus `payment.already_paid_or_not_payable` and `contract.signature_required`.

**SizPay** (KimiaIPG route service; REST GetToken → browser POST to `/Route/Payment` → return POST → Confirm), per SizPay's official ASP.NET sample:

- **Credentials:** only from configuration, never from the repo. Set them with user-secrets or environment variables:
  ```bash
  dotnet user-secrets set "PaymentGateway:SizPay:KeyData" "<packed key>" --project src/backend/Acadora.Api
  dotnet user-secrets set "PaymentGateway:Provider" "SizPay" --project src/backend/Acadora.Api
  dotnet user-secrets set "PaymentGateway:PublicBaseUrl" "https://<public api host>" --project src/backend/Acadora.Api
  ```
  In production use the environment variables `PaymentGateway__SizPay__KeyData`, `PaymentGateway__Provider` and `PaymentGateway__PublicBaseUrl`.
- **`KeyData`** is the packed string SizPay issues: `V0` followed by `[3-digit length][value]` segments, containing base64(merchant+terminal), the AES key and the IV. `MerchantId`, `TerminalId`, `Key`, `IV` and `SignKey` can also be set explicitly.
  - Without a `SignKey` (SizPay "کلید امضاء"), the key and IV are sent as UserName/Password with an empty SignData, as in SizPay's sample Confirm.
  - With a `SignKey`, `SignData` = AES-256-CBC(csv + "," + HMAC-SHA256(csv)).
  - **This must be checked once against SizPay's test terminal before go-live**: the packed key has no separate sign key.
- **Settlement:** `/payments/sizpay/start` posts the form. The anonymous `/payments/sizpay/callback` must match an attempt this server created (Token **and** OrderID = attempt id). It then settles only after `Confirm` returns ResCod 0 with the expected amount **and** order.
  - This departs from Phase 0's "the callback never settles", on purpose: the result comes from the server-to-server Confirm, not from the posted fields. Settling at the return also avoids SizPay auto-reversing a payment whose user never reopens the app.
  - `/payments/verify` reports Pending until the gateway has returned.
- **PayPing and the local sandbox** use the same pipeline. The PayPing return page no longer shows "success"; the app verifies through the server. The sandbox is enabled only in Development/Testing, and its reference `SANDBOX-DECLINED` simulates a declined payment.
- **Deferred:** per-tenant gateway credentials (`docs/14` BYOG). SizPay, like the existing PayPing key, is configured server-wide for now.

**Guardian and student:** the identity comes from the token. A guardian registers and pays only for linked children with financial access; a changed `studentId` returns 404. A student can register only themself.

**Flutter:**
- `OnlineCheckoutSheet` / `CheckoutController` opens the gateway with `url_launcher`. On return to the app, or on "check payment result", it asks the server.
- The old `PayPingPaymentSheet` faked success (a verification 800 ms later with an invented reference) and `PaymentRepository` returned simulated success on failures. Both were removed. The wallet button that marked invoices paid locally was removed.
- Native deep-link handling (`acadora://payment/result`) is not wired; the app checks the result on resume.

## 18. Contract timing (P5)

- **Required when** the tenant has an active `FormTemplate` with key `registration_contract`. Its `DescriptionFa` is the contract text; versions come from `FormTemplate.CreateNewVersion`.
- **Generated** at submit, from the highest active version. It reuses `DigitalEnrollmentContract` with the new `RegistrationId`, `TemplateKey`, `TemplateVersion` and `Status` fields. The terms and the commercial facts (class, teacher, amounts) are **copied**, so a later template version never rewrites it.
- **Rule: the contract must be Signed before the registration becomes Approved (before the Enrollment exists).**
  - Online payment is refused while it is unsigned or declined (409 `contract.signature_required`): sign, then pay.
  - A counter payment is still recorded; approval then waits (`awaiting_contract_signature`), and signing completes it.
  - A free registration waits in PendingPayment with no invoice until signed.
- **Why not "before payment" everywhere:** reception must be able to take money at the counter.
- **Why not "after enrollment":** the prompt requires the contract to govern the enrollment.
- **Lifecycle:** PendingSignature → Signed | Declined; PendingSignature/Declined → Cancelled when the registration is cancelled or rejected.
  - A signed contract is immutable (409 for re-sign or decline, and the legacy sign path is blocked). Its SHA-256 seal covers terms, version, amounts and signature.
- **Signer:**
  - the guardian (linked with financial access), or the adult student themself. A minor's contract is signed by the guardian;
  - or staff record an in-person signature (with `students.update`/`create`), attributed to the registration's guardian or student, with the staff member as `SignedByUserId`;
  - teachers and other families get 404.
- **Not built:** a legal e-signature or PKI platform (prompt §35). The signature is an image plus seal plus audit trail.

## 19. Family billing (P6)

**Existing model reused:** `BillingAccount.OwnerType = Family | Student | Organization` with `OwnerPersonId`. There is no Family entity and none was created.

**Payer** = `RegistrationApplication.PayerPersonId` (new, set once at submit, `null` = the student pays).
- The invoice's `BillingAccountId` is the payer's account (a Family account owned by the guardian, created on demand). The relationship Payer → Invoice → Registration → Student/Enrollment is therefore explicit and stays stable historically; it is not derived from the current user.

**Who sets it:**
- A guardian registering a linked child is the payer.
- Staff may choose an existing guardian linked **with financial access** (`payerGuardianPersonId`), or the guardian entered in this submit (`billToGuardian`). Anything else returns 422 `registration.unauthorized_payer`.
- A student cannot choose a payer (403). A guardian cannot name another person (403).

**Individual billing is unchanged** (staff without a payer, and students).

**Access:** a guardian can pay only invoices of linked children with financial access (`CanAccessInvoiceAsync`). The amount, owner, registration and student cannot be changed by the payer.

**Not built:** a single consolidated invoice covering several children. There is still one invoice per registration.

## 20. Sibling discount (P4)

- **Rule** (single source `FinanceService.SiblingDiscountPercent`, the existing rule): the family's 2nd active child gets **10%**, the 3rd and later **15%** of **tuition (base price)**. Fees are not discounted.
- **Siblings** are other students linked to the **same guardian(s)** through `GuardianStudentLink` who have a live enrollment (PendingPayment/Confirmed). They are never identified by surname, mobile or address (tested with a look-alike).
- **Applied** automatically on the server (shown in the quote), only when `Course.AllowDiscount`.

## 21. Referral discount (P4)

- **Existing `ReferralCode`** (owner, percentage, usage limit). The student enters `referralCode`; the server validates it:
  - the code exists, is active and is under `MaxUsages`;
  - it is not owned by the student or the student's own guardians;
  - the student is **new** (no enrollment, no approved registration);
  - it has **not been used before** by this student. This is enforced by the check and the partial unique index `UX_registration_referral_once_per_student`.
- **Usage** is counted in the submit transaction with the code row locked.
- **Discount** = the code's percentage of tuition.
- A client-sent percentage or amount has no field and no effect.
- **Referrer reward:** not posted automatically. The existing CRM `/referrals/apply` flow is unchanged; crediting a cash-refundable ledger balance automatically would need a finance decision.

**Combination rule (all discounts):** one discount per registration, never stacked.
- A staff manual discount (`finance.invoices.manage` plus reason) is an explicit override.
- Otherwise the largest eligible candidate among coupon, referral and sibling wins. On a tie the code the family entered is kept.
- At most one explicit code per request.

**Snapshot:** `DiscountKind` (+ Sibling/Referral), `DiscountAmount`, `DiscountPercent`, `DiscountSource` (sibling ids, `referral:{id}`, `coupon:{id}`), reason and authorizer are stored on the registration. Changing a rule later does not change it (tested).

## 22. Waitlist expiration (P7)

- **`WaitlistOfferExpirationBackgroundService`** follows the existing hosted-loop pattern: every 5 minutes, and not in Testing.
  - It lists tenants with expired offers (system context), then processes **each tenant in its own DI scope with that tenant's context** (query filters plus RLS `app.tenant_id`).
  - Each class is handled in its own transaction under the class row lock, via the same `ReleaseSeatAsync` policy.
- **Per expired offer:**
  - the entry becomes Expired;
  - its Waitlisted registration is Cancelled (`waitlist_offer_expired`), with no invoice and no enrollment;
  - the next Waiting registration gets a 48-hour offer;
  - notifications are sent.
- **Idempotent and retry-safe:** guarded transitions, a re-run is a no-op, and notifications are deduplicated per key (`registration.waitlist_offer:{entryId}`, `registration.waitlist_expired:{entryId}`). Tested for tenant isolation and on PostgreSQL under RLS.

## 23. Student Number (P8)

- **Spec:** DFS §31 lists search by "Student Number"; `db/schema.sql` has `student.student_code` UNIQUE per tenant. No existing identifier was reused (the Person id, national code, registration number and invoice number are all different concepts).
- **`StudentProfile.StudentNumber`**, format `S-000123`:
  - **tenant-wide unique** (index);
  - server-generated in `AppDbContext.SaveChangesAsync` for every new profile, whatever path created it (registration, student create, import, lead conversion, and so on). It comes from the per-tenant `tenant_sequence` using `INSERT … ON CONFLICT DO UPDATE … RETURNING`, so concurrent creations get distinct numbers (tested on PostgreSQL);
  - **stable:** it is assigned once and no endpoint accepts it.
- **Searchable** in `/registrations/students/search` and `/people/students?q=`. The previous `studentNumber = "STU-" + Guid[..4]` placeholders were replaced.
- **Backfill** in the migration: existing profiles are numbered per tenant by creation time (soft-deleted rows included so numbers never collide), and the sequence continues after the highest number. The backfill runs with the migration transaction's RLS system context.

## 24. Registration editability (P9)

- `PUT /api/v1/registrations/{id}` (`students.update` plus the registration's branch). Other families and branches get 404; students, guardians and teachers get 403.

| Field | Editable |
|---|---|
| Notes (administrative) | any non-terminal state |
| Payment plan / installment count | only while **no invoice** exists (Waitlisted / PendingApproval). The server rebuilds the plan; price and discount are unchanged |
| Class, course, offering, price, discount, coupon, invoice, payment, enrollment | **never** → 409 `registration.not_editable` (a correction = cancel + new registration) |
| Anything after Cancelled/Rejected | 409 |

- Every change is in the registration history (`notes_updated`, `pricing_changed:before->after`) and in the audit interceptor (actor from the token).
- **Flutter:** the legacy staff list (in-memory "registered forms"; edit and delete only changed the device copy while showing "saved") was replaced by the server list, the Registration Detail screen and edit through the API. `StaffRepository.updateRegistration` now fails explicitly.

## 25. B2B bulk-enroll (deferred, secured)

- **The security check found an active bypass:**
  - `POST /academic/b2b/bulk-enroll` was reachable by any holder of `finance.invoices.manage`, receptionists included;
  - it took the per-employee price from the client;
  - it confirmed enrollments immediately, without payment, capacity, class scope or idempotency;
  - it numbered invoices with a `COUNT(*)` race.
- **It was retired (410 `b2b.bulk_enroll_retired`).** Corporate accounts, contracts and reports remain. A full B2B flow is out of Phase 4 scope.

## 26. Enrollment detail and student profile (P2/P3)

- **`/api/v1/enrollment-views/{id}` and `/enrollment-views/students/{id}`** are scoped by `IAccessScope.EnrollmentIds`. They return:
  - course, level, offering, class, branch, teacher and schedule;
  - status and start date;
  - an attendance summary;
  - the registration reference;
  - the invoice summary of the enrollment's own registration, **only for callers with financial access**. Teachers and non-finance staff get none.
  - Everything is batched (no N+1), and nothing is duplicated onto the student.
- **Flutter:**
  - `RegistrationDetailScreen` offers only the server's `allowedActions`: pay, sign/decline contract, accept offer, approve/reject, edit, cancel, view invoice/enrollment.
  - `EnrollmentDetailScreen`.
  - `StudentEnrollmentsSection` appears on the parent home (selected child), in the staff search profile sheet (server search, including Student Number) and on the student home (tap through to detail).
  - All of them are invalidated on logout, 401 and user switch.

## 27. Catalog performance (P11)

- **Measured on PostgreSQL** with an EF Core command counter (`Phase4CatalogPerformanceTests`, run in a non-parallel collection):
  - **Before:** the old per-class loop (context load + seat count + teacher, room and schedule lookups) cost **about 11 SQL commands per class**. That is about 199 commands for the 18-class catalog of the test data, and about 2,200 at the 200-class page limit.
  - **After:** **16 commands per request, constant.** Measured at 0, 10 and 18 classes; the count includes the request's authentication and scope queries.
- **How:**
  - one batched catalog context load (levels, courses, branches, offerings, terms);
  - three grouped seat counts;
  - batched teacher, room and schedule lookups.
  - Response rows and fields are unchanged (tested). No caching was introduced.

## 28. Migration notes (`Phase4RegistrationCompletion`)

**Changes:**
- Adds `invoice.RefundedAmount` (default 0; historical refunds never changed an invoice, so there is nothing to backfill).
- Adds to `refund_record`: `PaymentTransactionId`, `IdempotencyKey` (unique per tenant when set), `RequestHash`, `CreatedByUserId`.
- Adds to `payment_transaction`: `FailureReason`, `GatewayCallbackAtUtc`, and an index on `PaymentCode`.
- Adds to `registration`: `PayerPersonId`, `DiscountPercent`, `DiscountSource`, `ContractId`, and the partial index for one referral per student.
- Adds to `digital_enrollment_contract`: `RegistrationId` (unique when set), `TemplateKey`, `TemplateVersion`, `Status` (0 = legacy), `SignerPersonId`, `SignedByUserId`, `DeclinedAtUtc`, `StatusReason`.
- Adds `student_profile.StudentNumber` (unique per tenant when set).
- Adds the `tenant_sequence` table.
- **Backfills** student numbers.
- Adds the referral-code unique index per tenant, **created only when clean**. Find duplicates with:

```sql
SELECT "TenantId","Code", count(*) FROM referral_code GROUP BY 1,2 HAVING count(*) > 1;
```

**Verified** on PostgreSQL 16 with seeded data, under a **NOSUPERUSER owner with FORCE RLS**:
1. Up.
2. Checked: numbers per tenant, soft-deleted rows included; duplicate referral codes left the index skipped and the data untouched.
3. Down.
4. Up again (same numbers; with the duplicates resolved, the index was created).

**Rollback:** `dotnet ef database update Phase3RegistrationEnrollmentFlow`. This drops the new columns, so student numbers and refund metadata are lost; take a `pg_dump` of `student_profile`, `refund_record` and `registration` first.

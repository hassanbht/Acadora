---
name: academy-domain
description: Core domain rules, invariants, state machines and event contracts for Academy OS (a management platform for a children's art/computer/animation academy). Use this skill whenever writing or reviewing ANY code in this repo that touches families, students, guardians, pickup authorization, enrollment, classes, sessions, attendance, child-safety alerts, student artwork/portfolio, media consent, session credits, invoices, payments, or teacher payouts — even if the change looks trivial. Also use before changing the database schema, adding a domain event, or designing a new module. If a task mentions "حضور و غیاب", "attendance", "enrollment", "session", "credit", or "invoice", load this skill first.
---

# Academy OS — Domain Rules

Read `docs/02-DOMAIN-MODEL.md` for the full picture. This skill is the enforcement layer.

## Bounded contexts

`Platform · People · Academic · Facility · Attendance · Portfolio · Finance · DigitalOps · Comms · CRM`

ICP is locked: a children's/teen art, computer and animation academy. Read `docs/13-ICP-KIDS-CREATIVE.md` — the guardian is the customer, not the student.

Cross-context communication happens through **domain events via the outbox table** or a published interface. Never share a DbContext or JOIN across contexts inside application code.

## Non-negotiable invariants

1. `Person` is not `User`. A child normally has **no** login at all — treat that as the default case, not an edge case. One phone may drive several people via `user_person_link`.
1b. `BillingAccount` is not `Student`. For this ICP the payer is a `Family`: one invoice can cover two siblings, and the wallet/ledger belongs to the family. `owner_type` is `Family | Student | Organization`.
2. `AccessEvent` (building check-in) is not `AttendanceRecord` (class attendance). An access event only produces a **suggestion**; a human finalizes.
3. Only the transition `Session → AttendanceFinalized` emits financial events. No other code path may consume a session credit.
4. `session_credit_ledger` and `account_ledger` are append-only. To reverse, insert a compensating row with `reason='Correction'`. Never UPDATE or DELETE.
5. A finalized `attendance_record` is never mutated in place — write an `attendance_correction` row and emit the compensating financial event.
6. `enrollment_active_unique` — one active enrollment per (student, class_group).
7. `MakeupCredit` must always have `expires_at`. An unbounded credit is an unbounded liability.
8. Money is `numeric(18,0)` in **Rial**. Use the `Money` value object. Never float.
9. **Media consent is an invariant, not a setting.** A `StudentWork` may never reach `PublishedToChannels` (or any public surface) unless `student.media_consent_scope` allows it. Default is `None`. Every publish path needs a test.
10. Effective class capacity = `LEAST(room.capacity, count of Usable workstations)` when `course_level.requires_workstation`. A broken PC reduces capacity.
11. `pickup_authorization` governs who may collect a child. An exit without a matching active authorization raises `UnauthorizedPickup`.
12. **Teacher payroll is gated by `teacher_session_confirmation`.** `PayoutCalculator` must skip any `Finalized` session that has no confirmation row (or an audited manual override). A finalized attendance record alone is never sufficient to pay a teacher.
13. **Discipline-specific features are feature flags, not hardcoded assumptions.** Gallery/portfolio, pickup management, certificates, and workstation/seat assignment live behind `tenant.feature_flags`. Do not assume every tenant wants them in navigation, onboarding, or reports — check the flag.

## Session state machine

```
Scheduled → Started → AttendanceOpen → AttendanceFinalized → Closed
   ├→ CancelledByTeacher   (policy decides: credit refunded?)
   ├→ CancelledByAcademy   (credit ALWAYS refunded)
   └→ Rescheduled
AttendanceFinalized → Corrected (audit trail only, status stays Finalized)
```
Reject any transition not on this diagram with a domain error, not an exception.

## Attendance statuses

`Pending | Present | Late | Absent | Excused | LeftEarly | Cancelled`

Credit consumption is policy-driven (`attendance_policy` JSONB), default: consume on `Present` and `Late`; never on `Excused`, `Cancelled*`.

## Child-safety rules (MVP-critical for this ICP)

Two detections must exist and must be fast — they are the reason this customer buys:

```
AbsentWithoutNotice     : class started >10 min ago, student Absent, no prior excuse
                          → notify primary guardian (Push + SMS), raise SafetyAlert
InBuildingNotInClass    : AccessEvent(In) exists, but no Present/Late record after class start
                          → alert reception immediately (unsupervised child in the building)
```
Also: `NotPickedUpOnTime` and `UnauthorizedPickup`. All land in `safety_alert` with an explicit acknowledge/resolve trail. Never auto-resolve a safety alert.

## Domain event names (exact strings)

```
attendance.session.finalized · attendance.student.marked_absent · attendance.student.marked_late
access.person.checked_in · access.child.picked_up
safety.child.absent_without_notice · safety.child.in_building_not_in_class
portfolio.work.created · portfolio.work.shared_with_guardian
academic.trial.attended
finance.credit.consumed · finance.credit.reverted · finance.invoice.overdue · finance.payment.succeeded
academic.enrollment.confirmed · academic.package.nearly_exhausted
docs.document.expiring
```
Naming rule: `context.entity.past_tense_verb`. Payloads are additive-only; never remove a field.

## When a request conflicts with these rules

Stop. Do not "work around" an invariant. Report the conflict and ask — a silent workaround here becomes a money dispute with a real customer later.

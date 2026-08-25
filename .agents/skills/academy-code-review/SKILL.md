---
name: academy-code-review
description: The review checklist for Academy OS pull requests — tenancy isolation, money correctness, attendance/ledger invariants, offline sync safety, localization, security and performance. Use this skill whenever reviewing a diff, a pull request, or your own work before proposing it as done in this repo. Load it before saying a task from BUILD-CHECKLIST.md is complete.
---

# Academy OS — Review Checklist

Reject the change if any box fails. Cite the rule number, not a vague opinion.

## 1. Tenancy
- [ ] New tables have `tenant_id`, RLS enabled + forced, and a leak test
- [ ] No `IgnoreQueryFilters()`, no raw SQL bypassing the tenant interceptor
- [ ] Tenant comes from the JWT — never from a body or query parameter
- [ ] Record-level access checked (own classes / own children / own branch)

## 2. Money & attendance invariants
- [ ] Money is `numeric(18,0)` / `Money`, never floating point
- [ ] No `UPDATE`/`DELETE` against `account_ledger` or `session_credit_ledger`
- [ ] Credit consumption happens only via `attendance.session.finalized`
- [ ] Finalized attendance is corrected through `attendance_correction` + a compensating event
- [ ] Financial POST endpoints require `Idempotency-Key`
- [ ] Session state transitions are validated against the state machine

## 3. Offline & sync
- [ ] User writes hit Drift + outbox before the network; UI does not block
- [ ] `commandId` generated once, reused on retry
- [ ] No silent merge on conflict; the user is shown what happened
- [ ] Server ignores client clock for authoritative decisions

## 4. Localization & UX
- [ ] No hardcoded user-facing strings; `fa`/`en` key parity holds
- [ ] Dates rendered through the shared Jalali formatter; week starts Saturday
- [ ] Persian normalization applied on write and on search
- [ ] Error states and empty states exist — no bare spinner

## 5. Security
- [ ] No OTP, token, national ID or card number in logs
- [ ] File access via short-lived presigned URLs, randomized keys, content-type validated
- [ ] Rate limits on OTP and any endpoint that sends SMS
- [ ] Bulk-send guard: cap + two-step confirmation above N recipients

## 6. Performance
- [ ] New query has a matching index, or a note explaining why not
- [ ] List endpoints use cursor pagination
- [ ] No N+1 (check generated SQL for the happy path)
- [ ] Teacher attendance flow still meets the 20-second target

## 7. Process
- [ ] Tests added: domain unit + integration; RLS test for new tables
- [ ] `BUILD-CHECKLIST.md` task ticked and `docs/` updated in the same PR
- [ ] Migration is reversible or has a documented rollback

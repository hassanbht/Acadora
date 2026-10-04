# Operations Runbook (Phase 7)

These procedures are concrete and executable for the single-host `docker-compose.yml` deployment described in
[`deployment-environments.md`](deployment-environments.md). Every command runs from the directory that holds
`docker-compose.yml` and that environment's `.env`.

```bash
C="docker compose"          # add: --env-file /path/.env when the .env lives elsewhere
API=http://127.0.0.1:8080   # the API listens on loopback; the public URL goes through the reverse proxy
```

**Ground rules**

- Never edit financial rows by hand (`invoice`, `payment_transaction`, `account_ledger`, `session_credit_ledger`,
  `refund_record`, `installment`). Ledgers are append-only (AGENTS.md rules 4–6). Corrections go through the
  application (refund, reversal entry).
- Never print or paste secrets into tickets, chat or logs. Identify things by id and correlation id.
- Database sessions for investigation are **read-only**: start `psql` with
  `-c "SET default_transaction_read_only = on"` or run `SET default_transaction_read_only = on;` first.

```bash
# read-only investigation shell (owner role; do not write)
$C exec acadora-db psql -U acadora_admin -d acadora_production -v ON_ERROR_STOP=1 \
   -c "SET default_transaction_read_only = on" -P pager=off
```

---

## 1. Which version is running?

```bash
curl -fsS $API/healthz/live        # version, commit, build, builtAtUtc, latestMigration (in the binary)
docker inspect -f '{{.Config.Image}} {{.State.StartedAt}}' acadora-api
$C exec acadora-db psql -U acadora_admin -d acadora_production -tAc 'SELECT max("MigrationId") FROM "__EFMigrationsHistory"'
```

The binary's `latestMigration` must equal the database's. If they differ, readiness answers `migrations: Pending` (503).

## 2. Deploy (release procedure)

Preconditions: CI green on the release commit (backend, Flutter, secret scan, image), the release notes list
every migration, and a person approves the production deployment.

```bash
# 0. Build (or load the CI image artifact) with traceability
export ACADORA_VERSION=0.7.0 ACADORA_GIT_COMMIT=$(git rev-parse HEAD) ACADORA_BUILD_NUMBER=<ci-run> \
       ACADORA_BUILD_TIME_UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)
$C build acadora-api            # or: docker load < acadora-api-image.tar.gz

# 1. Backup (must succeed; keep the printed file name)
$C exec acadora-db sh /backup/scripts/backup.sh
# 2. Prove the backup restores (isolated DB; the live DB is not touched)
$C exec acadora-db sh /backup/scripts/restore-verify.sh /backup/out/acadora-<UTC>.dump
# 3. Migrate — explicit step; exits non-zero on failure (then STOP, see §4)
$C --profile migrate run --rm acadora-migrate
# 4. Deploy the API
$C up -d acadora-api
# 5. Verify (§3)
```

The API never migrates on its own outside Development. If step 3 is skipped, the new container refuses to start
("N pending database migration(s)"), and the old container, if still running, keeps serving.

## 3. Verify a deployment

```bash
curl -fsS $API/healthz/ready     # 200 + status Ready, database Connected, migrations UpToDate, storage Writable,
                                 # dbRoleBypassesRls false
curl -fsS $API/healthz/live      # commit / version / latestMigration are the release's
curl -fsS $API/healthz/outbox    # deadLetteredOutboxMessages 0, status Healthy
curl -s -o /dev/null -w '%{http_code}\n' $API/api/v1/finance/invoices     # 401 (auth enforced)
curl -s -o /dev/null -w '%{http_code}\n' $API/swagger/v1/swagger.json     # 404 in Production
docker logs --since 10m acadora-api 2>&1 | grep -E '"LogLevel":"(Error|Critical)"' | head
```

Then run the smoke checklist in `PRODUCTION-READINESS.md` §Smoke with the pilot tenant's test accounts: login,
student search, registration quote, invoice, payment status, Student 360, attendance. A 200 alone is not evidence.

## 4. Failed migration

1. The `acadora-migrate` run exited non-zero. **Do not start the new API.** The previous API version (if it is
   still running) stays compatible, because migrations are additive (expand/contract, §9).
2. Keep the migrate output: `$C --profile migrate run --rm acadora-migrate 2>&1 | tee migrate-<UTC>.log`.
3. EF applies each migration in its own transaction, so a failed migration leaves the previous ones applied and the
   failed one rolled back. Check: `SELECT "MigrationId" FROM "__EFMigrationsHistory" ORDER BY 1 DESC LIMIT 3;`
4. Fix forward (a corrected migration in a new release) is the default. If the database is damaged, restore the
   pre-release backup (§7) and redeploy the previous image.

## 5. Application restart / container failure

```bash
$C restart acadora-api                  # graceful; background jobs resume from the database
$C logs --since 15m acadora-api
```

`restart: always` restarts a crashed process automatically (verified in the Phase 7 rehearsal). Financial truth is
never held in memory. Pending payment attempts, outbox messages and waitlist offers are rows that the next process
picks up, and a `Pending` attempt expires after 15 minutes.

## 6. Database unavailable

Symptoms: `/healthz/ready` → 503 `database: Unavailable`; `/healthz/live` still 200; errors in the log with the
request's `CorrelationId`.

```bash
$C ps acadora-db; $C logs --since 15m acadora-db
$C exec acadora-db pg_isready -U acadora_admin -d acadora_production
df -h                                    # disk full is the most common cause
$C restart acadora-db
```

The API reconnects by itself once the database is back (verified in the rehearsal: 503 during the outage, 200
after the restart, no API restart needed).

## 7. Backup and restore

- Backup: `$C exec acadora-db sh /backup/scripts/backup.sh`. It writes `.dump`, `.sha256`, `.integrity.txt`
  (PII-free counts and rial totals) and `.meta` (UTC time, PostgreSQL version, latest migration) to `$BACKUP_DIR`.
  Copy the four files off the host. **Backup schedule, off-site location and retention: POLICY DECISION REQUIRED.**
- Restore **test** (never touches the live DB): `$C exec acadora-db sh /backup/scripts/restore-verify.sh <file.dump> [--keep]`.
  Exit 0 = checksum OK and every metric identical. With `--keep` the copy stays as `acadora_restore_check`, and a
  compatible API build can be pointed at it (`ConnectionStrings__DefaultConnection=...Database=acadora_restore_check`)
  for smoke tests.
- Real restore (disaster):
  1. `$C stop acadora-api`
  2. Verify the dump first: `restore-verify.sh <file.dump> --keep`.
  3. As the owner: `ALTER DATABASE acadora_production RENAME TO acadora_broken_<UTC>;` then
     `ALTER DATABASE acadora_restore_check RENAME TO acadora_production;` (keep the broken copy for analysis;
     nothing is deleted).
  4. `$C up -d acadora-api` using the image whose `latestMigration` matches the restored database (`.meta`).
  5. Run §3. Compare `restored.integrity.txt` with the last known good fingerprint.

## 8. Rollback

| What | How | Watch out |
|---|---|---|
| Backend application | `ACADORA_VERSION=<previous> $C up -d acadora-api` (keep the previous image tag) | Only when the previous binary is compatible with the current schema: its `latestMigration` ≤ the DB's, and the release was additive. Otherwise restore the pre-release backup (§7) as well. App rollback ≠ DB rollback. |
| Database migration | Prefer **fix forward**. EF `Down` exists (tested Up→Down→Up in Phase 6), but a Down that drops columns loses data. Use it only on a copy or with a verified backup. | Never on financial tables in production without a verified backup. |
| Configuration | Keep each `.env` version in the secret store. Restore the previous one and run `$C up -d acadora-api`. | The API refuses unsafe settings at start. Read the "Refusing to start…" line in `docker logs acadora-api`. |
| Tenant gateway configuration | Re-save the previous values through `POST /api/v1/finance/gateways/config`. The old row is soft-deleted, never overwritten. | Staging refuses live configs, Production refuses sandbox configs. |
| Flutter release | Store staged rollout: halt, then re-publish the previous build. Server contracts stay backward compatible for one release. | The app always re-queries payment state from the server. |

Rehearsed in Phase 7: a bad deployment (Production + `SMS_PROVIDER=Mock`) refused to start (crash loop with a
clear reason), and re-deploying the previous configuration was healthy again within one health interval.

## 9. Schema changes: expand → migrate → contract

1. **Expand**: add nullable columns / new tables / new indexes (`CONCURRENTLY` where large).
2. Deploy code that works with both the old and the new shape.
3. Backfill data in a separate, idempotent step.
4. Switch reads/writes to the new shape.
5. **Contract** (drop the old column) in a *later* release, after a backup.

Never combine a major schema migration, a major rewrite and a new feature in one release.

## 10. Payment failure investigation

A support request gives you a registration id, an invoice number, a payment code/token or a correlation id. Walk
the chain **Registration → Invoice → Payment attempt → Gateway → Callback → Verification → Settlement → Ledger →
Enrollment** (read-only shell):

```sql
-- which tenant owns this payment? (payment code / token, or the attempt id = gateway OrderID)
SELECT "Id", "TenantId", "InvoiceId", "GatewayProvider", "Status", "Amount", "FailureReason",
       "CreatedAtUtc", "GatewayCallbackAtUtc", "UpdatedAtUtc"
FROM payment_transaction WHERE "PaymentCode" = :'code' OR "Id"::text = :'code';
-- Status: 1 Pending, 2 Verified, 3 Failed, 4 Cancelled

SELECT "Id", "TenantId", "InvoiceNumber", "Status", "TotalAmount", "PaidAmount", "RefundedAmount"
FROM invoice WHERE "Id" = :'invoice_id';            -- Status: 1 Draft 2 Issued 3 PartiallyPaid 4 Paid 5 Overdue 6 Cancelled 7 Refunded

SELECT "Id", "Status", "FinalAmount", "InvoiceId" FROM registration WHERE "InvoiceId" = :'invoice_id';
SELECT "EntryType", "Category", "Amount", "BalanceAfter", "CreatedAtUtc"
FROM account_ledger WHERE "BillingAccountId" = (SELECT "BillingAccountId" FROM invoice WHERE "Id" = :'invoice_id')
ORDER BY "CreatedAtUtc";
SELECT "Id", "Status" FROM enrollment WHERE "StudentPersonId" = (SELECT "StudentPersonId" FROM invoice WHERE "Id" = :'invoice_id');
```

Logs: `docker logs acadora-api 2>&1 | grep '<correlation-id>'`. Every JSON log line carries `CorrelationId`,
`TenantId` and `UserId` scopes, and error responses return `correlationId` to the client.

| Observation | Meaning | Action |
|---|---|---|
| Attempt `Pending`, no callback, > 15 min | customer abandoned or the gateway never returned | nothing. It expires; the customer starts a new attempt. |
| Attempt `Pending`, callback received | server-to-server confirm failed (gateway timeout) | the customer (or `POST /finance/payments/verify` by an authorized user) re-verifies. Settlement happens once (tested). |
| Attempt `Failed` `sizpay.gateway_not_configured` / `payping.gateway_not_configured` | tenant has no active gateway config | configure the tenant gateway (§13) |
| `503 payment.sandbox_config_in_production` | the tenant's config is flagged sandbox | re-save with the live terminal |
| Attempt `Verified`, invoice not paid | **should never happen.** Settlement is atomic. | CRITICAL incident (§16). Do not edit rows. |
| Money taken at the bank, attempt `Failed` | confirm refused (wrong amount / order) | reconcile with the gateway panel. Refund at the gateway, or record it through the manual-receipt flow. |

## 11. Webhook failure

```bash
curl -fsS $API/healthz/outbox   # pendingOutboxMessages, failedOutboxMessages, deadLetteredOutboxMessages, oldestPendingAgeSeconds
docker logs acadora-api 2>&1 | grep -E 'Outbox message .* (failed|dead-lettered)'
```

```sql
SELECT "Id", "TenantId", "EventType", "RetryCount", "ErrorMessage", "OccurredAtUtc"
FROM outbox_message WHERE "ProcessedAtUtc" IS NULL ORDER BY "OccurredAtUtc" LIMIT 50;
```

- A non-2xx response or an unreachable receiver fails the delivery. The message is retried every cycle (5 s), up
  to 5 attempts, then **dead-lettered** (kept, never deleted). The log line is written at Error level.
- Every retry carries the same `X-Acadora-Delivery-Id` (`<message>-<subscription>`), so receivers must
  de-duplicate on it. `X-Acadora-Signature` is HMAC-SHA256 of the body with the subscription secret.
- **Re-drive** a dead-lettered message after the receiver is fixed. This is an operational write on a
  non-financial table, done by the owner, with a ticket:
  `UPDATE outbox_message SET "RetryCount" = 0, "ErrorMessage" = NULL WHERE "Id" = '<id>' AND "ProcessedAtUtc" IS NULL;`
- Inbound "webhooks" are the payment gateway returns. They are never trusted: only the server-to-server confirm
  settles, and forged, repeated or wrong-amount callbacks are covered by tests.

## 12. Background job failure / restart

| Job | Interval | Scope | Failure handling |
|---|---|---|---|
| Outbox processor | 5 s, batch 50 | all tenants (system context) | per-message retry ×5 → dead-letter, logged |
| Scheduled reminders (class, installment due, package exhausted) | 5 min | all tenants | cycle error logged at Error; next cycle retries. Idempotent (`TemplateKey` dedupe; running twice sends one reminder, tested) |
| Waitlist offer expiration | 5 min | per tenant (RLS) | cycle error logged; idempotent (tested on PostgreSQL) |

Restarting a job means restarting the API (`$C restart acadora-api`). Jobs keep no state outside the database.
Jobs run in every API process, so run **one replica**.

## 13. Tenant configuration (gateway, SMS, pilot tenant)

- Gateway: an owner/manager with the finance capability calls `POST /api/v1/finance/gateways/config` (SizPay: key
  data or merchant/terminal/key/IV; PayPing: API key), then `POST /api/v1/finance/gateways/test`. The credentials
  are encrypted with `PAYMENT_ENCRYPTION_KEY` and are never returned by `GET /gateways/config`.
- A tenant without a config gets `503 payment.gateway_not_configured`. It never falls back to another tenant.
- Standing up a **pilot academy from scratch** (secrets, migrate-only, onboarding, OTP login, SMS config, smoke):
  [`pilot-golive-checklist.md`](pilot-golive-checklist.md).

## 14. Secret rotation

| Secret | Rotation | Effect |
|---|---|---|
| `JWT_KEY` | new value in `.env` → `$C up -d acadora-api` | every access token becomes invalid; users log in again |
| `APP_DB_PASSWORD` | `ALTER ROLE acadora_app PASSWORD '<new>'` (owner) → `.env` → `$C up -d acadora-api` | brief reconnect |
| `POSTGRES_PASSWORD` | `ALTER ROLE acadora_admin PASSWORD '<new>'` → `.env` (used only by `acadora-migrate` and backups) | none for the API |
| `STORAGE_SIGNING_SECRET` | new value → restart | outstanding presigned URLs stop working |
| `QR_SECRET` | new value → restart | printed/dynamic QR passes must be re-issued |
| `KAVENEGAR_API_KEY` | new key in the Kavenegar panel → `.env` → restart → revoke the old one | none |
| `MEDIANASMS_API_KEY` | new access key in the Mediana panel → `.env` → restart → revoke the old one | none |
| Firebase service account | create a new key in Google Cloud IAM → mount it → restart → **delete the old key in IAM** | none |
| `PAYMENT_ENCRYPTION_KEY` | see §15 | – |

## 15. Gateway credential master-key rotation

1. Generate a new key. Set `PAYMENT_PREVIOUS_ENCRYPTION_KEY=<old>` and `PAYMENT_ENCRYPTION_KEY=<new>`, then
   `$C up -d acadora-api`. Existing credentials still decrypt with the previous key.
2. For every tenant, re-save its gateway configuration (`POST /finance/gateways/config`). It is written with the
   new key.
3. `POST /finance/gateways/test` per tenant. Then remove `PAYMENT_PREVIOUS_ENCRYPTION_KEY` and restart.

**Phase 7 note:** before Phase 7 a missing key silently fell back to a literal committed to the repository. Any
environment that ran without `PaymentGateway__EncryptionKey` (the old compose file did not set it) has tenant
credentials encrypted with a public key. Run the rotation above with
`PAYMENT_PREVIOUS_ENCRYPTION_KEY=<that former default literal, from Git history before Phase 7>`, and ask each
academy to rotate its terminal credentials at SizPay/PayPing.

## 16. User lock / deactivation

- Deactivate: `PUT /api/v1/users/{id}` with `{"isActive": false}` (staff with user-management capability). Login
  and OTP login refuse inactive users.
- Access tokens already issued stay valid until they expire (`Jwt:ExpiryHours`). For a compromised account,
  also rotate `JWT_KEY` (§14), which logs out everyone.
- Staff/teacher/student person status: `PUT /api/v1/people/{staff|teachers|students}/{id}/status`.

## 17. Incident investigation & severity

| Severity | Examples | Response |
|---|---|---|
| CRITICAL | application down, database down, cross-tenant data visible, verified payment not settled / double settled | page the owner immediately; contain first |
| HIGH | payment provider unavailable, webhook dead-letters growing, a job failing every cycle, SMS/OTP not delivered | same day |
| MEDIUM | single job failure, single integration degraded | next business day |
| INFO | slow requests (`[API-SLOW]`, > 1.5 s) | review weekly |

Alerts (how to detect each: `PRODUCTION-READINESS.md` §Alerting): readiness 503 for more than 1 min → CRITICAL;
`deadLetteredOutboxMessages > 0` → HIGH; `oldestPendingAgeSeconds > 300` → HIGH; > 5 `payment.*` errors per
10 min → HIGH; `otp.delivery_failed` responses → HIGH; any `API-ERROR-5XX` burst → HIGH.

## 18. Security incidents

For every case: **Containment → Evidence → Credential rotation → Access revocation → Validation → Recovery →
Post-incident review.** Legal/regulatory notification duties: POLICY DECISION REQUIRED (not defined by the project).

| Incident | Containment | Evidence | Rotation / revocation |
|---|---|---|---|
| Credential leak (repo, logs, laptop) | revoke at the provider first; history cleanup does not revoke anything | which credential, where, since when (never copy the value) | §14 for the leaked item |
| Unauthorized access / compromised user | deactivate user (§16); rotate `JWT_KEY` if tokens may be abused | `audit_log` for the user id; API logs by `UserId` scope | reset password / OTP phone check |
| Cross-tenant incident | stop the API (`$C stop acadora-api`); CRITICAL | logs by `TenantId`; `integrity.sql` (`invariant.payment_cross_tenant`, `rls.tables_without_rls`); `/healthz/ready` `dbRoleBypassesRls` | – |
| Suspicious payment activity | disable the tenant gateway config; keep attempts | `payment_transaction` rows + gateway panel | tenant rotates terminal credentials; §15 |
| Malicious webhook / forged callback | nothing to do for callbacks (never trusted); disable the receiving subscription for outbound issues | callback rows with `Failed` / invalid-order results | rotate the subscription secret |

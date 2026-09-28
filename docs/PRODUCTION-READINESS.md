# Production Readiness (Phase 7)

Status legend: **PASS** (evidence recorded) · **FAIL** · **BLOCKED** (genuine external dependency; the application is
prevented from pretending it passed) · **N/A**. "Unit tests pass", "fake gateway passes", "API returns 200" or "Docker
starts" are not accepted as evidence on their own (Phase 7 §69).

Evidence date: 2026-09-27 (۱۴۰۵/۰۷/۰۵). The rehearsal ran on the developer host with `docker-compose.yml` and
`ACADORA_ENVIRONMENT=Staging` (project `acadora-p7`, throwaway secrets, image `acadora-api:0.7.0-rc.1`).

## Overall

| Gate | State |
|---|---|
| **Pilot go-live** | **BLOCKED.** Credential rotation (Firebase, LLM keys, historical JWT/DB passwords) must be done by the owner at the providers; no staging or pilot host exists yet; no Kavenegar account is configured; no pilot tenant has been selected. |
| **Real SizPay transactions** | **BLOCKED — external terminal access required.** Real-money SizPay use stays restricted until a real terminal test passes. |
| **Production** | **BLOCKED** (the pilot has to come first) |

## Security & secrets

| Item | State | Evidence |
|---|---|---|
| Secret scan, working tree | PASS | gitleaks 8.28 (`.gitleaks.toml`) on the exported tree: `no leaks found`. Negative control: a planted fake service-account key and a fake connection-string password were both detected (exit 1). Runs in CI (`secret-scan` job). |
| Secret scan, full history (2,295 blobs, all refs) | **Issues** | Findings below. No values were printed or recorded. |
| Firebase Admin key (service account) | **BLOCKED (owner action)** | Type: Google service-account private key. Historical location: `src/backend/Acadora.Api/firebase-adminsdk.json`, added in 7f57816, deleted in bb73a75, reachable from every local and `origin` branch. **Rotation: not done** — the git-ignored local copy is byte-identical to the historical one, so it was never rotated. **Revocation: not done** (requires Google Cloud IAM access). **History remediation: not done** (§ below). Phase 7 stops the key reaching build/publish output (csproj `Content Remove`) and container images (`.dockerignore`). The image contains no key (verified: `ls /app` in the running container). |
| LLM gateway API keys in `opencode.json` | **BLOCKED (owner action)** | The file was tracked and in HEAD; history holds 5 distinct keys (d78fe84 … HEAD). Phase 7: `git rm --cached opencode.json` plus `.gitignore` (the local file is kept). **All 5 keys must be revoked at the providers.** |
| JWT signing key (historical) | REQUIRES ROTATION | `appsettings.json` e411bdc … 62b3f01 (blanked in f64abc6). It also survives in ignored `bin/Release` / publish output, so it was probably deployed. Every environment must use a fresh `JWT_KEY` (compose requires one). |
| DB password (historical) | REQUIRES ROTATION | `appsettings.json` fefe6be … 62b3f01. Rotate it wherever it is reused. |
| Seeded admin password (historical) | REQUIRES REVIEW | Program.cs until f64abc6. Change it on any real DB that was ever seeded with it. The demo seed now never runs outside Development/Testing (verified: 0 tenants and 0 users after migration in Staging). |
| Firebase client API keys | REQUIRES REVIEW | `google-services.json`, `firebase_options.dart`. Public by design; restrict them by package/SHA-1/bundle id in Google Cloud. |
| Android keystore / `key.properties` | REQUIRES REVIEW | Never committed. The password is weak, and the store and key passwords are the same. Back up the keystore offline. |
| Gateway-credential master key | PASS (code) / owner action | **Phase 7 finding:** `PaymentCredentialProtector` fell back to a key literal committed to the repo, and the old compose file never set `PaymentGateway__EncryptionKey`. The key is now required, with no default and a rotation path (`PreviousEncryptionKey`). Tests: `PaymentCredentialProtector_WithoutKey_Throws_NoBuiltInDefault`, `…_Rotation_…`. Existing deployments: rotate (runbook §15). |
| Audit log must not leak secrets | PASS | **Phase 7 finding:** `audit_log` stored `AppUser.PasswordHash` and `Person.NationalCode` (exact-key sanitizer). The sanitizer now covers entity property names. Test `AuditSanitizer_RedactsEntityPropertiesSerializedByInterceptor_…`. Rows written before Phase 7 still contain these values: **POLICY DECISION REQUIRED** (rows are never deleted silently). |
| OTP generation | PASS | now `RandomNumberGenerator` (was `Random.Shared`) |
| Swagger / OpenAPI | PASS | Off by default outside Development/Testing; refused in Production. Rehearsal: `/swagger/v1/swagger.json` → 404. |
| CORS | PASS | Only `CORS_ALLOWED_ORIGIN` outside local environments. Rehearsal: a hostile origin gets no `Access-Control-Allow-Origin`. |
| Error responses | PASS | No exception text outside Development; `correlationId` is included. |
| Container runs as non-root | PASS | `id -u` = 1654 |
| DB and Redis not publicly exposed | PASS | compose binds `127.0.0.1` only; Redis has no host port |

### Git history remediation

**Not performed; needs the owner's decision.** A rewrite (`git filter-repo` of `firebase-adminsdk.json` and
`opencode.json`) changes every commit hash on every branch. It needs a force-push to `github.com/hassanbht/Acadora`,
and every clone must re-clone. GitHub also keeps the old objects reachable through PR refs (`refs/pull/*`) and caches
until GitHub Support purges them. The repository is not anonymously visible (API 404), which limits exposure but does
not remove it. **Rotation, not history cleanup, is what makes the leaked credentials useless**, so rotation comes
first either way. If the rewrite is approved: back up the repo (`git clone --mirror`), run
`git filter-repo --invert-paths --path src/backend/Acadora.Api/firebase-adminsdk.json --path opencode.json`,
verify with `git log --all -- <path>` (empty) and a new full-history scan, force-push all branches, then ask GitHub
Support to purge cached views/PR refs.

## Configuration & environments

| Item | State | Evidence |
|---|---|---|
| Environment model documented | PASS | `docs/deployment-environments.md` |
| Production fails fast on missing/unsafe config | PASS | `ProductionConfiguration` + `SecretsConfiguration`; 13 unit cases. Rehearsal: Production + `SMS_PROVIDER=Mock` + http URL → "Refusing to start … 'Sms:Provider=Mock' is not allowed … must use https" (crash loop, no traffic served). |
| No development defaults in Production | PASS | No seed, no Mock SMS, no sandbox gateway config, no default secrets (each is refused) |
| Sandbox / production payment separation | PASS | `PaymentEnvironmentPolicy` (7 cases) on config save and on initiation |
| Tenant A → gateway A, no global fallback | PASS | Phase 6 tests `StartPage_UsesEachTenantsOwnTerminal_AndNeverThePlatformCredentials`, `Callback_ConfirmsWithTheAttemptTenantsCredentials_NoPlatformFallback`; missing config → `503 payment.gateway_not_configured` |
| Staging environment | **PARTIAL** | Staging configuration is defined and was rehearsed end to end on localhost. **No staging host exists** (BLOCKED: infrastructure). |

## Database

| Item | State | Evidence |
|---|---|---|
| PostgreSQL version / encoding / timezone | PASS | 16.15, UTF8, UTC (rehearsal) |
| Application role | PASS | `acadora_app`: `rolsuper OR rolbypassrls` = false; `/healthz/ready` `dbRoleBypassesRls:false`; startup refuses otherwise |
| RLS active | PASS | 123 tables with `rowsecurity` after migration; `integrity.sql` `rls.tables_without_rls = 0`; RLS suites green |
| Migration on a clean PG16 | PASS | `Phase7MigrationDeploymentTests` (Testcontainers) and the compose rehearsal: 7 migrations, 126 tables, exit 0 |
| No implicit migration on start | PASS | Staging start on an unmigrated DB: "7 pending database migration(s) … Run the release migration step", non-zero exit, 0 tables changed |
| Migration failure stops the release | PASS | exceptions at startup are no longer swallowed outside Development/Testing |
| **Compose init conflict** | PASS (fixed) | **Phase 7 finding:** `db/schema.sql` was run by initdb. On a clean PG16 it fails itself (`relation "stored_file" does not exist`, line 445) and then conflicts with EF (`relation "app_user" already exists`), so a fresh compose deployment could not be built. The initdb mount was removed. |
| Existing-data migration | **PARTIAL** | Phase 6: Up→Down→Up on PG16. No pre-Phase-7 production database exists to upgrade; repeat on the pilot's first real upgrade. |
| Reviewable migration script | PASS | CI artifact `migrations-idempotent.sql` (`dotnet ef migrations script --idempotent`) |

## Backup & restore

| Item | State | Evidence |
|---|---|---|
| Backup | PASS | `db/ops/backup.sh`: custom-format dump, sha256, PII-free fingerprint, meta (UTC, PG version, latest migration) |
| Restore test (isolated DB) | PASS | `Phase7BackupRestoreDrillTests` on PG16 with real API-produced data (counter-paid registrations, online payment verified, refund, ledger, enrollments): checksum OK, **fingerprint identical** (counts: invoices, paid invoices, payments, refunds, installments, ledger, registrations, enrollments, attendance; rial totals; latest migration), all invariants 0, live DB untouched, corrupted dump rejected. Compose: "RESTORE VERIFIED: 33 metrics identical". |
| Backup schedule / off-site copy / retention | **POLICY DECISION REQUIRED** | Not defined by the project. |
| RPO / RTO | **POLICY DECISION REQUIRED** | No contractual targets are claimed. With manual `backup.sh`, the RPO is the time since the last backup. |

## Health, logging, observability

| Item | State | Evidence |
|---|---|---|
| Liveness / readiness separated | PASS | `/healthz/live` (process + build info) and `/healthz/ready` (DB, pending migrations, storage writable) |
| Readiness is real | PASS | **Phase 7 finding:** `/health/ready` hardcoded "DB/payment/SMS OK". It now uses the real probe. Rehearsal: DB stopped → 503 `database: Unavailable`, live 200; DB back → 200 without an API restart. |
| Health output leaks nothing | PASS | no tenant count, exception text, environment name or connection info (tests + rehearsal) |
| Structured logging | PASS | JSON console with scopes outside Development (rehearsal output) |
| Correlation IDs | PASS | one mechanism: `X-Correlation-ID` reused when safe or generated, echoed, in the log scope and in ProblemDetails (test + rehearsal) |
| Payment observability | PASS | attempt rows (tenant, invoice, provider, status, failure reason, timestamps) + logs by correlation id; runbook §10 |
| Background jobs observable | PASS | cycle errors at Error level; outbox per-message warnings; dead-letter at Error; `/healthz/outbox` |
| Webhooks observable | PASS | **Phase 7 finding:** a failed webhook delivery (non-2xx / unreachable) was marked processed and lost. Failures now retry ×5, then dead-letter, and are logged and counted. Stable `X-Acadora-Delivery-Id`. Tests: `OutboxProcessor_FailedWebhookDelivery_…`, `…TransientWebhookFailure_SucceedsOnRetry`. |
| SMS observability | PASS | Kavenegar and Medianasms adapters log pattern, masked receptor and provider status; never the key, the URL or the token values (tests) |

## Alerting

| Alert | Severity | Signal | State |
|---|---|---|---|
| Application unavailable | CRITICAL | `/healthz/live` not 200 for 1 min | defined; **no monitoring system deployed** (BLOCKED: infra). The compose healthcheck marks the container unhealthy (verified). |
| Database unavailable | CRITICAL | `/healthz/ready` `database != Connected` | defined; signal verified in the rehearsal |
| Migration pending/failure | CRITICAL | `/healthz/ready` `migrations: Pending`; `acadora-migrate` exit ≠ 0 | defined; signal verified |
| High error rate | HIGH | `API-ERROR-5XX` log lines per 5 min | defined |
| Background job failures | HIGH | "cycle failed" / "Error occurred during …" at Error level | defined |
| Webhook failures | HIGH | `deadLetteredOutboxMessages > 0`, `oldestPendingAgeSeconds > 300` | defined; signal verified by test |
| Repeated payment verification failures | HIGH | > 5 `payment.*` 4xx/5xx per 10 min in logs | defined |
| Payment provider unavailable | HIGH | `…gateway…` errors, attempts `Failed` with provider codes | defined; failure-safe behaviour tested |
| SMS/OTP not delivered | HIGH | `otp.delivery_failed` responses; Kavenegar warnings | defined |
| Storage unavailable | CRITICAL | `/healthz/ready` `storage: Unavailable` | defined |
| Cross-tenant isolation | CRITICAL | `integrity.sql` invariants ≠ 0; `dbRoleBypassesRls:true` | defined |

**Alerting overall: PARTIAL.** The signals exist and were verified. No alert-delivery system (uptime checker / log
alerting) has been provisioned, and the repository contains none to reuse. **BLOCKED: infrastructure.**

## Payments, registration, enrollment, attendance

| Item | State | Evidence |
|---|---|---|
| Real SizPay test | **BLOCKED — external terminal access required** | fake-server tests are not counted as evidence |
| Payment integrity | PASS | the full suite (settle once, duplicate/forged/wrong-amount callbacks, concurrent verify, refund limits) + Phase 7 outage tests: gateway down at initiate → no settlement, later retry works; timeout at confirm → not settled, delayed callbacks settle **exactly once** |
| Restart safety (payments/jobs/webhooks) | PASS | state is in DB rows (Pending attempt, outbox, waitlist). Rehearsal: process terminated → auto-restart (RestartCount 1) → ready 200 |
| Payment reminder executed twice | PASS | `RunOnceAsync_InstallmentReminder_JobExecutedTwice_SendsExactlyOneReminder_NoFinancialEffect` |
| Registration / enrollment / attendance / Student 360 / installments / guardian / teacher / staff flows | PASS (test suites) / **BLOCKED (pilot)** | green on InMemory and PostgreSQL 16; the real pilot run needs a pilot tenant (see Pilot) |

## Security smoke matrix

Covered by the existing suites on every CI run (names from `docs/audit/10-test-scenarios.md` and the Phase 1–6
suites). They are re-run against staging once a staging host exists.

| Scenario | Expected | State |
|---|---|---|
| Unauthenticated → protected | 401 | PASS (suite; rehearsal `curl` → 401) |
| Student A → Student B, Guardian → unrelated child, Teacher → other class, Branch A → Branch B, Tenant A → Tenant B (students, invoices, payment attempts, gateway config) | DENY / 404 | PASS (Phase 1/2/5/6 suites) |
| Client price manipulation | ignored (server price) | PASS (`client asked for 1 rial; server charges the due amount`) |
| Fake / duplicate callback, wrong amount | DENY / idempotent | PASS |
| Duplicate registration / concurrent last seat | idempotent / one winner | PASS (Phase 3/4 PostgreSQL suites) |
| Unauthorized refund | 403 | PASS |
| Same matrix against staging | – | **BLOCKED** (no staging host) |

## Storage, notifications

| Item | State | Evidence |
|---|---|---|
| Storage persistence | PASS | **Phase 7 finding:** files went to `/app/app_data/storage` inside the container and were lost on every redeploy. There is now an explicit `acadora_storage` volume (required setting); readiness checks that it is writable. |
| File authorization | PASS | Phase 2 file-scope suites (URL alone is never authorization) |
| SMS provider | **PARTIAL / BLOCKED** | **Phase 7 finding:** production had no SMS provider; OTP went to an in-memory mock and the "Kavenegar" class was a stub that always answered success. There is now a real Kavenegar `verify/lookup` adapter (tests with a stub server), and the Mock is refused in Production. **Real delivery is unverified: no Kavenegar account or approved OTP template (`otp-login`).** A Medianasms adapter (`Sms:Provider=Medianasms`, official SDK API, stub-server tests) was added; also unverified — its REST host did not resolve / answered 502 from the build environment, and no account, sender line or approved pattern exists yet. |
| Push (Firebase) | BLOCKED | needs the rotated service-account key, mounted read-only |
| Notification templates / localization | N/A for Phase 7 | unchanged |

## CI/CD & release

| Item | State | Evidence |
|---|---|---|
| CI pipeline | PASS (defined) | `.github/workflows/ci.yml`: build → domain tests → API + PostgreSQL tests → migration script → Flutter analyze + tests → secret scan → image with traceability. **It has not run on GitHub yet** (it runs on the first push). |
| CI failure policy | PASS | no `continue-on-error`; the image job needs every gate |
| Deploy stages (staging → approval → production) | BLOCKED | no hosts; manual procedure in runbook §2 |
| Release traceability | PASS | `/healthz/live` → version / commit / build / builtAtUtc / latestMigration; image labels (rehearsal output) |
| Dockerfile builds | PASS | **Phase 7 finding:** it copied a non-existent `Acadora.sln`, used `-preview` base images and its healthcheck used a `curl` the image did not have. Fixed and built (`acadora-api:0.7.0-rc.1`). |

## Flutter

| Item | State | Evidence |
|---|---|---|
| Legacy failures (13) | PASS | 281 pass / 0 fail; `flutter analyze`: no issues. Classification below. |
| Production-like build | **BLOCKED** | Release signing needs the owner's keystore, and the API base URL / Firebase project per environment need decisions. Not built in Phase 7. |
| Payment return re-test | PASS (logic) | the app re-queries server state (Phase 5); a device test waits for the pilot build |

| Test | Classification | Fix |
|---|---|---|
| `widget_test` boot | Outdated text expectation | trailing space in the expected title |
| `auth_flow_test` tabs | Outdated text expectation | login/register tabs checked by type plus contained text |
| `role_capabilities…` repository | Environment issue | `TestWidgetsFlutterBinding.ensureInitialized()` |
| `registration_form_settings…` schedule | Environment issue | same |
| `branches_dispatch` ×2 | Fixture problem | seed name trimmed; expectation of 2 seeded branches |
| `whitelabel_branding` preset | Outdated text expectation | trimmed |
| `kiosk_flow` scan button | Outdated text expectation | new camera label |
| `interactive_and_operations` homework / rooms | Outdated text / fixture | new label; rooms passed explicitly (no in-memory mock data) |
| `practical_features` packages | Fixture problem | packages passed explicitly |
| `executive_analytics_and_b2b` loans | **Real UI bug** | `EquipmentLoanManagerScreen` now watches `equipmentLoanListProvider` (new loans were never shown) |
| `staff_console` enrollment | Fixture + obsolete expectation + **real UI bug** | a failed save showed nothing; it now shows the mapped error (`reg_err_not_editable`) |

## Pilot

| Item | State |
|---|---|
| Pilot tenant, branches, staff/teacher/student/guardian accounts, support contact | **BLOCKED — business decision** (no pilot academy has been named) |
| Pilot registration / payment / enrollment / attendance | **BLOCKED.** The flows pass on PostgreSQL in the suites and the drill; the real pilot run needs the tenant and a host. Real payment: BLOCKED (SizPay terminal). |
| Pilot multi-tenant check after deployment | BLOCKED (host) |
| Performance baseline | **BLOCKED.** Not measured on production-like data or hardware; no thresholds are invented. Slow requests > 1.5 s are logged (`[API-SLOW]`). Measure on the pilot host. |

## Rollback & disaster recovery

| Item | State | Evidence |
|---|---|---|
| Rollback procedure | PASS (rehearsed) | a bad config deployment refused to start, and redeploying the previous configuration → ready 200 (runbook §8) |
| DR drills | PASS (rehearsed) | DB unavailable → 503 → recovered; process crash → auto-restart; bad deployment → fail-fast + rollback; payment provider unavailable → tests; restore → drill |
| Operations runbook | PASS | `docs/operations-runbook.md` |

## Test baseline (Phase 7 exit)

| Suite | Phase 6 | Phase 7 |
|---|---|---|
| Backend API (incl. PostgreSQL 16 / RLS / migration / backup-restore) | 331 / 0 | **366 / 0** |
| Domain | 286 / 0 | **290 / 0** |
| Flutter | 268 / 13 | **281 / 0** (`flutter analyze`: no issues) |

## Smoke checklist (post-deployment, pilot tenant only)

`/healthz/ready` 200 · `/healthz/live` commit = release · `/healthz/outbox` dead-letter 0 · staff login (OTP delivered) ·
student search · registration quote → create → invoice · payment status query · (real payment only with a real
gateway) · enrollment visible in Student 360 · attendance save for an assigned class · teacher cannot open an
unassigned class · guardian sees only linked children · logs: no unexpected Error lines.

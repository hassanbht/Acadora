# Deployment Environments (Phase 7)

How Acadora runs in each environment, which settings each one needs, and which safety rules the application
enforces itself. Operational procedures are in [`operations-runbook.md`](operations-runbook.md); the go-live
evidence is in [`PRODUCTION-READINESS.md`](PRODUCTION-READINESS.md).

## 1. Lifecycle

```
Local (Development) → CI (Testing, Testcontainers PG16) → Staging → Pilot academy (Production env, one tenant) → Production
```

There is no path from a developer machine to Production that skips CI and the release steps
(`backup → migrate → deploy → verify`, runbook §2).

| | Development | Testing (CI) | Staging | Production (Pilot and later) |
|---|---|---|---|---|
| `ASPNETCORE_ENVIRONMENT` | `Development` | `Testing` / `RlsIntegrationTesting` | `Staging` | `Production` |
| Runs where | developer machine (`dotnet run`) | GitHub Actions `ubuntu-latest` | `docker-compose.yml` on the staging host with its own `.env` | `docker-compose.yml` on the production host with its own `.env` |
| Database | local PG (design-time default) | EF InMemory + ephemeral PostgreSQL 16 (Testcontainers) | its own PostgreSQL 16 volume | its own PostgreSQL 16 volume |
| DB role of the API | any (warning when it bypasses RLS) | restricted role in the RLS suites | `acadora_app` (NOSUPERUSER NOBYPASSRLS); startup refuses otherwise | same |
| Schema changes | auto-migrate on start | EnsureCreated / auto-migrate | **explicit** `acadora-migrate` step only | **explicit** `acadora-migrate` step only |
| Demo seed (demo tenant / admin) | yes | yes | **never** | **never** |
| Storage | `bin/…/app_data/storage` | sandbox / temp | `acadora_storage` volume → `/var/lib/acadora/storage` | same (own volume) |
| JWT / Storage / QR secrets | built-in *local-only* placeholders | built-in placeholders | own values in `.env` (≥ 32 chars, required) | own values (required) |
| Gateway-credential master key | local placeholder | local placeholder / test keys | own `PAYMENT_ENCRYPTION_KEY` (required) | own key (required) |
| SMS (OTP) | Mock (in memory, nothing sent) | Mock | `Mock` allowed, or Kavenegar / Medianasms with a test line | **Kavenegar or Medianasms required** (Mock refused) |
| Push (Firebase) | optional | off | optional: staging Firebase project | optional: production Firebase project |
| Payment gateway | local sandbox + demo tenant server keys | fake SizPay/PayPing handlers | tenant configs must be **sandbox**; live refused unless `PAYMENT_ALLOW_LIVE_OUTSIDE_PRODUCTION=true` | tenant configs must be **live**; sandbox refused |
| Public base URL (gateway return) | not needed (sandbox) | fixed test value | `PUBLIC_BASE_URL` (http allowed) | `PUBLIC_BASE_URL`, **https required** |
| Background jobs | on | off (`Testing`), on (`RlsIntegrationTesting`) | on | on |
| Webhook endpoints | tenant-configured | fake handler | tenant-configured (test receivers only) | tenant-configured |
| Swagger / OpenAPI | on | on | off (enable with `Swagger__Enabled=true` only for an internal staging host) | **off, cannot be enabled** |
| CORS | any origin | any origin | `CORS_ALLOWED_ORIGIN` only | `CORS_ALLOWED_ORIGIN` only |
| Logging | console text, EF SQL at Information | console | JSON console with scopes; EF SQL at Warning | same |
| Feature flags | none at deployment level (tenant feature flags live in the DB) | – | – | – |

## 2. What the application enforces itself (fail fast)

Outside Development/Testing the API **does not start** when one of these is wrong
(`Acadora.Api/Operations/ProductionConfiguration.cs`, `Security/SecretsConfiguration.cs`). The message names the
setting, never its value.

| Setting | Rule |
|---|---|
| `ConnectionStrings__DefaultConnection` | required |
| `Jwt__Key`, `Storage__SigningSecret`, `Security__QrSecret`, `PaymentGateway__EncryptionKey` | required, ≥ 32 characters; no built-in default exists any more |
| `Database__RequireRlsEnforcedRole` | must be `true` in Production; the API then refuses a SUPERUSER/BYPASSRLS DB role |
| pending EF migrations | the API refuses to start ("run the release migration step") |
| `Sms__Provider` | required; `Kavenegar` needs `Sms__Kavenegar__ApiKey`; `Medianasms` needs `Sms__Medianasms__ApiKey`, `Sms__Medianasms__Originator` (sender line) and an https `Sms__Medianasms__BaseUrl`, plus `Sms__Medianasms__Patterns__otp-login` = the panel code of the approved OTP pattern; `Mock` refused in Production |
| `Auth__FamilyLogin__InitialPassword` | optional (default `123456`): initial password of student/guardian accounts created by reception; login reports `mustChangePassword` while it is in use |
| `Auth__FamilyLogin__ForcePasswordChange` | optional (default `true`): the app shows only the change-password screen until a personal password is set |
| `Storage__RootDirectory` | required, absolute path (the image sets `/var/lib/acadora/storage`) |
| `PaymentGateway__PublicBaseUrl` | required absolute URL; https in Production |
| `Firebase__CredentialsPath` | optional; if set, the file must exist |
| `Swagger__Enabled` | must not be `true` in Production |
| a failed migration / schema check at startup | stops the process (it used to be logged and ignored) |

Payment environment separation (`Payments/PaymentEnvironmentPolicy.cs`) applies to saving a tenant gateway
configuration (409) and to every payment initiation (503):

| Environment | Sandbox tenant config | Live tenant config |
|---|---|---|
| Development / Testing | allowed | allowed |
| Staging (any non-local, non-Production) | allowed | refused unless `PaymentGateway__AllowLiveTransactions=true` |
| Production | **refused** (`payment.sandbox_config_in_production`) | allowed |

Tenant isolation of gateways is unchanged from Phase 5/6: a tenant only ever uses its own `tenant_payment_config`
row. Without one it gets `503 payment.gateway_not_configured`. There is no platform-wide credential outside the
Development demo tenant.

## 3. Environment files

Each environment has its own `.env` next to `docker-compose.yml`. It is never committed, and values are never
shared between environments. The template is [`.env.example`](../.env.example). A staging `.env` must not contain
any production value: its own DB passwords, JWT key, encryption key, Firebase project and SMS line.

## 4. Deployment topology (single host, pilot scale)

```
Internet ──TLS──► reverse proxy (host) ──► 127.0.0.1:8080 acadora-api (non-root, read-only secrets)
                                                   │
                                                   ├─► acadora-db  (PostgreSQL 16, 127.0.0.1:5432 only, volume postgres_data)
                                                   ├─► acadora_storage volume (/var/lib/acadora/storage)
                                                   ├─► Kavenegar (SMS/OTP)      ├─► SizPay / PayPing (per tenant)
                                                   └─► Firebase FCM (optional)  └─► tenant webhook receivers
acadora-redis: internal only (not used by the application today)
```

Constraints for the pilot:

* **One API replica.** The outbox processor, reminder job, waitlist job and the in-memory rate limiter all assume a
  single instance (no `SKIP LOCKED` claim). Running two replicas would duplicate webhook deliveries.
* TLS terminates at the host reverse proxy. The API itself listens on plain HTTP on loopback.

## 5. Release traceability

| Item | Where it comes from | Where to read it |
|---|---|---|
| Git commit | `ACADORA_GIT_COMMIT` build arg (CI: `GITHUB_SHA`) | `GET /healthz/live` → `commit`; image label `org.opencontainers.image.revision` |
| Application version | `ACADORA_VERSION` (tag `vX.Y.Z` → `X.Y.Z`) | `/healthz/live` → `version`; `/health` |
| Build | `ACADORA_BUILD_NUMBER`, `ACADORA_BUILD_TIME_UTC` | `/healthz/live` → `build`, `builtAtUtc` |
| Migration version | latest `[Migration]` in the binary | `/healthz/live` → `latestMigration`; DB: `SELECT max("MigrationId") FROM "__EFMigrationsHistory"`; backup `.meta` |
| Flutter version | `pubspec.yaml` `version:` (currently `1.0.0+1`) | app "about" / store listing |
| Deployment timestamp | container start | `docker inspect -f '{{.State.StartedAt}}' acadora-api` |

`/healthz/live` answering `commit: "unknown"` means the running binary was not built by the release pipeline.

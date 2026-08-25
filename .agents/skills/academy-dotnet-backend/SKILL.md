---
name: academy-dotnet-backend
description: Conventions for the Academy OS ASP.NET Core (.NET 10) backend — modular monolith layout, multi-tenancy with Postgres RLS, Result-based error handling, EF Core rules, outbox events, payment/SMS/push adapters, and API contracts. Use this skill whenever writing, editing, or reviewing any C# code, EF migration, API endpoint, or background job in this repo. Load it even for a "small" endpoint — the tenant and money rules apply everywhere.
---

# Academy OS — .NET Backend

## Layout

```
src/Academy.Api/                 Host, Minimal API, auth, swagger
src/Academy.SharedKernel/        Result<T>, Error, Money, PhoneNumber, JalaliDate, IClock, ITenantContext
src/Academy.Modules.<Name>/      Domain / Application / Infrastructure / Endpoints
src/Academy.Infrastructure/      EF, storage, sms, push, payment adapters, outbox dispatcher
```
Style: Modular Monolith + Vertical Slice + **Selective** CQRS. Do not add MediatR pipelines to simple CRUD. Reserve read models for dashboards, reports and search only.

## Multi-tenancy (critical)

- `ITenantContext.TenantId` resolved from the JWT `tid` claim. Never from a query parameter.
- A `DbCommandInterceptor` issues `SET LOCAL app.tenant_id = '<uuid>'` before every command. If you write raw SQL or use Dapper, it must go through the same connection/interceptor.
- The application DB role must not have `BYPASSRLS`. Do not add `IgnoreQueryFilters()` to "fix" a query.
- Every new tenant-scoped table needs `tenant_id`, an RLS policy, and a leak test.

## Error handling

```csharp
public async Task<Result<EnrollmentId>> Handle(EnrollStudent cmd, CancellationToken ct)
{
    if (classGroup.IsFull) return Error.Conflict("enrollment.class_full", "ظرفیت کلاس تکمیل است");
    ...
}
```
- Domain failures → `Result<T>` with a stable machine-readable code + Persian message.
- Exceptions only for genuinely exceptional conditions. Map to RFC7807 ProblemDetails at the edge.
- Error codes are part of the API contract; the Flutter app switches on them. Never rename one silently.

## EF Core

- `AsNoTracking()` for reads. Never return `IQueryable` out of a repository.
- Explicit configuration classes (`IEntityTypeConfiguration<T>`), no attribute-only mapping.
- Migrations are additive; a destructive migration needs a documented rollback in the PR.
- Money: `numeric(18,0)`; configure with a `MoneyConverter`. Dates: `timestamptz`, always UTC via `IClock`.

## Outbox

Domain events are written to `outbox_message` **in the same transaction** as the state change. A `BackgroundService` dispatches with retry + dead-letter. Never call a notification service directly from a command handler.

## Adapters

`IPaymentGateway`, `ISmsProvider`, `IPushProvider`, `IFileStorage` — always code against the interface. Register per-tenant configuration through options. Every adapter needs a `Sandbox` implementation used by tests and the demo tenant.

## API

- `/api/v1`, cursor pagination on lists, `Idempotency-Key` required on financial + sync POSTs.
- Auth: 15-minute JWT + rotating refresh token with reuse detection.
- Authorization uses capabilities (`attendance.finalize`, `finance.collect`), never role name checks.
- Record-level rules: teacher → own classes; guardian → linked children; staff → own branch.

## Testing

Every module needs: domain unit tests, an RLS leak test, and an integration test through the endpoint using Testcontainers-Postgres.

---
name: academy-postgres
description: PostgreSQL schema, migration, indexing, Row Level Security and query-performance conventions for Academy OS. Use this skill whenever adding or altering a table or column, writing a migration, writing raw SQL or a report query, adding an index, or debugging a slow query in this repo. Load it before any change to db/schema.sql or any EF Core migration.
---

# Academy OS — PostgreSQL

Canonical schema: `db/schema.sql`. Read it before proposing a change.

## Conventions

- `snake_case`, singular table names, `uuid` primary keys (UUID v7 generated app-side).
- **Every tenant-scoped table has `tenant_id uuid NOT NULL`** plus an RLS policy — no exceptions.
- Money: `numeric(18,0)` (Rial). Timestamps: `timestamptz`, UTC. Dates without time: `date`.
- Soft delete: `deleted_at timestamptz`. Partial indexes should exclude deleted rows.
- Flexible/versioned structures (form templates, recurrence, price plans, policies) live in `jsonb`.

## Row Level Security

```sql
ALTER TABLE <t> ENABLE ROW LEVEL SECURITY;
ALTER TABLE <t> FORCE ROW LEVEL SECURITY;
CREATE POLICY tenant_isolation ON <t>
  USING (tenant_id = current_setting('app.tenant_id', true)::uuid)
  WITH CHECK (tenant_id = current_setting('app.tenant_id', true)::uuid);
```
New table without this = rejected PR. Add a leak test to the suite for each new table.

## Scheduling integrity

Room and teacher double-booking is prevented by `EXCLUDE USING gist` constraints on `session` (see schema). If you add another resource that can be double-booked, add the same kind of constraint — do not rely on application checks alone.

## Ledgers

`account_ledger` and `session_credit_ledger` are append-only. Revoke UPDATE/DELETE from the app role on these tables. `balance_after` is stored for auditability; the materialized `student_account.balance` must always equal the latest `balance_after`. Add a reconciliation job + test.

## Indexing

- Person search: `gin (search_name gin_trgm_ops)` on the normalized name. Always search the normalized column.
- Time-ranged queries: `(tenant_id, starts_at)`.
- Add an index only with a query that needs it; note that query in the migration comment.
- Enable `pg_stat_statements`; review the top 10 slowest queries each sprint.

## Migrations

- Additive first: add column nullable → backfill in batches → add constraint.
- Never rename a column in one step on a live table; add-new → dual-write → migrate → drop.
- A destructive migration requires a documented rollback and a fresh backup in the PR checklist.
- Every migration must run on a copy of production-sized data before release.

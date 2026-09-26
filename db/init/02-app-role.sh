#!/bin/sh
# Phase 2 (P7) — PostgreSQL application role for the API.
# The API connects as acadora_app (NOSUPERUSER NOBYPASSRLS), so the RLS tenant_isolation policies are really
# enforced; schema migrations run as the owner role (POSTGRES_USER) via ConnectionStrings__MigrationConnection,
# which also GRANTs acadora_app DML on every table it creates.
# Runs only when the data volume is initialised for the first time. For an existing volume, run the same
# statements once by hand (see docs/09-SECURITY-MULTITENANCY.md → "Database isolation (Phase 2)").
set -e
: "${APP_DB_PASSWORD:?set APP_DB_PASSWORD in .env}"

psql -v ON_ERROR_STOP=1 -v app_password="$APP_DB_PASSWORD" --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<'EOSQL'
SELECT format('CREATE ROLE acadora_app LOGIN NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE PASSWORD %L', :'app_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'acadora_app') \gexec
ALTER ROLE acadora_app NOSUPERUSER NOBYPASSRLS;
SELECT format('GRANT CONNECT ON DATABASE %I TO acadora_app', current_database()) \gexec
GRANT USAGE ON SCHEMA public TO acadora_app;
EOSQL

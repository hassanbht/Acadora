#!/bin/sh
# Phase 7 (§22/§23): restore a backup into an ISOLATED database on the same server and prove it matches.
#   docker compose exec acadora-db sh /backup/scripts/restore-verify.sh /backup/out/acadora-<UTC>.dump [--keep]
# Steps: checksum -> create empty acadora_restore_check -> pg_restore -> integrity.sql -> compare with the
# fingerprint taken at backup time. Exit 0 only when every metric (counts, rial totals, invariants, latest
# migration) is identical. The live database is never touched. --keep leaves acadora_restore_check in place so a
# compatible API build can be pointed at it for smoke tests (docs/operations-runbook.md, "Restore").
set -eu
DUMP="${1:?usage: restore-verify.sh <file.dump> [--keep]}"
KEEP="${2:-}"
USER_NAME="${POSTGRES_USER:?}"
TARGET=acadora_restore_check
BASE="${DUMP%.dump}"

( cd "$(dirname "$DUMP")" && sha256sum -c "$(basename "$DUMP").sha256" )
psql -U "$USER_NAME" -d postgres -v ON_ERROR_STOP=1 -q -c "DROP DATABASE IF EXISTS $TARGET"
psql -U "$USER_NAME" -d postgres -v ON_ERROR_STOP=1 -q -c "CREATE DATABASE $TARGET"
pg_restore -U "$USER_NAME" -d "$TARGET" --exit-on-error --no-password "$DUMP"
psql -U "$USER_NAME" -d "$TARGET" -v ON_ERROR_STOP=1 -q -f /backup/scripts/integrity.sql > "$BASE.restored.integrity.txt"

RESULT=0
if diff -u "$BASE.integrity.txt" "$BASE.restored.integrity.txt"; then
  echo "RESTORE VERIFIED: $(wc -l < "$BASE.integrity.txt" | tr -d ' ') metrics identical ($DUMP)"
else
  echo "RESTORE MISMATCH: see diff above" >&2
  RESULT=1
fi
if grep -E '^(invariant|rls)\.' "$BASE.restored.integrity.txt" | grep -v '|0$'; then
  echo "WARNING: invariant violations present in the backed-up data (listed above)" >&2
fi
[ "$KEEP" = "--keep" ] || psql -U "$USER_NAME" -d postgres -q -c "DROP DATABASE $TARGET"
exit $RESULT

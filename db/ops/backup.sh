#!/bin/sh
# Phase 7 (§21): verified logical backup. Runs inside the acadora-db container:
#   docker compose exec acadora-db sh /backup/scripts/backup.sh
# Writes to /backup/out (host: $BACKUP_DIR, default ./backups):
#   acadora-<UTC>.dump            pg_dump custom format (compressed; restore with pg_restore)
#   acadora-<UTC>.dump.sha256     checksum
#   acadora-<UTC>.integrity.txt   PII-free fingerprint (integrity.sql) taken right after the dump
#   acadora-<UTC>.meta            UTC timestamp, PostgreSQL version, latest EF migration, size
# Non-zero exit on any failure. A backup is only trusted after restore-verify.sh has succeeded on it.
set -eu
DB="${POSTGRES_DB:?}"
USER_NAME="${POSTGRES_USER:?}"
OUT_DIR=/backup/out
TS=$(date -u +%Y%m%dT%H%M%SZ)
BASE="$OUT_DIR/acadora-$TS"

mkdir -p "$OUT_DIR"
pg_dump -U "$USER_NAME" -d "$DB" --format=custom --compress=6 --no-password -f "$BASE.dump.partial"
mv "$BASE.dump.partial" "$BASE.dump"
( cd "$OUT_DIR" && sha256sum "acadora-$TS.dump" > "acadora-$TS.dump.sha256" )
psql -U "$USER_NAME" -d "$DB" -v ON_ERROR_STOP=1 -q -f /backup/scripts/integrity.sql > "$BASE.integrity.txt"
{
  echo "backup_utc=$TS"
  echo "postgres_version=$(psql -U "$USER_NAME" -d "$DB" -tA -c 'SHOW server_version')"
  echo "latest_migration=$(grep '^migration.latest|' "$BASE.integrity.txt" | cut -d'|' -f2)"
  echo "size_bytes=$(wc -c < "$BASE.dump" | tr -d ' ')"
} > "$BASE.meta"
echo "$BASE.dump"

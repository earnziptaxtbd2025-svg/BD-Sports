#!/usr/bin/env bash
# Phase J: verify a backup can be restored in a CONTROLLED, SEPARATE database and compare row counts.
# Never restores into the source. Needs pg_dump/psql (Supabase: use the DB connection string).
# Usage:
#   SOURCE_DB_URL="postgres://..." RESTORE_DB_URL="postgres://...separate..." \
#   TABLES="tournaments teams players matches" ./scripts/backup_restore_verify.sh
set -euo pipefail
: "${SOURCE_DB_URL:?}"; : "${RESTORE_DB_URL:?}"; TABLES=${TABLES:-"tournaments teams players matches"}
[[ "$SOURCE_DB_URL" != "$RESTORE_DB_URL" ]] || { echo "REFUSED: restore target equals source"; exit 1; }
read -r -p "RESTORE_DB_URL must be a disposable test database. Type YES to continue: " a; [[ "$a" == "YES" ]] || exit 1
F="backup_$(date +%Y%m%d_%H%M%S).dump"
pg_dump --format=custom --no-owner --schema=public "$SOURCE_DB_URL" -f "$F"        # read-only on source
echo "Backup file: $F ($(du -h "$F" | cut -f1))"
pg_restore --no-owner --clean --if-exists --schema=public -d "$RESTORE_DB_URL" "$F"
ok=1
for t in $TABLES; do
  s=$(psql "$SOURCE_DB_URL" -Atc "select count(*) from public.$t"); r=$(psql "$RESTORE_DB_URL" -Atc "select count(*) from public.$t")
  [[ "$s" == "$r" ]] && echo "PASS $t: $s rows" || { echo "FAIL $t: source $s vs restored $r (writes during backup? re-check)"; ok=0; }
done
[[ $ok -eq 1 ]] && echo "RESULT: backup restore verified for listed tables" || echo "RESULT: MISMATCH - investigate"
echo "Record backup mechanism, schedule, retention and limitations in the Data Integrity sheet. Delete $F securely (contains personal data)."

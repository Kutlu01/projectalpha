#!/bin/bash
# Temiz bir test veritabanı kurar, migration + seed uygular ve pgTAP testlerini çalıştırır.
set -euo pipefail
cd "$(dirname "$0")/.."
DB=${TEST_DB:-projectalpha_test}
pg_ctlcluster 16 main start 2>/dev/null || true
PSQL=(runuser -u postgres -- psql -X -q -v ON_ERROR_STOP=1)
"${PSQL[@]}" -d postgres -c "drop database if exists $DB" -c "create database $DB"
apply() { "${PSQL[@]}" -d "$DB" -f - < "$1" >/dev/null; }
apply supabase/tests/000_bootstrap.sql
for f in supabase/migrations/*.sql; do [ -e "$f" ] && apply "$f"; done
[ -f supabase/seed.sql ] && apply supabase/seed.sql
cd /tmp && runuser -u postgres -- pg_prove -d "$DB" "$OLDPWD"/supabase/tests/*.test.sql

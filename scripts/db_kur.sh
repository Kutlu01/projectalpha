#!/bin/bash
# Temiz bir test veritabanı kurar: bootstrap + migration'lar (+ SEED=1 ise seed). Çıktı vermez.
# Kullanım: TEST_DB=ad SEED=0|1 bash scripts/db_kur.sh
set -euo pipefail
cd "$(dirname "$0")/.."
DB=${TEST_DB:-projectalpha_test}
SEED=${SEED:-1}
pg_ctlcluster 16 main start >/dev/null 2>&1 || true
export PGOPTIONS="-c client_min_messages=warning"
PSQL=(runuser -u postgres -- psql -X -q -v ON_ERROR_STOP=1)
"${PSQL[@]}" -d postgres -c "drop database if exists $DB" -c "create database $DB" >/dev/null
apply() { "${PSQL[@]}" -d "$DB" -f - < "$1" >/dev/null; }
apply supabase/tests/000_bootstrap.sql
for f in supabase/migrations/*.sql; do [ -e "$f" ] && apply "$f"; done
if [ "$SEED" = 1 ] && [ -f supabase/seed.sql ]; then apply supabase/seed.sql; fi

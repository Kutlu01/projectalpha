#!/bin/bash
# Temiz bir test veritabanı kurar, migration + seed uygular ve pgTAP testlerini çalıştırır.
set -euo pipefail
cd "$(dirname "$0")/.."
DB=${TEST_DB:-projectalpha_test}
TEST_DB=$DB SEED=1 bash scripts/db_kur.sh
cd /tmp && runuser -u postgres -- pg_prove -d "$DB" "$OLDPWD"/supabase/tests/*.test.sql

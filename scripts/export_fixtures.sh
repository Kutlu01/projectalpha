#!/bin/bash
# test_db.sh'in kurduğu veritabanından Flutter test fixture'larını üretir (anon rolüyle).
set -euo pipefail
cd "$(dirname "$0")/.."
DB=${TEST_DB:-projectalpha_test}
OUT=app/test/fixtures
mkdir -p "$OUT"
q() { runuser -u postgres -- psql -X -q -At -d "$DB" -c "set role anon; $1" | tail -n 1; }
q "select get_catalog();" | jq . > "$OUT/catalog.json"
q "select get_vehicle_bundle('renault-clio-5-15dci-100');" | jq . > "$OUT/bundle_clio5_15dci.json"
echo "yazıldı: $OUT/catalog.json $OUT/bundle_clio5_15dci.json"

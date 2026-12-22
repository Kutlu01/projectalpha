#!/bin/bash
# Uygulamaya gömülen araç kataloğunu yerel veritabanından üretir (anon rolüyle). Sunucuya ulaşılamayan ilk
# açılışta kullanılır; release 0 olduğu için sunucudaki katalog her zaman daha yenidir.
# Önce: SEED=0 bash scripts/db_kur.sh && (cd tools/content && dart run bin/icerik.dart yayinla --hedef yerel)
set -euo pipefail
cd "$(dirname "$0")/.."
DB=${TEST_DB:-projectalpha_test}
OUT=app/assets/catalog.json
runuser -u postgres -- psql -X -q -At -d "$DB" -c "set role anon; select get_catalog();" | tail -n 1 |
  jq -c '.release = 0' > "$OUT.tmp"
[ "$(jq '.brands | length' "$OUT.tmp")" -ge 40 ] || { echo "katalog eksik: önce yerele yayınlayın" >&2; rm "$OUT.tmp"; exit 1; }
mv "$OUT.tmp" "$OUT"
echo "yazıldı: $OUT ($(stat -c %s "$OUT") bayt)"

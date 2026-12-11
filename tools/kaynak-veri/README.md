# Açık Kaynak Otomotiv Referans Veritabanı (`tools/kaynak-veri`)

Bu klasör, **Claude Code** ve geliştiricilerin `content/` altındaki YAML içeriklerini (araç ağacı, arıza belirtileri, rehber taslakları) hazırlarken güvenilir açık kaynak verilere tek yerden erişmesi için oluşturulmuştur.

- Veritabanı: `tools/kaynak-veri/otomotiv_kaynak.sqlite` (**harici bağımlılık yok**, yalnızca Python 3 standart kütüphanesi veya `sqlite3` CLI ile okunur).
- Ham kaynak arşivi: `.cache/` altındadır ve `.gitignore` ile repo dışında tutulur; güncellemek için `python3 tools/kaynak-veri/indir_ve_kur.py` çalıştırılabilir.
- Lisans kuralları: [`LISANSLAR.md`](LISANSLAR.md) dosyasına bakın.

---

## Claude Code İçin Hızlı Komutlar (`sorgula.py`)

```bash
# 1. Veritabanı özeti ve Türkiye'de yaygın markaların kayıt sayısı
python3 tools/kaynak-veri/sorgula.py ozet

# 2. Araç / nesil / motor teknik verisi arama (tork, beygir, lastik ölçüsü, yakıt deposu)
python3 tools/kaynak-veri/sorgula.py arac --marka hyundai --model i20 --yil 2021
python3 tools/kaynak-veri/sorgula.py arac --marka volkswagen --model golf --yakit dizel

# 3. Doğrudan content/araclar.yaml uyumlu taslak üretme
python3 tools/kaynak-veri/sorgula.py arac --marka dacia --model duster --yil 2022 --yaml

# 4. OBD-II kodu veya belirti/neden arama
python3 tools/kaynak-veri/sorgula.py obd P0420
python3 tools/kaynak-veri/sorgula.py obd "coolant temperature" --kendin-yap
python3 tools/kaynak-veri/sorgula.py obd P0420 --yaml

# 5. Yağ filtresi eşdeğer parça numarası arama
python3 tools/kaynak-veri/sorgula.py filtre --marka toyota --model corolla --yil 2020
```

---

## SQLite Tablo Şemaları

Doğrudan `sqlite3 tools/kaynak-veri/otomotiv_kaynak.sqlite` ile SQL sorgusu çalıştırmak için:

| Tablo | Kaynak | İçerik |
|---|---|---|
| `arac_motorlari` | `gor3a/vehicle-makes-models` (`v1.0.3`, ODbL-1.0) | 216 marka, nesiller, üretim yılları, `projectalpha_govde`, `projectalpha_yakit`, `projectalpha_sanziman`, `power_hp`, `torque_nm`, `tire_size`, `fuel_capacity_l`, fren/ağırlık/WLTP alanları |
| `obd_kodlari` | `foerbsnavi/OBDex` (CC0-1.0) | SAE J2012 kodları, `projectalpha_kategori`, `projectalpha_zorluk`, `projectalpha_kendin_yap`, `symptoms_json`, `common_causes_json`, `affected_components_json`, `sources_json` |
| `obd_pidleri` | `foerbsnavi/OBDex` (CC0-1.0) | Mode 01 / Mode 09 canlı veri PID tanımları |
| `yag_filtreleri` | `carbonautorepair/oilspec-commons` (CC0-1.0) | Araç/yıl/motor bazlı eşdeğer yağ filtresi numaraları (`wix`, `mobil1`, `kn`, `microgard`) |
| `filtre_setleri` | `carbonautorepair/oilspec-commons` (CC0-1.0) | Paylaşılan `filter_set_id` eşlemeleri |
| `veri_kaynaklari` | — | Kaynak sürümleri, lisansları ve kayıt sayıları |

---

## `content/` Akışıyla Bağlantı Kuralları

1. **Taslak olarak üretin:** `sorgula.py ... --yaml` çıktıları ham taslak verir. `content/araclar.yaml` için yeni düğümlerde `yayinda: false`, `content/belirtiler/*.yaml` için `durum: taslak` korunur.
2. **Yağ / bakım aralığı sayıları:** Açık kaynak veritabanında her aracın resmi yağ viskozitesi (`5W-30 RN17`) ve bakım aralığı (`15.000 km / 12 ay`) yer almaz. Bu alanlar mutlaka üretici kataloğu veya kılavuzla teyit edilip `kaynak:` alanıyla birlikte yazılmalıdır.
3. **Güvenlik sınırı (`tools/content/lib/src/kontrol.dart`):** Fren, ABS, airbag/SRS, yakıt hattı ve yüksek voltaj içeren her öğe `zorluk: 3` ve `kendin_yap: false` kalmalıdır.
4. **Doğrulama:** İçerik eklendikten sonra her zamanki gibi `cd tools/content && dart run bin/icerik.dart kontrol` çalıştırın.

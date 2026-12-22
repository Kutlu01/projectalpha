# Açık Kaynak Otomotiv Referans Veritabanı (`tools/kaynak-veri`)

Bu klasör, **Claude Code** ve geliştiricilerin `content/` altındaki YAML içeriklerini (araç ağacı, arıza belirtileri, rehber taslakları) hazırlarken güvenilir açık kaynak verilere tek yerden erişmesi için oluşturulmuştur.

- Veritabanı: `tools/kaynak-veri/otomotiv_kaynak.sqlite` (**harici bağımlılık yok**, yalnızca Python 3 standart kütüphanesi veya `sqlite3` CLI ile okunur).
- Ham kaynak arşivi: `.cache/` altındadır ve `.gitignore` ile repo dışında tutulur; güncellemek için `python3 tools/kaynak-veri/indir_ve_kur.py` çalıştırılabilir.
- Veritabanı yalnız Türkiye pazarındaki markaları ve 2000 sonrası nesilleri içerir (ABD nesilleri atılır). Var olan dosyayı indirmeden sadeleştirmek için: `python3 tools/kaynak-veri/indir_ve_kur.py --yalniz-sadelestir`. OBD kodları markadan bağımsız olduğu için tamamı korunur.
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

# 6. Türkiye İlk 100 araç kataloğu, Elektrikli araç (EV) ve Tüm Marka/Model Listesi
python3 tools/kaynak-veri/sorgula.py ilk100 --sinif "Hafif Ticari"
python3 tools/kaynak-veri/sorgula.py ev --marka byd
python3 tools/kaynak-veri/sorgula.py modeller --marka mercedes-benz
```

---

## SQLite Tablo Şemaları

Doğrudan `sqlite3 tools/kaynak-veri/otomotiv_kaynak.sqlite` ile SQL sorgusu çalıştırmak için:

| Tablo | Kaynak | İçerik |
|---|---|---|
| `arac_motorlari` | `gor3a/vehicle-makes-models` (`v1.0.3`, ODbL-1.0) | 161 marka, nesiller, üretim yılları, `projectalpha_govde`, `projectalpha_yakit`, `projectalpha_sanziman`, `power_hp`, `torque_nm`, `tire_size`, `fuel_capacity_l`, fren/ağırlık/WLTP alanları |
| `arac_katalogu` | `vehiclesdb/vehiclesdb` (`v2026.12.2`, CC-BY-4.0) | 6.861 binek (`car`) ve hafif ticari (`van`) model, bölgesel eşadlar (`aliases`) ve popülerlik sırası |
| `elektrikli_araclar` | `open-ev-data/open-ev-data-dataset` (`v1.24.0`, CDLA-Permissive-2.0) | 1.189 EV varyantı: batarya kapasitesi (`kWh`), AC/DC şarj gücü (`kW`), soket tipi, WLTP menzil (`km`) |
| `turkiye_ilk100` | `turkiye_katalogu.py` | Türkiye'de en çok satılan/yaygın 100 model, sınıfı ve `gor3a`/`open-ev-data` eşleştirmeleri |
| `marka_model_katalogu` | `kapsamli_katalog.py` | 47 marka ve 891 kanonik model (Mercedes A/B/C/E/S/CLA/EQ, BMW 1–8/X1–X7/i, Audi A1–A8/Q2–Q8 vb.) özeti |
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

## Eski nesiller (`eski_nesiller.py`)

Çok satan modellerin eksik (çoğu eski) nesillerini `content/araclar.yaml` dosyasına ekler. Nesil adları ve yıl
aralıkları betikteki elle seçilmiş `NESILLER` tablosundadır; motorlar `arac_motorlari` tablosundan alınır. Mevcut
kayıtlara dokunmaz ve yeniden çalıştırılabilir.

```bash
python3 tools/kaynak-veri/eski_nesiller.py
cd tools/kaynak-veri && python3 -m unittest tests.test_eski_nesiller
```

Kaynakta bulunmadığı için eksik kalanlar: Caddy 4 (2017-2019) ve Passat B9 (2024 sonrası).

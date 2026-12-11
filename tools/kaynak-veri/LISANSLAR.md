# Açık Kaynak Veri Kümeleri ve Lisans Uyumu

Bu klasördeki `otomotiv_kaynak.sqlite` veritabanı beş açık kaynaklı projeden derlenmiştir. `projectalpha` ticari reklam geliri (AdMob) hedefli bir uygulama olduğu için yalnızca ticari kullanıma açık lisanslı veri kümeleri seçilmiştir.

| Veri Kümesi | Depo | Sürüm / Kaynak | Lisans | Ticari Kullanım | Uygulamada Atıf |
|---|---|---|---|---|---|
| Araç, nesil ve motor teknik verileri | `gor3a/vehicle-makes-models` | `v1.0.3` | **ODbL-1.0** (Veri) / **MIT** (Kod) | Serbest | **Evet (ODbL gereği)** |
| Binek + hafif ticari araç kataloğu ve eşadlar | `vehiclesdb/vehiclesdb` | `v2026.12.2` | **CC-BY-4.0** (Veri) / **MIT** (Kod) | Serbest | **Evet (CC-BY gereği)** |
| Elektrikli araç batarya, şarj ve menzil | `open-ev-data/open-ev-data-dataset` | `v1.24.0` | **CDLA-Permissive-2.0** | Serbest | Önerilir |
| OBD-II arıza kodları, belirtiler, nedenler | `foerbsnavi/OBDex` | `HEAD` | **CC0-1.0** (Veri) / **MIT** (Kod) | Serbest | İsteğe bağlı |
| Yağ filtresi eşdeğer parça numaraları | `carbonautorepair/oilspec-commons` | `HEAD` | **CC0-1.0** (Kamu Malı) | Serbest | İsteğe bağlı |

---

## Uygulamada Gösterilecek Atıf Metni (`ODbL-1.0`)

`gor3a/vehicle-makes-models` üzerinden alınan teknik veriler (motor gücü, tork, lastik ölçüsü, yakıt deposu kapasitesi vb.) son kullanıcıya sunulan `content/araclar.yaml` paketine dahil edildiğinde, uygulamanın **Ayarlar / Hakkında / Veri Kaynakları** ekranında şu telif bildirimi yer almalıdır:

> **Türkçe:** Araç ve motor teknik verilerinin bir bölümü [gor3a/vehicle-makes-models](https://github.com/gor3a/vehicle-makes-models) açık veri kümesinden yararlanılarak hazırlanmıştır ([ODbL-1.0](https://opendatacommons.org/licenses/odbl/1-0/)).
>
> **İngilizce:** Contains vehicle specification data adapted from [gor3a/vehicle-makes-models](https://github.com/gor3a/vehicle-makes-models), licensed under [ODbL-1.0](https://opendatacommons.org/licenses/odbl/1-0/).

## Önemli Sınırlar
1. **Yağ viskozitesi, onay kodu (`RN17`, `RN0720`), yağ litresi ve bakım aralığı (`15.000 km / 12 ay`)** bu veritabanında üretici servis kitabı yerine geçmez. `content/araclar.yaml` dosyasına yazılacak yağ ve bakım aralığı sayıları mutlaka resmi üretici kataloğu/kılavuzu ile doğrulanmalı ve `kaynak:` alanına o doğrulanmış kaynak yazılmalıdır.
2. **Güvenlik sınırı (`kontrol.dart`):** `OBDex` içinde kendin-yap (`diy_possible`) işaretli görünse bile fren, ABS, airbag/SRS, yakıt hattı ve yüksek voltaj sistemleriyle ilgili her içerikte `zorluk: 3` ve `kendin_yap: false` kuralı korunur.

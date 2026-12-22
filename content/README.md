# İçerik

Uygulamadaki bütün içeriğin asıl kaydı bu klasördür. Veritabanı (Supabase), buradaki **onaylı** içeriğin
yansımasıdır. Dosyalar YAML biçimindedir. Alan adları Türkçedir.

## Akış

1. Claude taslağı yazar (`durum: taslak`).
2. `kontrol` çalıştırılır; hatalar düzeltilir.
3. `onizleme` ile okunaklı bir sayfa üretilir ve proje sahibine özel bir bağlantıyla gönderilir.
4. Proje sahibi "onaylandı" der ya da düzeltme notu yazar.
5. Claude `onayla <slug>` çalıştırır ve commit eder. Onayı yalnızca bu komut yazar.
6. `yayinla --hedef yerel` ile denenir (bulut oturumunda), sonra `yayinla --hedef canli` ile yayınlanır. Sürüm
   numarası kendiliğinden artar.

## Komutlar

`tools/content` klasöründen çalıştırılır (önce bir kez `dart pub get`):

```
dart run bin/icerik.dart kontrol
dart run bin/icerik.dart onizleme [--hepsi | <slug>...]
dart run bin/icerik.dart onayla <slug|kod>... [--not "metin"]
dart run bin/icerik.dart yayinla --hedef yerel|canli [--kuru] [--sil]
```

- `kontrol`: bütün dosyaları denetler. Taslaktaki hatalar da gösterilir. Hata varsa 1 ile çıkar.
- `kontrol --yayin`: yalnız yayını engelleyecek hataları gösterir (onaylı öğelerdeki ve ortak dosyalardaki hatalar). Taslaktaki eksikler geçer. CI kontrolü olarak kullanılabilir; hata varsa 1 ile çıkar.
- `onayla`: `durum: onaylandi`, tarih ve içerik özetini (`ozet_hash`) yazar. Onaydan sonra içerik değişirse öğe
  yeniden onay bekler. `durum`, `onay`, `kaynaklar` ve `inceleme_notu` değişikliği onayı bozmaz.
- `yayinla`: yalnızca onaylı öğeleri yazar. Araç ağacı büyükse marka partileri hâlinde ayrı işlemlerle yazılır
  (aşağıdaki "Canlı veritabanı sınırları"na bakın); yayın kaydı ve içerik sürümü son işlemde yazılır. Dosyadan
  kaldırılan öğeleri ancak `--sil` ile siler.
  `--kuru` hiçbir şey yazmadan SQL'i gösterir. Canlı yetki `SUPABASE_ACCESS_TOKEN` ortam değişkeninden okunur (bulut
  oturumunda proxy ekler).

## Canlı veritabanı sınırları

Canlı Supabase projesi en küçük sunucu boyutundadır (NANO). Yayın Management API ile gider
(`POST /v1/projects/{ref}/database/query`). 11 Aralık 2026'da 47 marka / 891 modellik ağaç (7,5 MB SQL) tek işlemde
gönderildi. İstek 2 dakikada kesildi, veritabanı ~10 dakika yanıt vermedi ve uygulama "internet hatası" gösterdi.
Bunun tekrarlanmaması için:

- **İstek boyu:** API tek istekte ~3-4 MB üstünü `413` ile reddeder. `CanliHedef` ~1 MB'ı aşan bir işlemi
  `content_publish_chunk` tablosuna parça parça yükler, sonra tek işlemde uygular. Bu tablo yalnız service_role'e
  açıktır.
- **İstek süresi:** Cloudflare her isteği **~120 saniyede keser** (`524`). Sunucuda işlem sürerken veritabanı
  kilitlenebilir. Bu yüzden araç ağacı ~300 KB'lık marka partilerine bölünür (`yayinPartileri`, `partiSiniri`).
  NANO'da parti başına birkaç saniye sürer; 31 partilik tam yayın ~1 dk 40 sn sürdü.
  - Partiler upsert'tir, yeniden çalıştırılabilir.
  - İçerik sürümü yalnız son işlemde artar. Yarıda kalan bir yayında istemciler eski ağacı kullanmaya devam eder;
    aynı komut yeniden çalıştırılınca yayın tamamlanır.
- **Doğrulama sorgusu:** Yayından sonra her motor ailesinden yalnız bir motorun paketi okunur. Bütün motorlara bakmak
  yerelde bir dakikayı aşıyordu; canlıda 120 sn sınırına takılıp veritabanını kilitlerdi.
- **Kurallar:**
  - Canlıya tek seferde büyük SQL elle (`curl` ile) göndermeyin, `statement_timeout`'u yükseltmeyin. Her zaman
    `yayinla --hedef canli` kullanın.
  - Büyük bir içerik değişikliğinden önce `yayinla --hedef yerel` ile süreyi ölçün. Yerelde ~5 sn'yi aşan tek bir
    işlem varsa canlıya göndermeden önce bölün. NANO, bu bulut makinesinden kat kat yavaştır: tam ağaç yerelde psql ile
    3 sn sürdü, canlıda tek işlemde 2 dakikayı aştı.
  - Yeni bir tablo ya da yavaş bir sorgu eklerseniz `get_catalog` süresini canlıda ölçün. Şu an ~1,5 sn ve
    ~100 KB (gzip). Uygulamanın indirme zaman aşımı 30 sn'dir.
- **Kilitlenirse:**
  - Sağlık durumunu okuyun:
    `GET https://api.supabase.com/v1/projects/{ref}/health?services=db&services=rest`
  - `Connection terminated due to connection timeout` yanıtı sürdükçe yeni sorgu göndermeyin; işlem bitince ya da
    geri alınınca kendiliğinden düzelir. Panelde hata görünmeyebilir.
  - Düzelmezse proje sahibi panelden **Restart project** yapar. Yarım işlem geri alınır, veri kaybolmaz.
  - Ardından `select count(*) from content_publish_chunk` ile kalan parçaları kontrol edin. 1 günden eski parçalar
    sonraki yayında silinir.
- **Şema değişikliği:** yeni migration `supabase/migrations/` altına eklenir ve `bash scripts/test_db.sh` ile denenir.
  Sonra Management API ile canlıya uygulanır ve `supabase_migrations.schema_migrations` tablosuna kaydedilir.
  Canlıya şema değişikliği proje sahibinin onayıyla yapılır.

## Dosyalar

```
araclar.yaml           marka > model > nesil > motor; motor aileleri; motor başına teknik değerler
aletler.yaml           alet adları ve simgeleri
rehberler/<slug>.yaml  bir dosya = bir rehber
isiklar/<kod>.yaml     bir dosya = bir uyarı ışığı
belirtiler/<slug>.yaml bir dosya = bir arıza akışı
```

Dosya adı, içindeki `slug` ya da `kod` ile aynı olmalıdır. Kategoriler sabittir:
`tamir-motor, tamir-yuruyen, tamir-dis-aksam, tamir-ic-aksam, tamir-kozmetik, tamir-uyari-isiklari,
tamir-ariza-tespiti, bakim-motor, bakim-yag, bakim-ic-aksam, bakim-dis-aksam`.

### Ortak alanlar (rehber, ışık, belirti)

- `durum`: `taslak` | `onaylandi`.
- `onay`: `tarih`, isteğe bağlı `not`, `ozet_hash`. Elle yazılmaz; `onayla` yazar.
- `kaynaklar`: liste. Araca özel her sayı için zorunludur. Yayınlanmaz, önizlemede görünür.
- `inceleme_notu`: onaylayana not (ör. "bu değeri kılavuzdan teyit edin"). Yayınlanmaz.

### Rehber

`slug, kategori, baslik, ozet, zorluk (1 risksiz · 2 dikkat · 3 riskli/ustaya bırak), sure_dk, kendin_yap,
guvenlik?`

- `uygulanir`: her öğe tek anahtarlıdır: `hepsi: true`, `marka: renault`, `model: renault/clio`,
  `nesil: renault/clio/clio-5`, `motor_ailesi: K9K` ya da `motor: renault-clio-5-15dci-100`.
- `aletler`: `- Temiz bez` ya da `- ad: İş eldiveni` + `not: isteğe bağlı`. Ad `aletler.yaml`'da olmalıdır.
- `parcalar`: `tur`, `ozellik?`, `miktar?`.
- `adimlar`: `baslik`, `metin`, `uyari?`, `medya?` (medya yükleme henüz yok).

### Işık

`kod, ad, renk (kirmizi|sari|yesil|mavi), onem (1–3), anlami, ne_yapmali, surulebilir, medya?`.
`notlar`: araca özel ek bilgi. Her not bir kapsam (`marka/model/nesil/motor_ailesi/motor`) ve `metin` içerir.

### Belirti (arıza akışı)

`slug, baslik, kategori, akis, ustaya_soyle`.

- `akis`: iç içe soru ağacı. Soru düğümünde `soru` ve `cevaplar` vardır. Kök dışındaki her düğüm, cevabın yazısı
  olan `etiket` ile başlar.
- Yaprak düğümde `kontrol` metni vardır, ayrıca isteğe bağlı `rehber` (slug) ve `ustaya_git: true` bulunabilir.
- Her yaprak ya `ustaya_git: true` olur ya da metninde ustaya yönlendirir.
- `ustaya_soyle`: `etiket` ve `ipucu` listesi.

### Araçlar

`motor_aileleri` (kod, ad, yakit) ve `markalar` > `modeller` > `nesiller` > `motorlar` ağacı.

- Motor teknik değerleri `degerler` altına yazılır. Her değerde `anahtar`, `deger`, `birim?` ve **zorunlu** `kaynak`
  bulunur.
- Ağaçta durum alanı yoktur. Yarım bir aracı yayına sokmamak için o düğüme `yayinda: false` yazılır.
- Motor slug'ı kullanıcıların garajında saklanır. **Yayınlanmış bir motorun slug'ını değiştirmeyin.**

**Bakım aralığı** (`bakim_araligi_km`, `bakim_araligi_ay`) yalnızca üreticinin Türkiye sayfasından ya da belgesinden,
belgenin kapsadığı model ve motorlara yazılır; ticari araç, elektrikli ve LPG'li araç ayrıca doğrulanır. Ay verilmemişse
(Škoda, Hyundai) yalnız km yazılır; uygulama hatırlatıcıda bu araçlar için varsayılan aralığı kullanır. Doğrulanamayan
markalara (Renault, Fiat, Toyota, Opel, Peugeot, Citroën, Nissan, Chery) değer eklenmez. auto-data.net kullanım koşulları
verinin yeniden kullanımını yasakladığı için kaynak değildir.

## Açık Kaynak Referans Veritabanı (`tools/kaynak-veri`)

Yeni araç ağacı (`araclar.yaml`) veya arıza akışı (`belirtiler/*.yaml`) taslağı hazırlarken harici kurulum gerektirmeyen yerel SQLite veritabanından yararlanabilirsiniz:

```bash
python3 tools/kaynak-veri/sorgula.py ozet
python3 tools/kaynak-veri/sorgula.py modeller --marka mercedes-benz
python3 tools/kaynak-veri/sorgula.py ilk100
python3 tools/kaynak-veri/sorgula.py arac --marka hyundai --model i20 --yaml
python3 tools/kaynak-veri/sorgula.py ev --marka tesla --model model-y
python3 tools/kaynak-veri/sorgula.py obd P0420 --yaml
python3 tools/kaynak-veri/sorgula.py filtre --marka toyota --model corolla --yil 2020
```

- Ayrıntılar ve SQLite tablo şeması için [`tools/kaynak-veri/README.md`](../tools/kaynak-veri/README.md), lisans/atıf kuralları için [`tools/kaynak-veri/LISANSLAR.md`](../tools/kaynak-veri/LISANSLAR.md) dosyasına bakın.
- Bu veritabanından alınan tork, lastik ölçüsü ve yakıt deposu değerlerinde `kaynak:` alanı otomatik doldurulur; **motor yağı viskozitesi, onay kodu, yağ miktarı ve bakım aralığı** için mutlaka üretici kılavuzu/kataloğundan doğrulanmış kaynak yazılmalıdır.

## Yazım kuralları (taslak yazan Claude için)

- Her yeni öğe `durum: taslak` ile başlar. `onay` alanı elle yazılmaz.
- **Riskli işlerde ustaya bırak:** fren, airbag, yakıt hattı, yüksek voltaj, aracın altına girme gerektiren işler
  `zorluk: 3` ve `kendin_yap: false` olur. Metin, kullanıcıya ne gözlemleyeceğini ve ustaya ne söyleyeceğini anlatır.
- **Kaynaksız sayı yok:** tork, kapasite, basınç gibi araca özel her sayı için `kaynaklar` doldurulur. Emin
  olunmayan değer yazılmaz; yerine "kılavuzdaki değer" denir ve `inceleme_notu` ile işaretlenir.
- Kısa paragraflar, adım başına tek iş. `**kalın**` yalnızca önemli uyarılarda.
- Marka logosu ya da üretici materyali (kılavuz görselleri, metin kopyası) kullanılmaz.
- Arıza akışında her yol, kullanıcıyı ya güvenli bir kontrolle bitirir ya da ustaya yönlendirir.

## Önizleme teslimi

1. `dart run bin/icerik.dart onizleme` (ya da `--hepsi`, ya da `<slug>...`) çalıştırılır. Çıktı
   `tools/content/.cikti/onizleme.html` dosyasına yazılır; bu klasör git dışındadır.
2. Claude sayfayı claude.ai'da **özel** bir sayfa (artifact) olarak yayınlar ve bağlantıyı proje sahibine verir.
   Sayfa telefonda okunur.
3. Sonraki önizlemeler aynı sayfanın yeni sürümü olarak yayınlanır (artifact `ec0189ca-2392-4dee-b42c-470dcfca13f0`,
   başlık "İçerik önizleme"), böylece bağlantı değişmez.
4. Proje sahibi sohbette "onaylandı" ya da düzeltme notu yazar; onayı dosyaya `onayla` ile Claude işler.

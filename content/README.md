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
- `yayinla`: yalnızca onaylı öğeleri yazar, tek işlemde. Dosyadan kaldırılan öğeleri ancak `--sil` ile siler.
  `--kuru` hiçbir şey yazmadan SQL'i gösterir. Canlı yetki `SUPABASE_ACCESS_TOKEN` ortam değişkeninden okunur (bulut
  oturumunda proxy ekler).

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

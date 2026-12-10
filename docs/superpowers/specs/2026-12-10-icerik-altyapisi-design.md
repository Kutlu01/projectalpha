# İçerik Altyapısı — Tasarım

Tarih: 2026-12-10 · Durum: onay bekliyor

## 1. Amaç ve neden

Uygulama ve sunucu hazır ama içerik neredeyse boş: tek araç, yayında bir rehber, 3 uyarı ışığı ve 1 arıza akışı var.
MVP'de 4 araç (Clio, Megane, Egea, Corolla) için araç başına yaklaşık 12 rehber, ortak uyarı ışıkları ve arıza akışları
gerekiyor.

**Kim ne yapıyor (kullanıcının kararı):**
- Taslakları Claude yazar.
- Proje sahibi okur ve onaylar. Onaylanan içerik uygulamaya yayınlanır.
- Ayrı bir usta onayı akışı yoktur. Son karar proje sahibinin onayıdır. Önizleme sayfaları istenirse bir ustaya da
  gösterilebilecek kadar düzgün olmalıdır.

**Onay nerede yapılır (kullanıcının kararı):**
- Taslaklar okunaklı önizleme sayfaları olarak gelir (seçenek 2).
- Supabase Studio'da tablo doldurma ya da ham dosya okuma yoktur.

**Altyapı yaklaşımı (kullanıcının kararı):**
- A: içerik repoda dosya olarak tutulur; kontrol, önizleme ve yayın tek komutla yapılır.

## 2. Hedefler

1. İçerik (araç ağacı, teknik değerler, aletler, rehberler, uyarı ışıkları, arıza akışları) repoda okunaklı metin
   dosyaları olarak durur. Asıl kayıt bu dosyalardır; veritabanı onaylı içeriğin yansımasıdır.
2. Bir **kontrol** komutu, yayından önce yapısal hataları ve güvenlik kurallarına aykırılıkları yakalar.
3. Bir **önizleme** komutu, onay bekleyen içeriği uygulamanın görünümüne benzer, telefonda okunabilen sayfalar
   halinde üretir. Bu sayfalar proje sahibine bağlantıyla iletilir.
4. Bir **yayın** komutu yalnızca onaylı içeriği Supabase'e aktarır. Bunu tek bir işlemde (transaction) yapar ve
   bir şey değiştiyse içerik sürüm numarasını kendisi artırır.
5. Aynı dosyalardan yerel test veritabanı da kurulabilir. Yayın, canlıya gitmeden önce yerelde denenebilir.

## 3. Hedef olmayanlar

- Web paneli ya da form yok. İleride bir usta doğrudan içerik girecek olursa ayrıca tasarlanır.
- MVP içeriğinin kendisini yazmak bu işin parçası değildir. Bu iş altyapıyı kurar ve mevcut örnek içeriği yeni
  biçime taşır. 4 aracın içeriği bir sonraki iştir.
- Adım animasyonları ve görsellerin üretimi yok. Dosya biçimi medyaya yer bırakır, ama medya yükleme bu işte yok.
- Uygulamada (Flutter) değişiklik yok. Uygulamanın okuduğu JSON sözleşmesi aynı kalır.

## 4. Kaçınılacaklar (çalışsa bile başarısızlık sayılır)

- **Onaysız içeriğin yayına çıkması.** Taslak hiçbir yoldan canlı veritabanına girmez.
- **Sessiz silme.** Dosyadan kaldırılan bir içerik canlıdan kendiliğinden silinmez. Yayın komutu silinecekleri
  listeler ve ancak açıkça istenirse siler.
- **Yarım yayın.** Yayın ya tamamen olur ya hiç olmaz.
- **Kaynaksız araca özel sayı.** Yağ kapasitesi, tork, basınç gibi değerler kaynak belirtilmeden yayına çıkmaz.
- **Sürüm artırmanın unutulması.** Bu yüzden telefonlar yeni içeriği görmez. Artırma otomatiktir.
- **Gizli anahtarların repoya ya da uygulamaya girmesi.** Yayın, ortam değişkenindeki ya da bulut ortamının ağ
  sırrındaki yetkiyle yapılır.

## 5. Kısıtlar

- **Veritabanı şeması ve uygulama sözleşmesi:**
  - Mevcut tablolar kullanılır (migration 1–6).
  - Bu işte şema değişikliği gerekirse yeni bir migration olarak eklenir; mevcut pgTAP testleri geçmeye devam eder.
  - `get_vehicle_bundle` / `get_catalog` JSON'unun biçimi değişmez.
- **Yayın sınırları:**
  - Durum sütunu yalnızca `guide` tablosunda var (`draft|review|published`).
  - Uyarı ışıkları, belirtiler ve araç ağacında durum yok; bunlar yalnızca onaylandıklarında veritabanına girer.
  - Bu nedenle kural: **veritabanına yalnızca onaylı içerik gider.** Rehberler `published` olarak yazılır.
- **Kimlikler ve bağlar:**
  - Kimlikler slug/kod üzerinden eşleşir. Veritabanı kimlikleri (bigint) dosyalarda geçmez.
  - Yayın, slug'a göre ekler ya da günceller.
  - Araç motoru slug'ları kullanıcıların garajında saklandığı için değiştirilmez. Değişirse uygulama
    "içerik artık mevcut değil" akışına düşer.
- **Çalıştığı yerler:**
  - Bulut oturumu: Linux; Dart (Flutter SDK), Python 3 ve PostgreSQL 16 var.
  - Kullanıcının Windows bilgisayarı: Flutter kurulunca Dart da gelir.
  - Komutlar her ikisinde de çalışmalıdır.
- **Canlı veritabanına erişim:**
  - Supabase Management API `POST /v1/projects/{ref}/database/query` uç noktası, `sbp_` erişim tokenıyla kullanılır.
  - Bulut ortamında bu token ağ sırrı olarak tanımlıdır; proxy, başlığı kendisi ekler.
  - Yerelde token `SUPABASE_ACCESS_TOKEN` ortam değişkeninden okunur.
- **Dil:** İçerik metinleri Türkçedir. Dosyadaki alan adları da Türkçedir; okuyan kişi proje sahibidir.

## 6. Yaklaşımlar

| | Yaklaşım | Artısı | Eksisi |
|---|---|---|---|
| **A (seçildi)** | İçerik repoda dosya; kontrol, önizleme ve yayın komutları | Geçmiş ve fark görülür, geri alınabilir; hata yayından önce yakalanır; veritabanı dosyalardan yeniden kurulur; bir rehberi birden çok araca bağlamak kolay | Bir araç ve dosya biçimi yazılması gerekir |
| B | Taslaklar doğrudan Supabase'de `draft` | Daha az parça | Geçmiş yok; toplu düzeltme ve geri alma zor; hata veritabanına girdikten sonra yakalanır |
| C | Paylaşılan belgelerde taslak, sonra elle aktarım | Belgede yorum rahat | İçerik iki yerde; aktarımda hata riski |

A'nın seçilme nedeni: 4 araç × ~12 rehber, ışıklar ve akışlar için en hızlı ilerleyen ve en az hata çıkaran yol bu.
Taslakları Claude'un yazması da dosya tabanlı çalışmayı doğal kılıyor.

## 7. Tasarım

### 7.1 Akış

```
Claude taslak yazar (content/ altında dosya, durum: taslak)
  → kontrol: yapı ve güvenlik kuralları
  → önizleme: okunaklı sayfa(lar) → proje sahibine bağlantı
  → proje sahibi: "onaylandı" ya da düzeltme notu
  → Claude dosyada durum: onaylandi yapar (ve onay tarihini yazar), commit
  → yayın: önce yerel test DB'de dene, sonra canlıya; sürüm numarası artar
```

### 7.2 Dosya düzeni ve biçimi

Biçim: YAML (okunaklı, yorum yazılabilir, çok satırlı metin rahat). Önerilen düzen:

```
content/
  araclar.yaml          # marka > model > nesil > motor; motor aileleri; motor başına teknik değerler
  aletler.yaml          # alet adları ve simgeleri
  rehberler/<slug>.yaml # bir dosya = bir rehber
  isiklar/<kod>.yaml    # bir dosya = bir uyarı ışığı (+ araca özel notlar)
  belirtiler/<slug>.yaml# bir dosya = bir arıza akışı (soru ağacı + ustaya söylenecekler)
```

Kategoriler migration 6'da sabit olduğundan dosyada tanımlanmaz. Dosyalar kategoriye slug'la (`bakim-yag`)
başvurur.

Ortak alanlar (rehber, ışık, belirti dosyalarının hepsinde):
- `durum`: `taslak` | `onaylandi`
- `onay`: onaylandıysa tarih, isteğe bağlı not ve **içerik özeti** (`ozet_hash`). Özet, öğenin içerik alanlarından
  hesaplanır. Onaydan sonra içerik değişirse özet tutmaz ve öğe yeniden onaylanana kadar onaysız sayılır (bkz. 7.8).
- `kaynaklar`: liste. Araca özel sayılar için zorunludur. Önizlemede gösterilir, veritabanına yazılmaz.
- `inceleme_notu`: isteğe bağlı. Claude'un onaylayana notu, örneğin "bu değeri kılavuzdan teyit edin". Önizlemede
  öne çıkar, veritabanına yazılmaz.

Rehber dosyası örneği (taslak; alan adları uygulayıcı tarafından netleştirilebilir):

```yaml
slug: motor-yagi-seviye-kontrolu
durum: onaylandi
onay: 2026-12-09
kategori: bakim-yag
baslik: Motor yağı seviye kontrolü
ozet: Yağ çubuğuyla motor yağı seviyesini doğru şekilde ölçün.
zorluk: 1            # 1 risksiz · 2 dikkat · 3 riskli / ustaya bırak
sure_dk: 10
kendin_yap: true
guvenlik: |
  Motor sıcakken egzoz ve motor parçaları yakabilir. ...
uygulanir:           # en az bir kapsam
  - motor_ailesi: K9K
  # - hepsi: true | marka: renault | model: renault/clio | nesil: renault/clio/clio-5 | motor: renault-clio-5-15dci-100
aletler:
  - Temiz bez
  - ad: İş eldiveni
    not: isteğe bağlı
parcalar:
  - tur: Motor yağı
    ozellik: Kılavuzdaki viskozite
    miktar: gerekirse
adimlar:
  - baslik: Aracı hazırlayın
    metin: |
      Aracı **düz bir zemine** park edin ...
    uyari: null
    medya: null       # ileride: lottie/svg/photo yolu
kaynaklar: []
```

Işık dosyası:
- Alanlar: `kod`, `ad`, `renk` (`kirmizi|sari|yesil|mavi`), `onem` (1–3), `anlami`, `ne_yapmali`,
  `surulebilir`.
- `notlar`: liste. Her notun kapsamı (`marka/model/nesil/motor_ailesi/motor`) ve metni vardır.

Belirti dosyası:
- `slug`, `baslik`, `kategori`.
- `akis`: iç içe soru ağacı. Her düğümde ya `soru` ve `cevaplar` (her cevap bir alt düğüm, `etiket` ile) bulunur, ya da
  bir yaprak: `kontrol` metni, isteğe bağlı `rehber` (slug) ve `ustaya_git: true/false`.
- `ustaya_soyle`: `etiket` ve `ipucu` listesi.
- Dosyada ağaç iç içe yazılır, numara kullanılmaz. Yayın sırasında `diag_node` satırlarına açılır.

Araçlar dosyası:
- `motor_aileleri`: kod, ad, yakıt.
- `markalar` > `modeller` > `nesiller`: slug, ad, yıllar, gövde tipleri.
- `motorlar`: slug, görünen ad, güç, şanzıman, aile.
- `degerler`: motor başına teknik değerler; her değer `deger`, `birim` ve zorunlu `kaynak` içerir. `spec` tablosuna
  yazılır, `kaynak` alanı `source_note` sütununa gider.
- Araç ağacının `durum` alanı yoktur; ağaçta bulunan her şey yayınlanır. Yarım bir aracı yayına sokmamak için
  `yayinda: false` bayrağı bulunur (marka, model, nesil ya da motor düzeyinde).

### 7.3 Kontrol kuralları (en az)

Hata (yayını engeller):
- Şemaya uymayan alan, eksik zorunlu alan, yanlış tür, izin verilmeyen değer.
- Tekrarlanan slug ya da kod.
- Var olmayan kategoriye, alete, rehbere, motora, aileye ya da nesle başvuru.
- Adımı olmayan rehber. `uygulanir` alanı boş olan rehber.
- `zorluk: 3` ile `kendin_yap: true` birlikte kullanılamaz.
- Arıza akışında:
  - Cevabı olmayan soru ya da sorusu olan yaprak.
  - Ne `ustaya_git` ne de metninde ustaya yönlendirme olan yaprak. Bu, mevcut pgTAP kuralının dosya karşılığıdır.
- Onaylı içerik, onaysız bir rehbere başvuramaz. Örneğin onaylı bir akış, taslak bir rehberi açamaz.
- Kaynağı olmayan teknik değer (`degerler`).

Uyarı (yayını engellemez, önizlemede gösterilir):
- `zorluk: 1–2` bir rehberin metninde riskli konu sözcükleri geçiyor: fren, airbag, yakıt hattı, yüksek voltaj,
  kriko altına girme vb.
- Rehber metninde, kaynak listesi boşken sayı ve birim kalıbı (Nm, bar, psi, litre) geçiyor.
- Kırmızı (`kirmizi`) bir ışık için `surulebilir: true`.

### 7.3.1 Onayı içeriğe bağlama *(uygulayıcı kararı, kaçınılacaklar #1'den)*

- Onay, `onay.ozet_hash` alanıyla onaylanan içeriğin tam haline bağlanır.
- Özete girmeyen alanlar: `durum`, `onay`, `inceleme_notu`, `kaynaklar` ve yorumlar. Bunlar değişince onay bozulmaz.
- Onaylı bir dosyada içerik değişirse (yazım düzeltmesi, toplu yeniden adlandırma dahil) yayın komutu öğeyi
  onaysız sayar ve "yeniden onay gerekiyor" diye raporlar. Kontrol komutu da bunu hata olarak gösterir.
- Onayı dosyaya işlemek için ayrı bir alt komut vardır (`onayla <slug>...`). Bu komut durumu, tarihi ve özeti birlikte
  yazar. Elle `durum: onaylandi` yazıp özet eklemezsen öğe onaysız sayılır.

### 7.4 Önizleme

- Komut, onay bekleyen (ya da seçilen) içerikten tek bir HTML sayfası üretir. Görünüm, uygulamanın açık ve ferah
  temasına benzer: risk rozeti, güvenlik kutusu, adım kartları, ışık şeridi, arıza ağacı.
- **İçerik:**
  - Arıza ağacı, tıklanarak gezilen bir akış yerine okunması kolay tüm dallar açık bir ağaç olarak gösterilir.
  - Kontrol uyarıları, `inceleme_notu` ve kaynaklar her öğenin başında öne çıkar.
  - Her öğenin hangi araçlara uygulandığı açık adlarla yazılır, örneğin "Renault Clio 5 · 1.5 dCi (K9K)".
  - Onaylı ve taslak öğe karışık gösterilirse durum rozeti görünür.
- **Teslim:** Sayfa, proje sahibine özel bir bağlantıyla iletilir (claude.ai'da özel paylaşımlı sayfa). Böylece
  telefondan açılabilir. Aynı dosya repoya konmaz; üretilen çıktı git dışında tutulur.
- **Onay:** Proje sahibi sohbette "onaylandı" ya da düzeltme notu yazar. Sayfa yorumları destekleniyorsa yorum da
  olabilir. Onayı dosyaya Claude işler.

### 7.5 Yayın

- Yalnızca `durum: onaylandi` olan rehber, ışık ve belirtiler ile `yayinda: false` olmayan araç ağacı yayınlanır.
- Dosyalardan tek bir SQL işlemi üretilir. Sırası: araç ağacı ve aileler → aletler → rehberler (ve alt tabloları) →
  ışıklar ve notları → belirtiler (düğümler ve ustaya söylenecekler) → sürüm kaydı.
- **Eşleştirme ve güncelleme:**
  - Eşleştirme slug ya da kod iledir.
  - Rehberin alt satırları (adımlar, aletler, parçalar, uygulanırlık) ile belirtinin düğümleri ve maddeleri,
    o öğe için silinip yeniden yazılır.
  - Rehber içeriği değiştiyse `version` artar.
- **Onaysız hale gelen ya da hiç onaylanmamış öğeler** *(uygulayıcı kararı)*:
  - Canlıda yayında olan bir rehber düzeltme için `taslak`'a döndüyse ya da onayı bozulduysa yayın ona dokunmaz.
    Eski onaylı hali, yenisi onaylanana kadar canlıda kalır. Komut bunu "onay bekleyen değişiklik" olarak raporlar.
  - Canlıda `draft` ya da `review` durumunda duran satırlara dokunulmaz; yalnızca raporlanır (ör. bugünkü
    `motor-yagi-degisimi`).
  - Acil durumda bir öğeyi canlıdan kaldırmak için silme seçeneği kullanılır.
  - Araç `durum` alanı olarak hiçbir zaman `published` dışında bir değer yazmaz.
- **Silme:**
  - Canlıda olup dosyalarda (ya da onaylı kümede) olmayan rehber, ışık ve belirtiler silinmez; yalnızca "silinecekler"
    listesi olarak raporlanır.
  - Silme ancak açık bir seçenekle (ör. `--sil`) yapılır.
  - Araç ağacından silme bu işin kapsamında değildir; yalnızca raporlanır.
- **Değişiklik tespiti ve sürüm artırma** *(uygulayıcı kararı)*:
  - Uygulamanın gördüğü JSON, `diag_node` satır kimliklerini içerir. Satırlar yeniden yazılınca kimlikler değişir.
    Bu yüzden karşılaştırma veritabanı JSON'u üzerinden değil, **öğe başına dosya içerik özeti** üzerinden yapılır.
  - Yeni bir migration, yalnızca `service_role`'ün erişebildiği bir `content_sync` tablosu ekler. Sütunları: öğe türü,
    slug/kod, özet ve yayın zamanı. Bu tablo anon ve authenticated rollerine açılmaz, JSON sözleşmesine de girmez.
  - Yayın yalnızca özeti değişen ya da yeni olan öğeleri yazar. Bir belirtinin düğümleri yalnızca o belirti
    değiştiyse yeniden yazılır; böylece değişmeyen akışların kimlikleri sabit kalır.
  - Araç ağacı ve aletler de aynı şekilde özetlenir.
  - En az bir öğe eklendiyse, değiştiyse ya da silindiyse yeni bir `content_release` kaydı eklenir. Hiçbiri yoksa
    sürüm artmaz.
  - İlk yayında `content_sync` boştur. Bu durumda öğe canlıda zaten aynı içerikle duruyorsa (veritabanından okunup
    karşılaştırılarak) yazılmaz ve yalnızca özeti kaydedilir. Böylece 7.6'daki "ilk yayın değişiklik yapmaz" şartı
    sağlanır.
- **Hedefler:**
  - `yerel`: yerel PostgreSQL test veritabanına (`scripts/test_db.sh` ile kurulan şemaya) uygular. Yalnızca SQL
    üretip ekrana ya da dosyaya yazma seçeneği de vardır (kuru çalıştırma).
  - `canli`: Management API ile Supabase'e uygular. Proje kimliği (`piagwjkicetmveipjvhx`) gizli değildir; araç
    ayarında tutulur ve ortam değişkeniyle değiştirilebilir.
  - Yerel deneme bir **tavsiyedir, zorunlu ön adım değildir** *(uygulayıcı kararı)*. Yerel hedef PostgreSQL ister
    ve bulut oturumunda çalışır. Windows'ta yerel PostgreSQL beklenmez. Canlı yayın zaten tek işlemde ve kuru
    çalıştırma her yerde kullanılabilir.
- **Doğrulama:** Yayından sonra komut, aynı bağlantı üzerinden SQL içinde `set local role anon` ile
  `get_vehicle_bundle` çağırır. En az bir motor için yayınlanan rehber sayısını ve sürüm numarasını raporlar. Ayrıca
  publishable anahtar ya da `*.supabase.co` erişimi gerekmez.

### 7.6 Mevcut örnek içerik

- `supabase/seed.sql`'deki örnek içerik yeni biçimdeki dosyalara taşınır.
  - Bu içerik: Clio 5 ağacı, K9K, 2 alet, 2 rehber (biri taslak), 3 ışık, 1 belirti.
  - Bu içerik onaylanmış usta içeriği değildir. Yalnızca onaylı rehber ve ışıklar (bugün canlıda yayında olanlar)
    `onaylandi` olarak taşınır; taslak rehber `taslak` kalır.
- pgTAP testleri seed'e dayanıyor (ör. "1 yayında rehber", "3 ışık"). Seed ya dosyalardan üretilir ya da testler için
  olduğu gibi kalır. **Karar uygulayıcıya bırakılır**, şu şartla: testler geçmeye devam eder ve iki kaynak arasında
  sessiz bir fark oluşmaz.
- İlk canlı yayın, canlı veritabanını değiştirmemeli: aynı içerik, aynı sonuç ve sürüm artışı yok. Bu, aracın doğru
  çalıştığının ilk kanıtıdır.

### 7.7 Komutlar ve kullanım

Tek bir komut satırı aracı, dört alt komut:
- `kontrol`
- `onizleme [--hepsi | <slug>...]`
- `onayla <slug>...` (durum, tarih ve içerik özetini yazar)
- `yayinla --hedef yerel|canli [--kuru] [--sil]`

Kullanımı anlatan kısa bir `content/README.md` bulunur. Bu belge, Claude'un yeni bir oturumda taslak yazarken
izleyeceği yazım kurallarını da içerir:
- Riskli işlerde "ustaya bırak".
- Kaynaksız sayı yok.
- Kısa paragraflar, `**kalın**` yalnızca önemli uyarılarda.
- Marka logosu ya da üretici materyali kullanılmaz.

## 8. Uygulayıcıya bırakılanlar

- Aracın dili. Öneri: Dart, çünkü Flutter ile her iki bilgisayarda hazır gelir ve `yaml` paketiyle okunur. Python da
  olabilir; ancak Windows'ta ayrıca Python kurulumu gerekir.
- Aracın repodaki yeri: `tools/content/` gibi ayrı bir Dart paketi.
- YAML alan adlarının son hali, dosya şeması tanımı (ör. JSON Schema) ve hata mesajlarının biçimi. Hata mesajları
  Türkçe olmalı, dosya ve satır göstermeli.
- SQL üretim ayrıntıları (ör. `insert ... on conflict`, geçici tablolar) ve değişiklik tespit yöntemi.
- Önizleme HTML'inin tasarım ayrıntıları; uygulamanın renk ve risk eşlemesine sadık kalmak şartıyla.
- seed.sql'in dosyalardan üretilip üretilmeyeceği (7.6'daki şartla).
- Testler: kontrol kuralları için birim testleri, yayın için yerel veritabanında uçtan uca test (dosyalar → yerel
  yayın → anon `get_vehicle_bundle` beklenen JSON'u verir; ikinci yayın sürüm artırmaz; taslak içerik veritabanında
  yoktur).

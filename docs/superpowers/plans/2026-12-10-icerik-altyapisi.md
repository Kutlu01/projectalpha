# İçerik Altyapısı Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** İçeriği (araç ağacı, aletler, rehberler, ışıklar, arıza akışları) repoda YAML olarak tutan ve `kontrol`, `onizleme`, `onayla`, `yayinla` komutlarıyla doğrulayıp, önizleyip, onaylayıp Supabase'e tek işlemde yayınlayan bir Dart komut satırı aracı.

**Architecture:** `tools/content/` ayrı bir Dart paketidir (Flutter'a bağlı değil). YAML dosyaları satır bilgisiyle modellere yüklenir, kurallarla denetlenir. Yayın, dosyalardan ve veritabanından aynı biçimde "projeksiyon" (öğe başına JSON) üretir. Hangi öğenin yazılacağına `content_sync` tablosundaki özetle (yoksa projeksiyon karşılaştırmasıyla) karar verir. Ardından tek bir SQL işlemi üretip yerel psql'e ya da Supabase Management API'ye gönderir.

**Tech Stack:** Dart 3.14 (Flutter SDK içindeki), paketler `yaml`, `yaml_edit`, `crypto`, `args`, `http`, `test`. PostgreSQL 16 ve pgTAP (yerel). Supabase Management API.

**Spec:** `docs/superpowers/specs/2026-12-10-icerik-altyapisi-design.md`

## Global Constraints

- Uygulamanın okuduğu JSON (`get_vehicle_bundle`, `get_catalog`) biçimi değişmez. Flutter koduna dokunulmaz.
- Şema değişikliği yalnızca yeni migration ile yapılır: `supabase/migrations/20261209000007_content_sync.sql`. Mevcut pgTAP testleri (`bash scripts/test_db.sh`) geçmeye devam eder.
- Veritabanına yalnızca onaylı içerik gider. Rehber `status` sütununa `published` dışında bir değer yazılmaz.
- Eşleştirme slug/kod iledir; dosyalarda bigint kimlik geçmez. Motor slug'ları değiştirilmez.
- Kategoriler dosyada tanımlanmaz. Geçerli slug'lar migration 6'daki 11 slug'dur.
- Yayın tek işlemdir: ya hepsi ya hiçbiri. Silme yalnızca `--sil` ile yapılır. Araç ağacından hiçbir zaman silinmez, yalnızca raporlanır.
- Gizli anahtar repoya girmez. Canlı yetki `SUPABASE_ACCESS_TOKEN` ortam değişkeninden okunur. Değişken yoksa `Bearer proxy` gönderilir; bulutta başlığı proxy kendisi ekler. Proje kimliği varsayılanı `piagwjkicetmveipjvhx`, `SUPABASE_PROJECT_REF` ile değiştirilebilir.
- Hata mesajları Türkçedir ve `dosya:satır: HATA|UYARI: mesaj` biçimindedir. Dosya yolu repo köküne göredir.
- Araç hem Linux bulut oturumunda hem Windows'ta çalışır. Yalnız yerel hedef ve `db` etiketli testler PostgreSQL ister (Windows'ta `dart test -x db`).
- Dart komutlarından önce `source /etc/profile.d/projectalpha.sh` çalıştırılır. Komutlar `tools/content/` içinden çalıştırılır: `dart run bin/icerik.dart <alt komut>`. Araç repo kökünü, içinde `content/` ve `supabase/` olan ilk üst dizini arayarak bulur.
- Çıkış kodları: 0 başarılı · 1 kontrol hatası var · 2 kullanım hatası · 3 yayın/bağlantı hatası.

## Review Focus

1. **Metinde tırnak ve özel karakter** (`'`, `$$`, `\`, Türkçe harfler). Yayın SQL'i bozulmamalı; metin veritabanına aynen girmeli. Test: Task 6 `ozel karakterler aynen yayinlanir`.
2. **Bozuk ya da yanlış türde YAML** (sözdizimi hatası, boş dosya, liste yerine metin, `zorluk: "iki"`, `durum: onaylı`). Yığın izi değil, Türkçe hata ve satır numarası verilmeli. Test: Task 1 `bozuk yaml satirli hata verir`, `yanlis tur satirli hata verir`.
3. **Windows satır sonları (CRLF) ve UTF-8 BOM.** Aynı içerik farklı satır sonuyla farklı özet vermemeli; yoksa Windows'ta düzenlenen her dosya "yeniden onay gerekiyor" olur. Test: Task 3 `crlf ve bom ozeti degistirmez`.
4. **`onayla` dosyayı bozmamalı.** Yorumlar ve diğer alanlar korunmalı. Kontrol hatası olan öğe onaylanmamalı. Test: Task 3 `onayla yorumlari korur`, `hatali oge onaylanmaz`.
5. **Canlı bağlantı hatası** (token yok/geçersiz → 401, API 400 SQL hatası, ağ kesintisi). Anlaşılır Türkçe mesaj ve çıkış kodu 3 verilmeli; yarım yayın olmamalı. Test: Task 8 `401 anlasilir hata verir`, `sql hatasi yayini durdurur`.

---

## Dosya yapısı

```
tools/content/
  pubspec.yaml, analysis_options.yaml, dart_test.yaml (tag: db)
  bin/icerik.dart            # args ile alt komutlar, çıkış kodları
  lib/src/kok.dart           # repo kökünü bulma
  lib/src/bulgu.dart         # Bulgu, Seviye
  lib/src/model.dart         # içerik modelleri
  lib/src/yukle.dart         # YAML → model, şema hataları
  lib/src/kontrol.dart       # çapraz kurallar
  lib/src/ozet.dart          # kanonik JSON + sha256, onay geçerliliği
  lib/src/onayla.dart        # yaml_edit ile onay yazma
  lib/src/projeksiyon.dart   # dosya projeksiyonu + DB projeksiyon SQL'i
  lib/src/hedef.dart         # Hedef, YerelHedef, CanliHedef
  lib/src/yayin.dart         # planla, yayinSql, yayinla, doğrulama
  lib/src/onizleme.dart      # tek dosya HTML
  test/...                   # her lib dosyasına bir test; test/ornekler/ altında küçük içerik dizinleri
content/
  README.md, araclar.yaml, aletler.yaml, rehberler/*.yaml, isiklar/*.yaml, belirtiler/*.yaml
scripts/db_kur.sh            # test_db.sh'ten ayrılan kurulum (SEED=0 ile seed'siz)
supabase/migrations/20261209000007_content_sync.sql
supabase/tests/007_content_sync.test.sql
```

## YAML biçimi (bütün görevler için sabit)

- **Ortak (rehber/ışık/belirti):**
  - `durum: taslak|onaylandi` zorunlu.
  - `onay: {tarih: 'YYYY-AA-GG', not?: metin, ozet_hash: hex}`.
  - `kaynaklar: [metin]` isteğe bağlı, varsayılanı `[]`.
  - `inceleme_notu: metin` isteğe bağlı.
- **Rehber:**
  - Alanlar: `slug, kategori, baslik, ozet, zorluk (1|2|3), sure_dk (>0), kendin_yap (bool), guvenlik?`.
  - `uygulanir`: tek anahtarlı eşlemlerden oluşan liste. Anahtarlar: `hepsi: true | marka: renault | model: renault/clio | nesil: renault/clio/clio-5 | motor_ailesi: K9K | motor: <motor-slug>`.
  - `aletler`: her öğe ya metin (`Temiz bez`) ya da `{ad, not?}`.
  - `parcalar`: `[{tur, ozellik?, miktar?}]`.
  - `adimlar`: `[{baslik, metin, uyari?, medya?}]`. `step_no` sıradan gelir (1'den başlar).
- **Işık:**
  - Alanlar: `kod, ad, renk (kirmizi|sari|yesil|mavi), onem (1–3), anlami, ne_yapmali, surulebilir (bool), medya?`.
  - `notlar`: `[{<kapsam anahtarı>: ref, metin}]`. `hepsi` kapsamı burada geçersizdir.
- **Belirti:**
  - Alanlar: `slug, baslik, kategori, akis, ustaya_soyle: [{etiket, ipucu?}]`.
  - `akis` düğümü `{etiket?, soru?, cevaplar?, kontrol?, rehber?, ustaya_git?}` biçimindedir. Kök düğümde `etiket` yoktur; diğer her düğümde zorunludur.
  - Soru düğümünde `soru` ve boş olmayan `cevaplar` bulunur. Yaprakta `kontrol` bulunur, `rehber` ve `ustaya_git` isteğe bağlıdır (`ustaya_git` varsayılanı false).
  - `sort` değeri, düğümün `cevaplar` içindeki sırasıdır (0'dan başlar). Kökün `sort` değeri 0'dır.
- **araclar.yaml:**
  - `motor_aileleri: [{kod, ad, yakit}]`.
  - `markalar: [{slug, ad, sira?, yayinda?, modeller: [{slug, ad, sira?, yayinda?, nesiller: [...]}]}]`.
  - Nesil: `{slug, ad, yil_baslangic, yil_bitis?, govde: [metin], yayinda?, motorlar: [...]}`.
  - Motor: `{slug, ad, aile, guc_hp?, sanziman?, yayinda?, degerler?: [{anahtar, deger, birim?, kaynak}]}`.
  - `sira` varsayılanı 0, `yayinda` varsayılanı true. `yayinda: false` olan düğüm, altındakilerle birlikte yayınlanmaz.
- **aletler.yaml:** `aletler: [{ad, simge?}]`.
- **Dosya adları:** Dosya adı slug ya da kodla aynı olmalıdır (`rehberler/<slug>.yaml`). Uymazsa hata verilir.

## Projeksiyon (Task 6–7 sözleşmesi)

Öğe anahtarları ve her birinin JSON biçimi aşağıdadır. Bu biçim hem dosyadan hem veritabanından aynı şekilde üretilir. Sıralar kesindir.
- **`arac_agaci/hepsi`:**
  - `{aileler: [{kod, ad, yakit}] (kod sırasıyla), markalar: [{slug, ad, sira, modeller: [{slug, ad, sira, nesiller: [{slug, ad, yil_baslangic, yil_bitis, govde, motorlar: [{slug, ad, aile, guc_hp, sanziman, degerler: [{anahtar, deger, birim, kaynak}] (anahtar sırasıyla)}] (slug sırasıyla)}] (slug sırasıyla)}] (slug sırasıyla)}] (slug sırasıyla)}`.
  - Yalnızca yayında olan düğümler girer.
  - Veritabanında olup dosyada olmayan araç düğümleri karşılaştırmaya girmez. Projeksiyonun veritabanı tarafı yalnızca dosyadaki slug'ları okur; fazlalar ayrıca raporlanır.
- **`aletler/hepsi`:** `[{ad, simge}]`, ad sırasıyla.
- **`rehber/<slug>`:**
  - `{kategori, baslik, ozet, zorluk, sure_dk, kendin_yap, guvenlik, adimlar: [{no, baslik, metin, uyari, medya}], aletler: [{ad, not}] (ad sırasıyla), parcalar: [{tur, ozellik, miktar}] (dosya sırası / id sırası), uygulanir: [{kapsam, ref}] (kapsam, ref sırasıyla)}`.
  - `kapsam` veritabanı adıdır (`all, brand, model, generation, engine_family, engine`). `ref` için `all` → null; `model` → `marka/model`; `generation` → `marka/model/nesil`.
  - Yayında olmayan araç düğümlerine giden kapsamlar projeksiyona girmez.
- **`isik/<kod>`:** `{ad, renk, onem, anlami, ne_yapmali, surulebilir, medya, notlar: [{kapsam, ref, metin}] (dosya sırası / id sırası)}`.
- **`belirti/<slug>`:**
  - `{baslik, kategori, akis: <düğüm>, ustaya_soyle: [{etiket, ipucu}]}`.
  - Düğüm biçimi: `{etiket, soru, kontrol, rehber, ustaya_git, cevaplar: [düğüm]}`.
- Eksik isteğe bağlı alanlar `null`, boş listeler `[]` olarak yazılır.
- Özet: `projeksiyonOzeti(json)` = anahtarları sıralı kanonik JSON'un sha256 hex'i.

---

### Task 1: Paket iskeleti, modeller ve yükleme

**Files:**
- Create: `tools/content/{pubspec.yaml,analysis_options.yaml,dart_test.yaml}`, `tools/content/bin/icerik.dart`, `tools/content/lib/src/{kok,bulgu,model,yukle}.dart`
- Test: `tools/content/test/yukle_test.dart`, `tools/content/test/ornekler/gecerli/**` (bir araç, bir alet, bir rehber, bir ışık, bir belirti)
- Modify: `.gitignore` (`tools/content/.dart_tool/`, `tools/content/.cikti/`)

**Interfaces:**
- Produces:
  - `enum Seviye { hata, uyari }`
  - `class Bulgu { Seviye seviye; String dosya; int? satir; String mesaj; }`. `toString()` → `content/rehberler/x.yaml:12: HATA: mesaj` (satır yoksa `:12` kısmı düşer).
  - `String repoKoku([String? baslangic])`. Bulunamazsa `StateError('repo kökü bulunamadı')`.
  - Modeller (`model.dart`). Her içerik nesnesinde `String dosya` ve `YamlMap dugum` bulunur.
    - `enum Durum { taslak, onaylandi }`
    - `Onay(String tarih, String? not, String? ozetHash)`
    - `enum KapsamTuru { hepsi, marka, model, nesil, motorAilesi, motor }`. `String get dbAdi` değeri `all|brand|model|generation|engine_family|engine` olur.
    - `Kapsam(KapsamTuru tur, String? ref, int satir)`
    - `abstract class OnayliOge { String get tur; String get anahtar; Durum durum; Onay? onay; List<String> kaynaklar; String? incelemeNotu; String dosya; YamlMap dugum; }`. `tur` değeri `rehber|isik|belirti` olur.
    - `Rehber implements OnayliOge`: `slug, kategori, baslik, ozet, int zorluk, int sureDk, bool kendinYap, String? guvenlik, List<Kapsam> uygulanir, List<AletRef(ad, not)> aletler, List<Parca(tur, ozellik, miktar)> parcalar, List<Adim(baslik, metin, uyari, medya, satir)> adimlar`.
    - `Isik implements OnayliOge`: `kod, ad, renk, int onem, anlami, neYapmali, bool surulebilir, String? medya, List<IsikNotu(Kapsam kapsam, String metin)> notlar`.
    - `Belirti implements OnayliOge`: `slug, baslik, kategori, Dugum akis, List<UstayaSoyle(etiket, ipucu)> ustayaSoyle`.
    - `Dugum(String? etiket, String? soru, List<Dugum> cevaplar, String? kontrol, String? rehber, bool ustayaGit, int satir)`
    - `Araclar(List<MotorAilesi(kod, ad, yakit)> aileler, List<Marka> markalar)`. Ağaç: `Marka(slug, ad, sira, yayinda, modeller)` > `AracModeli(slug, ad, sira, yayinda, nesiller)` > `Nesil(slug, ad, yilBaslangic, yilBitis, govde, yayinda, motorlar)` > `Motor(slug, ad, aile, gucHp, sanziman, yayinda, degerler)` > `Deger(anahtar, deger, birim, kaynak, satir)`. Her düğümde `satir` bulunur.
    - `Alet(ad, simge)`
    - `IcerikDeposu(String kok, Araclar araclar, List<Alet> aletler, List<Rehber> rehberler, List<Isik> isiklar, List<Belirti> belirtiler)`
  - `({IcerikDeposu depo, List<Bulgu> bulgular}) yukle(String repoKoku)`. `content/` altını okur. Şema hatası olan öğe depoya eklenmez, hatası `bulgular`'a yazılır; diğer dosyalar yüklenmeye devam eder.
  - `bin/icerik.dart`: `kontrol` alt komutu. Bu görevde yalnızca yükleme bulgularını basar. Son satır `N hata, M uyarı` olur. Hata varsa çıkış kodu 1'dir.

- [ ] **Step 1: Write the failing tests** (`yukle_test.dart`). Her test bir geçici dizine `content/` yazar ya da `test/ornekler/gecerli`'yi kullanır.
  - `gecerli ornek hatasiz yuklenir`:
    - `bulgular` boş.
    - `depo.rehberler.single.adimlar.length == 2`.
    - `depo.belirtiler.single.akis.cevaplar.length == 2`.
    - `uygulanir.single.tur == KapsamTuru.motorAilesi`.
  - `bozuk yaml satirli hata verir`: `baslik: [kapanmamis` içeren dosya için tek bulgu. Seviye `hata`, `satir` dolu, mesajda `YAML okunamadı` geçer.
  - `yanlis tur satirli hata verir`:
    - `zorluk: iki` için mesajda `zorluk` ve `1, 2 ya da 3` geçer ve satır alanın satırıdır.
    - `durum: onaylı` için mesajda `taslak ya da onaylandi` geçer.
    - Boş dosya için `dosya boş` mesajı verilir.
  - `eksik zorunlu alan`: `baslik` olmayan rehber için `zorunlu alan eksik: baslik`.
  - `dosya adi slug ile ayni olmali`: `rehberler/a.yaml` içinde `slug: b` için mesajda `dosya adı` geçer.
  - `bilinmeyen alan hata verir`: `basilk:` için `bilinmeyen alan: basilk`.
  - `kapsam ayristirilir`: `- model: renault/clio` → `KapsamTuru.model` ve ref `renault/clio`. `- hepsi: true` → ref `null`. `- renk: x` için `bilinmeyen kapsam`.
- [ ] **Step 2:** `cd tools/content && dart pub get && dart test test/yukle_test.dart`. Expected: derleme hatasıyla FAIL.
- [ ] **Step 3:** `kok.dart`, `bulgu.dart`, `model.dart`, `yukle.dart` ve `bin/icerik.dart` (`args` paketi) yazılır.
  - `dart pub add yaml yaml_edit crypto args http` ve `dart pub add dev:test` çalıştırılır.
  - `loadYamlNode` kullanılır; satır `node.span.start.line + 1`'dir. `YamlException` yakalanıp Bulgu'ya çevrilir.
  - `dart_test.yaml`: `tags: {db: {}}`.
- [ ] **Step 4:** `dart test test/yukle_test.dart && dart analyze`. Expected: tüm testler PASS, `No issues found!`.
- [ ] **Step 5: Commit** `feat(icerik): Dart araç iskeleti, içerik modelleri ve YAML yükleme`

### Task 2: Kontrol kuralları

**Files:**
- Create: `tools/content/lib/src/kontrol.dart`
- Test: `tools/content/test/kontrol_test.dart`
- Modify: `bin/icerik.dart` (`kontrol` = yükleme bulguları + `kontrolEt`)

**Interfaces:**
- Consumes: Task 1 modelleri, `Bulgu`.
- Produces:
  - `const kategoriler = {'tamir-motor','tamir-yuruyen','tamir-dis-aksam','tamir-ic-aksam','tamir-kozmetik','tamir-uyari-isiklari','tamir-ariza-tespiti','bakim-motor','bakim-yag','bakim-ic-aksam','bakim-dis-aksam'};`
  - `List<Bulgu> kontrolEt(IcerikDeposu depo)`. Task 3 buna onay geçerliliğini ekler.
  - `bool aracDugumuVar(Araclar a, Kapsam k)` ve `bool aracDugumuYayinda(Araclar a, Kapsam k)`. Task 6 ve 9 bunları kullanır.

- [ ] **Step 1: Write the failing tests.** Her kural için bir test yazılır. Testler bellekte kurulan geçerli bir depoyu tek noktada bozar. Her biri beklenen seviyeyi ve mesaj parçasını doğrular:
  - Hata `tekrarlanan slug`: iki rehber aynı slug'a sahip. Hata `tekrarlanan kod`: iki ışık aynı koda sahip. Aynı adlı iki alet, iki motor slug'ı ya da iki aile kodu da aynı hatayı verir.
  - Hata `bilinmeyen kategori: bakim-yok`.
  - Hata `bilinmeyen alet: Tork anahtarı`: rehber `aletler.yaml`'da olmayan aleti kullanıyor.
  - Hata `bilinmeyen araç: renault/megane`: `uygulanir` ve ışık notlarında da geçerlidir. Bilinmeyen aile ve motor da aynı hatayı verir.
  - Hata `bilinmeyen aile: H5H`: motorun `aile` alanı tanımsız.
  - Hata `rehberin adımı yok` ve `uygulanir boş`.
  - Hata `zorluk 3 olan rehber kendin_yap: true olamaz`.
  - Hata `soru var ama cevap yok`. Hata `cevap var ama soru yok`. Hata `düğüm hem soru hem kontrol içeriyor`. Hata `yaprakta kontrol metni yok`.
  - Hata `yaprak ustaya yönlendirmiyor`: yaprakta `ustaya_git` false ve `kontrol` içinde `ustaya` geçmiyor (büyük-küçük harf duyarsız). `ustaya_git: true` ya da metinde "Ustaya gösterin" geçerse bulgu çıkmaz.
  - Hata `kök dışındaki düğümde etiket zorunlu`.
  - Hata `bilinmeyen rehber: x`: belirti yaprağında.
  - Hata `onaylı içerik taslak rehbere başvuruyor: x`: onaylı belirti, `durum: taslak` olan rehbere bağlanıyor. Task 3 bu kuralı "onayı geçerli olmayan rehber" olarak genişletir.
  - Hata `teknik değerin kaynağı yok`: `kaynak` boş ya da yok.
  - Hata `ışık notunda hepsi kapsamı kullanılamaz`.
  - Uyarı `riskli konu`:
    - Kelimeler: `fren`, `airbag`, `hava yastığı`, `yakıt hattı`, `yüksek voltaj`, `kriko`. Zorluğu 1–2 olan rehberin başlık, güvenlik, adım ve uyarı metinlerinde aranır. Eşleşme büyük-küçük harf duyarsızdır; Türkçe `İ→i` ve `I→ı` dönüşümü yapılır.
    - `el freni` bulgu vermez.
    - Testler: zorluk 2 rehberde `fren balatası` uyarı verir; seed metnindeki `el frenini çekin` vermez.
  - Uyarı `kaynaksız sayı`: rehber metninde `\d+([.,]\d+)?\s*(Nm|bar|psi|litre)\b` geçiyor ve `kaynaklar` boş. `25 Nm` uyarı verir; kaynak eklenince vermez.
  - Uyarı `kırmızı ışık için surulebilir: true`.
  - Uyarı `medya henüz yayınlanamaz`: dolu `medya` alanı. Medya yükleme kapsam dışıdır; yayın, `media` tablosunda olmayan yolda hata verir (Task 7).
  - `gecerli ornek bulgusuz`: Task 1 örneği için boş liste döner.
- [ ] **Step 2:** `dart test test/kontrol_test.dart`. Expected: FAIL (`kontrolEt` tanımsız).
- [ ] **Step 3:** `kontrolEt(IcerikDeposu depo) -> List<Bulgu>` `kontrol.dart`'ta yazılır. Bulgu satırı, ilgili alanın ya da düğümün satırıdır.
- [ ] **Step 4:** `dart test && dart analyze`. Expected: PASS, `No issues found!`.
- [ ] **Step 5: Commit** `feat(icerik): kontrol kuralları (çapraz başvuru, güvenlik, arıza ağacı)`

### Task 3: İçerik özeti ve `onayla`

**Files:**
- Create: `tools/content/lib/src/ozet.dart`, `tools/content/lib/src/onayla.dart`
- Test: `tools/content/test/ozet_test.dart`, `tools/content/test/onayla_test.dart`
- Modify: `kontrol.dart`, `bin/icerik.dart` (`onayla <anahtar>...`)

**Interfaces:**
- Consumes: `yukle`, `kontrolEt`, `OnayliOge`.
- Produces:
  - `String kanonikJson(Object? deger)`: eşlem anahtarları özyinelemeli sıralanır, `jsonEncode` uygulanır.
  - `String icerikOzeti(YamlMap dugum)`: sha256 hex'in ilk 16 karakteri. Özete girmeyen üst düzey alanlar: `durum, onay, inceleme_notu, kaynaklar`.
  - `extension OnayDurumu on OnayliOge { bool get onayli; }`. Değer `durum == onaylandi && onay?.ozetHash == icerikOzeti(dugum)` olur.
  - `kontrolEt` şu hatayı ekler: `onaylı ama içerik onaydan sonra değişmiş; yeniden onay gerekiyor` (durum onaylandi, özet tutmuyor ya da yok). Task 2'deki "taslak rehbere başvuru" kuralı `!hedef.onayli` olur ve mesajı `onaylı içerik onaysız rehbere başvuruyor: x` şeklini alır.
  - `List<String> onayla(String repoKoku, List<String> anahtarlar, {required String tarih, String? not})`:
    - Anahtar `slug` ya da ışık `kod` olur.
    - Değiştirilen dosya yollarını döner.
    - Bilinmeyen anahtar için `ArgumentError('bilinmeyen öğe: x')` atar.
    - Öğenin dosyasında kontrol hatası varsa (uyarılar engellemez) `StateError('x: önce kontrol hatalarını düzeltin')` atar ve hiçbir dosya yazılmaz.
    - CLI tarihi `DateTime.now()`'dan `YYYY-AA-GG` olarak verir.

- [ ] **Step 1: Write the failing tests.**
  - `ozet yorumdan ve sira farkindan etkilenmez`: alan sırası değişmiş, yorum eklenmiş iki YAML aynı özeti verir.
  - `ozet haric alanlardan etkilenmez`: `kaynaklar`, `inceleme_notu`, `durum`, `onay` değişince özet değişmez.
  - `icerik degisince ozet degisir`: bir adım metninde tek harf değişir.
  - `crlf ve bom ozeti degistirmez`: aynı metnin `\r\n` ve BOM'lu hâli LF hâliyle aynı özeti verir. Yükleyici BOM'u atmalıdır.
  - `ozet tutmayan onay hatadir`: onaylı rehberde metin onaydan sonra değişirse `kontrolEt` sonucunda `yeniden onay gerekiyor` görülür.
  - `onayla yorumlari korur`: yorumlu bir taslak dosyada `onayla` çalışır. Ardından:
    - Dosyada `durum: onaylandi` bulunur.
    - `onay.tarih == '2026-12-10'`.
    - `ozet_hash`, `icerikOzeti` ile aynıdır.
    - Bütün yorum satırları hâlâ dosyadadır.
    - Yeniden yükleme `onayli == true` verir.
  - `hatali oge onaylanmaz`: adımı olmayan rehber için `StateError` atılır ve dosya baytı baytına aynı kalır.
  - `bilinmeyen anahtar`: `ArgumentError`.
- [ ] **Step 2:** `dart test test/ozet_test.dart test/onayla_test.dart`. Expected: FAIL.
- [ ] **Step 3:** `ozet.dart` ve `onayla.dart` yazılır. `onayla` için `YamlEditor.update(['durum'], ...)` ve `update(['onay'], {...})` kullanılır. Yazılan dosya UTF-8 ve LF'dir.
- [ ] **Step 4:** `dart test && dart analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(icerik): içerik özeti ve onayla komutu`

### Task 4: Mevcut örnek içeriği dosyalara taşı ve yazım kurallarını belgele

**Files:**
- Create:
  - `content/araclar.yaml`, `content/aletler.yaml`
  - `content/rehberler/motor-yagi-seviye-kontrolu.yaml`, `content/rehberler/motor-yagi-degisimi.yaml`
  - `content/isiklar/{yag-basinci,motor-ariza,lastik-basinci}.yaml`
  - `content/belirtiler/yag-uyari-isigi-yandi.yaml`
  - `content/README.md`
- Modify: `supabase/seed.sql` (yalnızca baştaki yorum)

**Interfaces:**
- Consumes: `yukle`, `kontrolEt`, `onayla`.
- Produces: Task 6–9'un uçtan uca testlerinde kullanılan gerçek içerik.

- [ ] **Step 1:** Dosyalar `supabase/seed.sql`'den birebir aktarılır. Metinler aynen kalır; seed'deki `''` kaçışları dosyada tek `'` olur.
  - Araç ağacında Renault (sira 1) > Clio (sira 1) > Clio 5 (2019, `govde: [hatchback]`) > `renault-clio-5-15dci-100` bulunur: `ad: 1.5 dCi 100 hp`, `aile: K9K`, `guc_hp: 100`, `sanziman: manuel`. `degerler` yoktur.
  - Aletler: `Temiz bez/cloth`, `İş eldiveni/glove`.
  - Rehberlerin ikisinin de `uygulanir` değeri `- motor_ailesi: K9K` olur.
    - Seviye kontrolü rehberi `onaylandi` olur. Aletleri notsuzdur, parçası yoktur.
    - Değişim rehberi `taslak` kalır: `zorluk: 3`, `sure_dk: 60`, `kendin_yap: false`, `ozet: Taslak — içerik hazırlanıyor.`. Adımı olmadığı için ona `inceleme_notu: Adımlar henüz yazılmadı.` eklenir. Taslak olduğu için kontrol hatası yayını engellemez; `kontrol` komutu bunu hata olarak gösterir ve bu beklenen durumdur.
  - 3 ışık ve belirti `onaylandi` olur.
  - Belirti ağacı: kök soru, `Evet` yaprağı (`ustaya_git: true`) ve `Hayır, kısa süre yanıp söndü` yaprağı (`rehber: motor-yagi-seviye-kontrolu`). İkinci yaprağın metninde "ustaya" geçer. 3 ustaya-söyle maddesi vardır.
- [ ] **Step 2:** Onaylanacak öğeler için `onayla` çalıştırılır. Onay notu `seed.sql'den taşındı` olur:
  `dart run bin/icerik.dart onayla motor-yagi-seviye-kontrolu yag-basinci motor-ariza lastik-basinci yag-uyari-isigi-yandi --not "seed.sql'den taşındı"`.
  Expected: 5 dosya yolu basılır.
- [ ] **Step 3:** `dart run bin/icerik.dart kontrol`. Expected:
  - Tam olarak 1 hata vardır: `content/rehberler/motor-yagi-degisimi.yaml: ... rehberin adımı yok`.
  - Uyarı yoktur (0 uyarı):
    - Seviye kontrolü metnindeki `el frenini` riskli sayılmaz.
    - `yag-basinci` kırmızıdır ama `surulebilir: false` olduğu için uyarı vermez.
    - Değişim rehberi zorluk 3 olduğundan riskli kelime kuralına girmez.
  - Çıkış kodu 1'dir. Fazladan bulgu çıkarsa sebebi incelenir.
  - **Karar:** `kontrol`, taslak öğelerin hatalarını da gösterir ve bu yüzden 1 ile çıkar. Yayın ise yalnızca onaylı öğelerdeki hatalarda durur (Task 7).
- [ ] **Step 4:** `content/README.md` yazılır:
  - Komutlar (4 alt komut, `tools/content` içinden), akış (7.1) ve YAML biçimi özeti (bu plandaki "YAML biçimi" bölümü).
  - Yazım kuralları: riskli işlerde "ustaya bırak" (zorluk 3 + `kendin_yap: false`); kaynaksız sayı yok; kısa paragraflar; `**kalın**` yalnızca önemli uyarılarda; marka logosu ya da üretici materyali yok.
  - Taslağı yazan Claude için not: her öğe `durum: taslak` ile başlar, onayı yalnızca `onayla` yazar.
  - `seed.sql` başına `-- İçeriğin asıl kaynağı content/ dosyalarıdır; bu dosya test veritabanı içindir. Fark, tools/content testi "seedli DB'ye ilk yayın hiçbir şey yazmaz" ile yakalanır.` yorumu eklenir.
- [ ] **Step 5: Commit** `feat(icerik): örnek içerik YAML dosyalarına taşındı, yazım kuralları`

### Task 5: `content_sync` tablosu ve test veritabanı kurulumu

**Files:**
- Create:
  - `supabase/migrations/20261209000007_content_sync.sql`
  - `supabase/tests/007_content_sync.test.sql`
  - `scripts/db_kur.sh`
- Modify: `scripts/test_db.sh` (kurulumu `db_kur.sh`'e devreder)

**Interfaces:**
- Produces:
  - Tablo `public.content_sync(tur text not null check (tur in ('arac_agaci','aletler','rehber','isik','belirti')), anahtar text not null, ozet text not null, yayinlandi timestamptz not null default now(), primary key (tur, anahtar))`.
  - RLS açıktır ve politika yoktur. `revoke all on public.content_sync from anon, authenticated; grant all on public.content_sync to service_role;`.
  - `TEST_DB=<ad> SEED=0|1 bash scripts/db_kur.sh`: temiz veritabanı kurar (bootstrap + migration'lar + `SEED=1` ise seed). `SEED` varsayılanı 1'dir; çıktı vermez.

- [ ] **Step 1: Write the failing test** `007_content_sync.test.sql` (`plan(4)`):
  - `has_table('public','content_sync')`.
  - `ok((select relrowsecurity from pg_class where oid='public.content_sync'::regclass), 'RLS açık')`.
  - `set local role anon`, ardından `throws_ok('select * from content_sync','42501')`.
  - `reset role`, ardından `ok(not has_table_privilege('authenticated','public.content_sync','SELECT'))`.
- [ ] **Step 2:** `bash scripts/test_db.sh`. Expected: `007` FAIL, diğerleri PASS.
- [ ] **Step 3:** Migration yazılır. `test_db.sh` ikiye bölünür: kurulum `db_kur.sh`'e taşınır, `test_db.sh` = `db_kur.sh` + `pg_prove`.
- [ ] **Step 4:** `bash scripts/test_db.sh`. Expected: `All tests successful.` Ayrıca `TEST_DB=x SEED=0 bash scripts/db_kur.sh && runuser -u postgres -- psql -At -d x -c 'select count(*) from guide'` → `0`.
- [ ] **Step 5: Commit** `feat(db): content_sync tablosu (yalnız service_role), db_kur.sh`

### Task 6: Projeksiyonlar ve hedefler

**Files:**
- Create: `tools/content/lib/src/projeksiyon.dart`, `tools/content/lib/src/hedef.dart`
- Test: `tools/content/test/projeksiyon_test.dart`, `tools/content/test/yardimci/db.dart`

**Interfaces:**
- Consumes: modeller, `onayli`, `aracDugumuYayinda`, `kanonikJson`, `scripts/db_kur.sh`.
- Produces:
  - `Map<String, Object?> dosyaProjeksiyonu(IcerikDeposu depo)`:
    - Anahtar `"tur/anahtar"` biçimindedir; biçim yukarıdaki Projeksiyon bölümündedir.
    - Yalnızca `onayli` rehber, ışık ve belirtileri içerir; `arac_agaci/hepsi` ve `aletler/hepsi` her zaman vardır.
  - `String projeksiyonOzeti(Object? json)`: `kanonikJson`'un tam sha256 hex'i.
  - `String dbDurumSql(IcerikDeposu depo)`: tek satır, tek `jsonb` döndüren SELECT. Döndürdüğü nesne:
    - `ogeler`: dosyadaki her anahtarın veritabanı projeksiyonu. Satır yoksa `null` olur. Rehberde veritabanı durumu ne olursa olsun okunur.
    - `rehber_durumlari`: `{slug: status}`. Veritabanındaki bütün rehberler girer.
    - `isiklar`, `belirtiler`: veritabanındaki bütün kod ve slug listeleri.
    - `arac_fazla`: veritabanında olup dosyada olmayan marka, model, nesil, motor slug'ları ve aile kodları.
    - `sync`: `{"tur/anahtar": ozet}`.
    - `release`: `get_content_release()` değeri.
  - `abstract class Hedef { String get ad; Future<Object?> jsonSorgu(String sql); Future<void> uygula(String sql); }`.
    - `jsonSorgu`, tek sütunlu ve tek satırlı sonucun JSON çözülmüş hâlini döner.
    - Hata durumunda `HedefHatasi(String mesaj)` atılır.
  - `YerelHedef({String db = 'projectalpha_test'})`:
    - `psql -X -q -At -v ON_ERROR_STOP=1 -d <db>` çalıştırılır; SQL stdin'den verilir.
    - Kök kullanıcıyken `runuser -u postgres -- psql ...` kullanılır. psql bulunamazsa `HedefHatasi('yerel hedef için PostgreSQL (psql) gerekli')`.
    - `jsonSorgu` son boş olmayan çıktı satırını çözer.
  - Test yardımcısı `Future<YerelHedef> testDb(String ad, {bool seed = true})` (`test/yardimci/db.dart`): `db_kur.sh`'i çalıştırır.

- [ ] **Step 1: Write the failing tests** (`@Tags(['db'])` olanlar veritabanı kullanır):
  - `dosya projeksiyonu yalniz onaylilari icerir`: gerçek `content/` için anahtarlar `{arac_agaci/hepsi, aletler/hepsi, rehber/motor-yagi-seviye-kontrolu, isik/yag-basinci, isik/motor-ariza, isik/lastik-basinci, belirti/yag-uyari-isigi-yandi}` olur.
  - `yayinda olmayan arac projeksiyona girmez`: `yayinda: false` olan bir nesil, `arac_agaci` projeksiyonunda görünmez. O nesle giden `uygulanir` kapsamı rehber projeksiyonunda yer almaz.
  - `[db] seedli veritabani dosyalarla ayni`: seedli test DB için `dbDurumSql`'ün `ogeler` değeri, `dosyaProjeksiyonu` sonucuna her anahtar için `kanonikJson` düzeyinde eşittir. Fark varsa test anahtarı ve iki JSON'u basar. Bu test, seed ile dosyalar arasında sessiz fark oluşmasını önler.
  - `[db] dbDurum taslak rehberi ve fazlalari raporlar`: `rehber_durumlari['motor-yagi-degisimi'] == 'draft'`. `sync` boş, `release == 1` olur.
  - `[db] yerel hedef sql hatasini HedefHatasi olarak atar`: `select 1/0` için `HedefHatasi`; mesajda `division by zero` geçer.
- [ ] **Step 2:** `dart test test/projeksiyon_test.dart`. Expected: FAIL.
- [ ] **Step 3:** `projeksiyon.dart` ve `hedef.dart` yazılır.
  - Veritabanı projeksiyonu SQL'de `jsonb_build_object` ve `jsonb_agg ... order by` ile kurulur. Anahtar adları ve sıralar Projeksiyon bölümüyle birebir aynıdır.
  - Belirti ağacı özyinelemeli bir SQL fonksiyonu olmadan kurulamaz. Bu yüzden `ogeler` içinde belirtinin düğümleri düz liste olarak döner: `{id, parent_id, sort, question, answer_label, check_text, result_guide, escalate}`. Ağaç Dart tarafında projeksiyon biçimine çevrilir: `soru = question`, `etiket = answer_label`, `kontrol = check_text`, `ustaya_git = escalate`. Çeviren fonksiyon `Object? dbProjeksiyonunuDuzenle(Map dbDurum)`'dur; `dbDurum['ogeler']` üzerinde çalışır ve bu görevde tanımlanır.
- [ ] **Step 4:** `dart test && dart analyze`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(icerik): dosya/veritabanı projeksiyonları ve yerel hedef`

### Task 7: Yayın (yerel ve kuru)

**Files:**
- Create: `tools/content/lib/src/yayin.dart`
- Test: `tools/content/test/yayin_test.dart` (`@Tags(['db'])`; plan testleri hariç)
- Modify: `bin/icerik.dart` (`yayinla --hedef yerel|canli [--kuru] [--sil] [--db ad]`; `canli` Task 8'de bağlanır)

**Interfaces:**
- Consumes: `yukle`, `kontrolEt`, `dosyaProjeksiyonu`, `projeksiyonOzeti`, `dbDurumSql`, `dbProjeksiyonunuDuzenle`, `Hedef`.
- Produces:
  - `class YayinPlani`:
    - `List<String> yazilacak`, `eslesen` (yazılmaz, yalnız özeti kaydedilir), `silinecek`, `onayBekleyen`, `canlidaTaslak`, `aracFazla`, `int release`, `bool sil`.
    - `bool get degisiklikVar => yazilacak.isNotEmpty || (sil && silinecek.isNotEmpty)`.
  - `YayinPlani planla(IcerikDeposu depo, Map<String, Object?> dbDurum, {bool sil = false})`. Her dosya anahtarı için:
    - `sync` kaydı varsa: özet eşitse atlanır, değilse `yazilacak`.
    - `sync` kaydı yoksa: veritabanı projeksiyonu dosyayla eşitse `eslesen`, değilse `yazilacak`. Rehberde DB durumu `published` değilse eşit sayılmaz.
    - Dosyada olup onayı geçerli olmayan ve veritabanında bulunan rehber/ışık/belirti `onayBekleyen` olur.
    - Veritabanında olup dosyada hiç olmayan yayındaki rehber, ışık ve belirtiler `silinecek` olur.
    - DB'de `draft` ya da `review` olan rehberler `canlidaTaslak` olur ve onlara dokunulmaz.
  - `String yayinSql(IcerikDeposu depo, YayinPlani plan)`:
    - `begin;` … `commit;` arasında üretilir.
    - İlk ifade bir korumadır: `do $$ begin if get_content_release() <> <plan.release> then raise exception 'yayın sırasında içerik değişti'; end if; end $$;`.
    - Sıra: araç ağacı → aletler → rehberler → ışıklar → belirtiler → `--sil` silmeleri → `content_sync` upsert/silme → `degisiklikVar` ise `insert into content_release(note) values ('İçerik yayını: <n> öğe yazıldı, <m> öğe silindi')`.
  - `class YayinSonucu { YayinPlani plan; String sql; Map<String, Object?>? dogrulama; }`
  - `Future<YayinSonucu> yayinla(Hedef hedef, IcerikDeposu depo, {bool kuru = false, bool sil = false})`:
    - Onaylı öğelerde kontrol hatası varsa `HedefHatasi` atar ve hiçbir şey göndermez.
    - `kuru` ise SQL üretir, göndermez ve doğrulama yapmaz.
    - Değişiklik yoksa ve `eslesen` de boşsa SQL göndermez.
  - `String dogrulamaSql`: `begin; set local role anon; select jsonb_build_object('release', get_content_release(), 'motorlar', (select jsonb_object_agg(slug, jsonb_array_length(get_vehicle_bundle(slug)->'guides')) from engine)); rollback;`. Task 8 canlı için biçimi gerekirse uyarlar.
  - CLI çıktısı:
    - Her listenin başlığı ve öğeleri basılır: `Yazılacak`, `Zaten aynı (yalnız özet kaydedildi)`, `Onay bekleyen değişiklik (canlıdaki eski hâli duruyor)`, `Canlıda taslak (dokunulmadı)`, `Silinecek (--sil ile silinir)`, `Araç ağacında dosyada olmayan (silinmez)`.
    - Sonra `release: <eski> → <yeni>` ve doğrulama satırı `renault-clio-5-15dci-100: 1 rehber` basılır.
    - `--kuru` ile SQL de stdout'a yazılır.
- **SQL kuralları:**
  - **Metin değişmezleri:** Her değişmez `'` → `''` ile kaçırılır ve `E''` kullanılmaz (`standard_conforming_strings` açık). `$$` içinde metin kullanılmaz.
  - **Rehber:**
    - `insert ... on conflict (slug) do update set ..., status = 'published', version = guide.version + 1`.
    - Ardından o rehberin `guide_step`, `guide_tool`, `guide_part`, `guide_applicability` satırları silinip yeniden yazılır.
  - **Aletler:** `insert ... on conflict (name) do update set icon`.
  - **Araç ağacı:**
    - Aile `code`, marka `slug`, model `(brand_id, slug)`, nesil `(model_id, slug)`, motor `slug` üzerinden upsert edilir.
    - Dosyadaki her motor için `spec` satırları silinip yeniden yazılır. Değerin `kaynak` alanı `source_note` sütununa gider.
  - **Işık:** `iso_code` ile upsert edilir, ardından `warning_light_variant` satırları yeniden yazılır.
  - **Belirti:**
    - `slug` ile upsert edilir. `diag_node` ve `handover_item` satırları silinip yeniden yazılır.
    - Düğümler ebeveynden önce eklenir. Yol önerisi: tek bir `do $$ declare ... $$` bloğu ya da `insert ... returning id` zinciri kuran veri değiştiren CTE.
    - `result_guide_id`, slug üzerinden alt sorguyla bulunur.
  - **Medya:** `medya` yolu `media.path` ile eşleşmezse `raise exception 'medya bulunamadı: <yol>'`.
  - **Kapsam kimlikleri:** Yol üzerinden alt sorguyla bulunur (ör. `generation`: `brand.slug`, `model.slug` ve `generation.slug` üzerinden join).

- [ ] **Step 1: Write the failing tests.**
  - Plan testleri (DB'siz, sahte `dbDurum` ile):
    - `sync esitse atlanir`.
    - `sync yoksa ve db esitse eslesen`.
    - `onayi bozulan rehber onayBekleyen olur ve yazilmaz`.
    - `dosyada olmayan yayindaki rehber silinecek, --sil olmadan silinmez`.
    - `canlidaki taslak dokunulmaz`.
  - DB testleri (`[db]`):
    - `bos veritabanina yayin uygulama paketini uretir`:
      - Seed'siz DB'ye yayın yapılır.
      - `set role anon` ile alınan `get_vehicle_bundle('renault-clio-5-15dci-100')` ve `get_catalog()`, `app/test/fixtures/bundle_clio5_15dci.json` ve `catalog.json` ile eşittir. Karşılaştırmadan önce iki taraftan `symptoms[].nodes[].id` ve `parent_id` atılır; düğümler `(ebeveynin sort yolu, sort)` ile eşlenir.
      - `release == 1`.
    - `taslak icerik veritabanina girmez`: aynı DB'de `select count(*) from guide where slug='motor-yagi-degisimi'` → 0.
    - `ikinci yayin hicbir sey yazmaz`: aynı DB'de tekrar yayın yapılır. `plan.yazilacak` boş, release hâlâ 1.
    - `seedli veritabanina ilk yayin hicbir sey yazmaz`:
      - `plan.yazilacak` boş, `plan.eslesen.length == 7`.
      - Release 1 kalır.
      - `content_sync` satır sayısı 7 olur.
      - `canlidaTaslak == ['motor-yagi-degisimi']`.
      - Rehber `version` değeri değişmez.
    - `degisen rehber yalniz kendini yazar`:
      - Seedli DB'de bir ilk yayın yapılır. Ardından geçici kopya `content/` içinde rehber metni değiştirilip yeniden onaylanır ve yayınlanır.
      - `plan.yazilacak == ['rehber/motor-yagi-seviye-kontrolu']`.
      - Rehber `version` değeri 1 artar, release 2 olur.
      - Belirtinin `diag_node` id'leri öncekiyle aynı kalır.
    - `ozel karakterler aynen yayinlanir`: adım metni `Yağ'ı "MIN" çizgisine $$ \ kadar — İıŞşĞğ` olan onaylı bir rehber, anon bundle'da aynen görünür.
    - `sil secenegi`: dosyadan kaldırılan onaylı ışık için `--sil` olmadan veritabanında kalır ve `silinecek` listesinde görünür. `--sil` ile silinir, `content_sync` satırı da silinir, release artar.
    - `hata olursa hicbir sey yazilmaz`:
      - Onaylı bir rehberde adım `medya: yok/olan.svg` olur ve aynı yayında bir ışık metni de değişir.
      - Yayın `HedefHatasi` atar; mesajda `medya bulunamadı` geçer.
      - Işık metni ve release eski hâlinde kalır.
    - `kuru calistirma veritabanini degistirmez`: `kuru: true` ile `sql` `begin;` ile başlar ve `commit;` ile biter. Release ve `content_sync` değişmez.
    - `dogrulama anon ile rehber sayisini verir`: seed'siz yayından sonra `dogrulama!['motorlar']['renault-clio-5-15dci-100'] == 1`.
    - `onayli ogede hata varsa yayin baslamaz`: onaylı ama hatalı öğe için `HedefHatasi`; DB'ye sorgu gönderilmez (sayaçlı sahte Hedef).
- [ ] **Step 2:** `dart test test/yayin_test.dart`. Expected: FAIL.
- [ ] **Step 3:** `yayin.dart` ve CLI bağlantısı yazılır. Uçtan uca testler geçici bir repo kopyası (`content/` + `scripts/` + `supabase/` sembolik bağlantı ya da kopya) üzerinde çalışır; gerçek `content/` dosyaları değiştirilmez.
- [ ] **Step 4:** `dart test && dart analyze && bash scripts/test_db.sh`. Expected: PASS, `No issues found!`, `All tests successful.`
- [ ] **Step 5:** Komut satırı denenir: `bash scripts/db_kur.sh && dart run bin/icerik.dart yayinla --hedef yerel`. Expected: `Zaten aynı` altında 7 öğe, `Canlıda taslak` altında `motor-yagi-degisimi`, `release: 1 → 1`, doğrulama `renault-clio-5-15dci-100: 1 rehber`.
- [ ] **Step 6: Commit** `feat(icerik): yayın planı, tek işlemde SQL ve yerel hedef`

### Task 8: Canlı hedef ve ilk canlı yayın

**Files:**
- Modify: `tools/content/lib/src/hedef.dart` (`CanliHedef`), `bin/icerik.dart`
- Test: `tools/content/test/canli_hedef_test.dart` (`package:http/testing.dart` `MockClient` ile)

**Interfaces:**
- Consumes: `Hedef`, `HedefHatasi`, `yayinla`, `dogrulamaSql`.
- Produces: `CanliHedef({String? ref, String? token, http.Client? istemci})`.
  - `ref` varsayılanı `Platform.environment['SUPABASE_PROJECT_REF'] ?? 'piagwjkicetmveipjvhx'`.
  - `token` varsayılanı `SUPABASE_ACCESS_TOKEN ?? 'proxy'`.
  - İstek: `POST https://api.supabase.com/v1/projects/<ref>/database/query`, gövde `{"query": sql}`, başlık `Authorization: Bearer <token>`.
  - Yanıt bir satır dizisidir. `jsonSorgu`, ilk satırın tek sütun değerini döner; değer metinse `jsonDecode` uygulanır.
  - Varsayılan istemci, `HttpClient`'ı `findProxy = HttpClient.findProxyFromEnvironment` ile kurar. `SSL_CERT_FILE` tanımlıysa o dosya `SecurityContext`'e eklenir. Kurulum `IOClient` ile yapılır.
  - Hatalar:
    - 401/403: `HedefHatasi('canlı yetki reddedildi: SUPABASE_ACCESS_TOKEN tanımlı ve geçerli mi?')`.
    - Diğer 4xx/5xx: `HedefHatasi('canlı sorgu hatası (<kod>): <gövdedeki message>')`.
    - Ağ istisnası: `HedefHatasi('Supabase'e bağlanılamadı: ...')`.

- [ ] **Step 1: Write the failing tests:**
  - `istek dogru adrese ve govdeyle gider`: URL, `Authorization` başlığı ve `{"query": ...}` gövdesi doğrulanır.
  - `jsonSorgu ilk satirin degerini cozer`: yanıt `[{"x": {"a":1}}]` ve `[{"x": "{\"a\":1}"}]` için `{'a':1}`.
  - `401 anlasilir hata verir`.
  - `sql hatasi yayini durdurur`: 400 `{"message":"ERROR: medya bulunamadı"}` için mesajda `medya bulunamadı` geçer.
  - `ag hatasi`: `ClientException` → `bağlanılamadı`.
  - `ref ortamdan okunur`.
- [ ] **Step 2:** `dart test test/canli_hedef_test.dart`. Expected: FAIL.
- [ ] **Step 3:** `CanliHedef` yazılır. CLI'da `--hedef canli` bağlanır. Hata çıkış kodu 3'tür.
- [ ] **Step 4:** `dart test && dart analyze`. Expected: PASS.
- [ ] **Step 5: Canlı doğrulama biçimi.**
  - `begin; set local role anon; select current_user as u; rollback;` canlıya gönderilir (geçici küçük bir Dart betiği ya da `curl -H 'Authorization: Bearer proxy'`).
  - API son ifadenin (rollback) boş sonucunu dönerse `dogrulamaSql`'ün canlı biçimi `set local role anon; select ...;` yapılır ve `current_user = anon` olduğu yeniden doğrulanır.
  - Seçilen biçim kodda bir yorumla belirtilir.
- [ ] **Step 6: Migration 7'yi canlıya uygula.**
  - Önceki migration'larda olduğu gibi Management API ile uygulanır.
  - `supabase_migrations.schema_migrations` tablosuna `('20261209000007','content_sync', array[<sql>])` kaydı eklenir.
  - Doğrulama: `select count(*) from content_sync` → 0, `select has_table_privilege('anon','public.content_sync','SELECT')` → false.
- [ ] **Step 7: İlk canlı kuru çalıştırma.** `dart run bin/icerik.dart yayinla --hedef canli --kuru`. Expected:
  - `Yazılacak` boştur.
  - 7 öğe `Zaten aynı` altındadır.
  - `motor-yagi-degisimi` `Canlıda taslak` altındadır.
  - `release: 2 → 2`.
  - `Yazılacak` boş değilse **dur**. Farkı (canlı ile dosya) incele ve kullanıcıya bildir. Canlıyı dosyaya göre değiştirmek kullanıcı kararıdır.
- [ ] **Step 8: İlk canlı yayın.** `dart run bin/icerik.dart yayinla --hedef canli`. Expected:
  - Yalnızca `content_sync` satırları yazılır (7).
  - `release: 2 → 2`.
  - Doğrulama satırı `renault-clio-5-15dci-100: 1 rehber`.
  - Ardından aynı komut ikinci kez çalıştırılır: `Yazılacak` ve `Zaten aynı` boştur, release 2 kalır.
- [ ] **Step 9: Commit** `feat(icerik): canlı hedef (Management API); content_sync canlıda`

### Task 9: Önizleme

**Files:**
- Create: `tools/content/lib/src/onizleme.dart`
- Test: `tools/content/test/onizleme_test.dart`
- Modify: `bin/icerik.dart` (`onizleme [--hepsi | <anahtar>...]`), `content/README.md` (önizleme teslimi)

**Interfaces:**
- Consumes: `yukle`, `kontrolEt`, `onayli`, `Araclar`.
- Produces:
  - `String kapsamEtiketi(Kapsam k, Araclar a)`. Çıktılar:
    - `hepsi` → `Tüm araçlar`
    - `marka` → `Renault (tüm modeller)`
    - `model` → `Renault Clio (tüm nesiller)`
    - `nesil` → `Renault Clio 5`
    - `motor_ailesi` → `1.5 dCi (K9K) motorlu araçlar: Renault Clio 5 · 1.5 dCi 100 hp` (ailedeki motorlar `, ` ile ayrılır)
    - `motor` → `Renault Clio 5 · 1.5 dCi 100 hp (K9K)`
  - `String onizlemeHtml(IcerikDeposu depo, List<Bulgu> bulgular, {Set<String>? secili, bool hepsi = false})`:
    - Varsayılan seçim, `onayli` olmayan rehber, ışık ve belirtilerdir.
    - `secili` slug ya da kod içerir.
  - CLI, sonucu `tools/content/.cikti/onizleme.html` dosyasına yazar ve yolu basar. Bu yol git dışındadır.
- **Tasarım:**
  - Tek dosyadır, CSS satır içindedir, harici kaynak ve JS yoktur. Telefon genişliğinde okunur.
  - Renkler: arka plan `#F6F8FB`, ana renk `#2563EB`.
  - Risk rozetleri: zorluk 1 `#16A34A Risksiz`, 2 `#EAB308 Dikkat`, 3 `#DC2626 Riskli · Ustaya bırak`.
  - Işık renkleri: `kirmizi #DC2626`, `sari #EAB308`, `yesil #16A34A`, `mavi #2563EB`.
  - Her öğenin başında sırayla:
    - Durum rozeti (`Taslak` / `Onaylı` / `Yeniden onay gerekiyor`).
    - O öğenin kontrol bulguları.
    - `inceleme_notu` (sarı kutu).
    - Kaynaklar ve uygulandığı araçlar (`kapsamEtiketi`).
  - Rehber: güvenlik kutusu, aletler ve parçalar, numaralı adım kartları (uyarı kırmızı kenarlı).
  - Işık: renk şeridi, anlamı, ne yapmalı, sürülebilir mi, notlar.
  - Belirti: bütün dalları açık iç içe liste. Yaprakta kontrol metni, bağlı rehber başlığı ve `Ustaya git` rozeti gösterilir. Sonda ustaya söylenecekler gelir.
  - Bütün metinler HTML-escape edilir. `**x**` → `<strong>x</strong>`. Satır sonları paragrafa çevrilir.

- [ ] **Step 1: Write the failing tests:**
  - `kapsam etiketleri`: yukarıdaki altı çıktı, Task 4 araç ağacıyla.
  - `varsayilan secim onaysizlardir`: gerçek `content/` ile HTML `Motor yağı değişimi` içerir, `Motor yağı seviye kontrolü` içermez. `--hepsi` ile ikisini de içerir.
  - `html kacislanir`: `<script>` içeren başlık `&lt;script&gt;` olarak görünür ve HTML'de `<script` geçmez.
  - `kalin yazi`: `**düz bir zemine**` → `<strong>düz bir zemine</strong>`.
  - `bulgu ve inceleme notu basta`: `motor-yagi-degisimi` bölümünde `rehberin adımı yok` ve `Adımlar henüz yazılmadı.` görünür, ilk adım kartından önce gelir.
  - `agac tum dallari acik`: `--hepsi` ile belirtinin iki cevap etiketi de HTML'de bulunur. `Ustaya git` rozeti bir kez görünür.
- [ ] **Step 2:** `dart test test/onizleme_test.dart`. Expected: FAIL.
- [ ] **Step 3:** `onizleme.dart` ve CLI bağlantısı yazılır.
- [ ] **Step 4:** `dart test && dart analyze`. Expected: PASS.
- [ ] **Step 5: Teslim denemesi.**
  - `dart run bin/icerik.dart onizleme --hepsi` çalıştırılır.
  - claude-artifacts `guide` (topic `pages`) okunur.
  - `.cikti/onizleme.html`, `publish_files` ile özel bir artifact olarak yayınlanır (başlık `İçerik önizleme`). Bağlantı kullanıcıya verilir.
  - Sayfa telefonda okunuyorsa teslim tamamdır.
  - `content/README.md`'ye bölüm eklenir: "Önizleme teslimi: `onizleme` → `.cikti/onizleme.html` → özel claude.ai sayfası; aynı artifact'ın yeni sürümü olarak güncellenir".
- [ ] **Step 6: Commit** `feat(icerik): önizleme sayfası`

---

## Son doğrulama (bütün görevlerden sonra)

```bash
source /etc/profile.d/projectalpha.sh
cd tools/content && dart test && dart analyze && cd ../..
bash scripts/test_db.sh
cd app && flutter test
```

Expected:
- Bütün Dart testleri PASS.
- `All tests successful.`
- Flutter testleri öncekiyle aynı (91 geçen, 1 atlanan). Uygulamaya dokunulmadığının kanıtı budur.

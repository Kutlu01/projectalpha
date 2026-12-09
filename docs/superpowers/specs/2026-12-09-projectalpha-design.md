# projectalpha — Tasarım Belgesi

Tarih: 2026-12-09 · Durum: Onay bekliyor

## 1. Amaç ve neden

Arıza çıkan ya da bakım zamanı gelen araç sahibine yol gösteren bir mobil el kitabı:
"bunu kendin yapabilirsin, şuradan başla", "bu ustanın işi, ustaya şunları söyle".

- **Genel hedef:** Arıza tespitinde ilk adımı göstermek ve araç sahibini bilinçlendirmek.
- **Kullanıcı:** Arabadan anlayan ya da anlamayan sıradan araç sahibi, Türkiye.
- **Gelir:** Uygulama ücretsiz. Gelir reklamdan (Google AdMob) gelecek.
- **İlk platform:** Google Play (Android). iOS daha sonra.

## 2. Hedefler / Hedef olmayanlar / Başarısızlık sayılacaklar

**Hedefler (ilk sürüm)**
- Marka > Model > Kasa/Nesil > Motor > Kategori > Rehber dallanması.
- Kategoriler: Motor ve Bakım, Uyarı Işıkları, İç Ekran / Multimedya, Lastik, Genel Bilgiler,
  Arıza Tespiti ("önce buraya bak"), Ustaya Söylenecekler.
- Adım adım, görselli rehberler: zorluk, süre, gereken alet, gereken parça/sıvı bilgileri.
- İnternetsiz çalışma: bir araç seçildiğinde o araca ait içerik telefona inmeli.
- "Benim aracım" kaydı: kullanıcı aracını bir kez seçer, uygulama hep o araçla açılır.

**Hedef olmayanlar (ilk sürümde yok)**
- OBD-II cihaz bağlantısı, yapay zekâ ile arıza teşhisi, servis/yedek parça pazaryeri.
- Üyelik ve giriş zorunluluğu. Kullanıcı hesabı yok, araç seçimi telefonda tutulur.
- iOS.

**Başarısızlık sayılacaklar (uygulama çalışsa bile)**
- Yanlış ya da tehlikeli bir talimat yüzünden kullanıcının araca ya da kendine zarar vermesi.
  Güvenlik uyarıları ve "ustaya bırak" sınırı pazarlık konusu değil.
- Reklamların rehberin kullanımını bölmesi (örneğin adımın ortasında tam ekran reklam).
- Üretici kılavuzundan kopyalanmış metin ya da izinsiz görsel kullanımı (telif ve marka riski).

## 3. Kısıtlar

- **Telif ve marka:** Üretici kılavuzlarındaki metin ve görseller telifli. İçerik özgün yazılır,
  kılavuz sadece bilgi kaynağı olarak kullanılır. Marka adları yalnızca tanımlayıcı olarak geçer;
  logo kullanılmaz. Uygulama adında ve ikonunda marka geçmez. Ayrıca "resmi değildir" ibaresi bulunur.
- **Sorumluluk:** İlk açılışta onaylanan bir feragatname, her rehberde güvenlik kutusu ve
  "Bu adımdan sonrası ustanın işi" bloğu olacak.
- **KVKK:** Hesap yok, kişisel veri toplanmıyor. Yine de AdMob reklam kimliği (Ad ID) kullandığı için
  gizlilik politikası, Play "Veri güvenliği" formu ve reklam onay (UMP) ekranı gerekli.
- **Bütçe:** Küçük ölçek, aylık sabit gider olabildiğince sıfıra yakın.

## 4. Değerlendirilen yaklaşımlar

| | Yaklaşım | Artı | Eksi |
|---|---|---|---|
| **A (seçildi)** | Flutter uygulaması + Supabase (PostgreSQL + Storage) + telefonda internetsiz önbellek | İlişkisel ağaç yapıya birebir uyar. Bir rehber birden çok araca bağlanabilir. Panelden içerik güncellenir, uygulama sürümü gerekmez. Ücretsiz katmanla başlanır | Basit bir yönetim paneli yazılması gerekir |
| B | İçeriğin uygulamaya gömülü JSON olarak gelmesi | Sunucu maliyeti sıfır, en hızlı başlangıç | Her düzeltme için yeni sürüm gerekir. Araç sayısı arttıkça yönetilemez |
| C | Kendi sunucusunda Strapi/Directus | En esnek panel | Sunucu bakımı, güvenlik ve yedek işi bu ölçek için fazla |

Kullanıcı A'yı seçti.

## 5. Görsel yaklaşımı (araştırma sonucu)

| Seçenek | Maliyet | Telif riski | Anlaşılırlık | Tekrar kullanım |
|---|---|---|---|---|
| Gerçek fotoğraf (internetten) | Düşük | **Yüksek**, kullanılamaz | Orta: motor bölmesi karmaşık, parça seçilmiyor | Yok |
| Gerçek fotoğraf (kendi çekimin) | Orta: her araca erişip çekim gerekir | Yok | Orta | Yok |
| 3D render / animasyon | **Yüksek**, araç başına modelleme | Yok | Yüksek | Düşük |
| **2D vektör çizim + Lottie animasyon** | Düşük-orta | Yok | **Yüksek**: ilgili parça renkle vurgulanır, gereksiz detay çıkarılır | **Yüksek**: aynı motor ya da işlem çizimi araçlar arasında paylaşılır |

**Karar: 2D vektör (SVG) çizim ve gerektiğinde kısa Lottie animasyonu.** Gerekçeler:
- Uyarı ışıkları zaten standart sembollerdir (ISO 2575). Tek bir SVG seti tüm markalarda kullanılır.
- "Yağ çubuğu nerede", "lastik basıncı nasıl ölçülür" gibi işlemler çoğu araçta aynı mantıkta olduğu için
  genel çizim ve araca özel küçük farklar yeterli olur.
- Dosya boyutu küçük olduğundan internetsiz paket hafif kalır.
- Kendi çektiğiniz gerçek fotoğraflar sadece "bu araçta kapak burada" gibi doğrulama karesi olarak eklenebilir
  (`media.kind = 'photo'`).

## 6. Mimari

```
[Flutter Android uygulaması]
   ├─ Yerel SQLite (drift) ← araç paketi (JSON) indirilir, internetsiz okunur
   ├─ AdMob (banner + ödüllü/geçiş reklamı yalnızca rehber bitince)
   └─ Firebase Analytics + Crashlytics (ücretsiz)
          │  HTTPS (okuma, anonim)
          ▼
[Supabase]
   ├─ PostgreSQL: içerik ağacı (aşağıdaki şema)
   ├─ Storage: SVG / Lottie / foto dosyaları (CDN üzerinden)
   ├─ Edge Function: "araç paketi" JSON üretir (bir motor için tüm içerik + sürüm numarası)
   └─ Row Level Security: herkes yalnızca `published` içeriği okur; yazma sadece editör
          ▲
[Yönetim paneli] — içerik editörü (ilk aşamada Supabase Studio, sonra basit bir web panel)
```

**Senkronizasyon:** Uygulama, açılışta seçili aracın paket sürümünü sorar (tek küçük istek).
Sürüm değişmişse paketi yeniden indirir. Böylece sunucu trafiği çok düşük kalır.

## 7. Veri modeli (PostgreSQL)

Ağaç yapısı Marka > Model > Nesil/Kasa > Motor şeklindedir. İçerik **motor seviyesine değil, çoka-çok
ilişkiyle** bağlanır: bir rehber model, nesil, motor ya da motor ailesi seviyesine bağlanabilir. Böylece
"1.5 dCi K9K yağ değişimi" bir kez yazılır, Clio, Megane ve Captur'da görünür.

```sql
-- Araç ağacı
brand        (id, slug, name, sort)                         -- renault
model        (id, brand_id, slug, name, sort)               -- clio
generation   (id, model_id, slug, name, year_from, year_to, body_types text[])  -- clio-5 (2019-)
engine_family(id, code, name, fuel)                         -- K9K, "1.5 dCi", diesel
engine       (id, generation_id, engine_family_id, slug, display_name, power_hp, transmission)
                                                            -- clio-5 / 1.5 dCi 100hp / manuel

-- Kategoriler (sabit liste, sıralı)
category     (id, slug, name, icon, sort)
  -- motor-bakim, uyari-isiklari, ekran-multimedya, lastik, genel-bilgi, ariza-tespiti, ustaya-soyle

-- İçerik
guide        (id, slug, category_id, title, summary,
              difficulty smallint,      -- 1 kolay … 3 ustaya bırak
              duration_min int, diy_allowed bool,
              safety_notes text, status text,  -- draft | review | published
              version int, updated_at)
guide_step   (id, guide_id, step_no, title, body_md, media_id, warning text)
guide_tool   (guide_id, tool_id, note)          tool (id, name, icon)
guide_part   (guide_id, part_type, spec, quantity)   -- "Motor yağı", "5W-30 RN17", "4,5 L"

-- Hangi rehber hangi araca uygulanır (polimorfik bağ)
guide_applicability (guide_id, scope text, scope_id)
  -- scope ∈ brand | model | generation | engine | engine_family | all

-- Teknik veriler (Genel Bilgiler sayfası)
spec         (id, engine_id, key, value, unit, source_note)
  -- yag_kapasitesi 4.5 L, lastik_olcusu 195/55 R16, lastik_basinc_on 2.2 bar …

-- Uyarı ışıkları
warning_light(id, iso_code, name, color, severity,    -- kırmızı=dur, sarı=yakında kontrol, yeşil/mavi=bilgi
              meaning, what_to_do, can_drive bool, svg_media_id)
warning_light_variant (warning_light_id, scope, scope_id, note)  -- araca özel farklar

-- Arıza tespiti (karar ağacı)
symptom      (id, title, category_id)                 -- "Motor geç çalışıyor"
diag_node    (id, symptom_id, parent_id, question, answer_label, check_text,
              result_guide_id, escalate bool)          -- escalate = ustaya git
-- "Ustaya söylenecekler" alanları
handover_item(id, symptom_id, label, hint)   -- "Işık ne zaman yandı?", "Km", "Ses soğukta mı sıcakta mı?"

-- Medya
media        (id, kind, path, width, height, alt_text, license, credit)
              -- kind: svg | lottie | photo
```

**Neden bu şema:**
- `guide_applicability` sayesinde içerik çoğaltılmaz. Araç sayısı artarken yazılacak içerik doğrusal büyümez.
- `diag_node` ağacı "önce nereye bak" akışını verir: soru → cevap → kontrol → ya rehber ya "ustaya git".
- `handover_item` ile kullanıcının cevapları servise gösterilecek ya da WhatsApp ile paylaşılacak
  "Usta Kartı"na dönüşür (araç, motor, km, belirti, yanan ışıklar, kullanıcının yaptığı kontroller).

**Uygulamadaki dallanma, şemaya şöyle karşılık gelir:**
`Renault (brand) > Clio (model) > Clio 5 2019+ (generation) > 1.5 dCi 100 (engine) > Motor ve Bakım (category) > Yağ değişimi (guide)`

## 8. Ekranlar

1. İlk açılış: feragatname → "Aracını seç" (marka/model/nesil/motor; plaka ya da şase yok)
2. Ana sayfa (Benim aracım): kategori kartları + "Bir ışık mı yandı?" kısayolu + "Arıza tespiti"
3. Kategori listesi → Rehber listesi (zorluk rozeti: Kolay / Orta / Ustaya bırak)
4. Rehber: alet ve parça kutusu → adımlar (görsel + metin + uyarı) → "Tamamlandı" 
5. Uyarı ışıkları: renge göre gruplanmış ızgara → ışık detayı ("Sürebilir miyim?")
6. Arıza tespiti: soru-cevap akışı → sonuç (rehber ya da Usta Kartı)
7. Usta Kartı: paylaşılabilir özet (görsel ya da metin)

**Reklam yerleşimi:** Liste ekranlarında alt banner. Rehber adımlarında reklam yok. Rehber tamamlandığında
ya da Usta Kartı oluşturulduktan sonra en fazla 1 geçiş reklamı (sıklık sınırıyla). Uyarı ışığı
"kırmızı / hemen dur" ekranında reklam yok.

## 9. İlk içerik kapsamı (MVP)

ODMD 2025 verilerine göre en çok satanlar Clio, Megane, Egea ve Corolla. Türkiye'deki trafikteki araç parkı
eski nesilleri de içerdiğinden ilk sürüm **4 model, en yaygın 1-2 motor** ile çıkar:

| Model | Nesil | Motor(lar) |
|---|---|---|
| Renault Clio | Clio 4 (2012-19), Clio 5 (2019-) | 1.5 dCi, 1.0 TCe |
| Renault Megane | Megane 4 (2016-) | 1.5 dCi / 1.3 TCe |
| Fiat Egea | 2015- | 1.3 / 1.6 Multijet, 1.4 Fire |
| Toyota Corolla | E210 (2019-) | 1.5 benzin, 1.8 hibrit |

Sonraki dalga: Golf, Polo, Corsa, Astra, Civic, Hyundai i20, Dacia Sandero/Duster, Peugeot 2008.

Araç başına MVP rehberleri (yaklaşık 12): motor yağı seviye kontrolü, yağ değişimi (ustaya bırak ya da kendin yap),
hava filtresi, polen filtresi, silecek, ampul, akü kontrolü ve takviye, lastik basıncı ve TPMS sıfırlama,
stepne/kit, soğutma sıvısı ve cam suyu, bakım uyarısını sıfırlama, multimedya: telefon eşleme ve saat ayarı.
Uyarı ışıkları seti: ~40 ortak ışık. Arıza tespit akışı: ~8 yaygın belirti.

## 10. Maliyet tahmini

| Kalem | Tutar | Not |
|---|---|---|
| Google Play geliştirici hesabı | 25 $ (tek sefer) | Bireysel hesap: yayından önce 12 testçiyle 14 gün kapalı test şartı var |
| Supabase | 0 $ → 25 $/ay | Ücretsiz katman MVP için yeterli. 7 gün işlem olmazsa duraklar; yayında Pro'ya geçilmeli |
| Firebase Analytics / Crashlytics | 0 $ | |
| Alan adı + gizlilik politikası sayfası | ~400-800 TL/yıl | Statik sayfa ücretsiz barındırılır |
| Vektör çizimler | Kendiniz: 0 · Serbest çizer: ~500-1.500 TL/çizim | Ortak setler (ışıklar, aletler) bir kez yapılır |
| Lottie animasyon | ~1.500-4.000 TL/adet (serbest) | Sadece kritik 5-10 işlem için |
| İçerik doğrulama (usta/teknisyen) | ~Araç başına bir günlük ücret | Güvenlik için önerilir |
| Yazılım geliştirme | Kendiniz + Claude: 0 · Serbest geliştirici: proje bazlı | |
| Mali müşavir (varsa şahıs şirketi) | ~2.000-5.000 TL/ay | 20/B istisnasında genelde gerekmez |
| **Yıllık sabit gider (MVP, kendiniz geliştirirseniz)** | **≈ 25 $ + 0-300 $** | Asıl değişken gider içerik ve çizim |

**Reklam geliri (kabaca):** Türkiye AdMob eCPM değerleri Tier-1 ülkelerin altında. Banner için yaklaşık 0,1-0,4 $,
geçiş reklamı için 1-3 $ beklenebilir (kesin değer AdMob panelinden görülür). Örnek: 10.000 aylık aktif kullanıcı,
kullanıcı başına ayda ~15 banner + 2 geçiş reklamı gösterimiyle aylık ≈ 35-120 $ eder. Bu model ancak
yüksek kullanıcı sayısıyla anlamlı hale gelir. Arama motoru görünürlüğü (ASO) ve uyarı ışığı aramaları kilit önemde.

## 11. Vergi ve hukuki yapı (Türkiye)

- **GVK mükerrer 20/B istisnası:** Mobil uygulama geliştiricilerini kapsar. Şartları:
  vergi dairesinden istisna belgesi almak, AdMob ödemelerini Türkiye'de bu amaçla açılan **özel banka hesabına**
  almak. Banka %15 gelir vergisi stopajı keser ve bu nihai vergidir. Yıllık sınır gelir vergisi tarifesinin
  4. dilimi, 2026 için ~5.300.000 TL. Sınır aşılırsa beyan gerekir.
  **Bu yapıda şirket kurmaya ve fatura kesmeye gerek yoktur. İlk aşama için önerilen yol budur.**
- **Genç girişimci istisnası (GVK 20):** 29 yaşından küçükseniz ve şahıs şirketi açarsanız 3 yıl boyunca
  belirli bir tutara kadar gelir vergisi istisnası ve 1 yıl Bağ-Kur desteği vardır. Gelir 20/B sınırına
  yaklaşırsa değerlendirilir.
- **KDV:** Google'a (yurt dışı) verilen reklam hizmeti, hizmet ihracatı kapsamında değerlendirilebilir.
  Şahıs şirketine geçilirse mali müşavirle netleştirilmeli.
- **Google Play ödemeleri:** AdMob ödemeleri USD olarak banka hesabına gelir. Özel hesap açılırken
  bankanın döviz kabulü kontrol edilmeli.

> Bu bölüm genel bilgidir. Başlamadan önce güncel limit ve oranları bir mali müşavirle ya da GİB ile teyit edin.

## 12. Yol haritası

1. **Faz 0 (1-2 hafta):** Şema + Supabase kurulumu, 1 araç (Clio 5 1.5 dCi) için içerik ve çizim taslağı.
2. **Faz 1 (4-6 hafta):** Flutter uygulaması: araç seçimi, kategori/rehber, uyarı ışıkları, internetsiz paket, AdMob.
3. **Faz 2:** 4 MVP aracı, arıza tespit akışı, Usta Kartı, 12 kişilik kapalı test → Play yayını.
4. **Faz 3:** Yeni araçlar, web panel, iOS, ASO çalışmaları, kullanıcıdan "bu rehber işe yaradı mı?" geri bildirimi.

## 13. Kararlar ve uygulayıcıya bırakılanlar

**Kullanıcı kararları:** Yaklaşım A (Supabase); uygulama ücretsiz, gelir reklamdan; ilk platform Google Play;
amaç kendin-yap rehberi, arıza tespiti ve bilinçlendirme.

**Claude'un kararları (itiraz edilebilir):** Flutter; 2D vektör + Lottie görseller; kullanıcı hesabı yok;
MVP'de 4 model; rehberin araca motor ailesi seviyesinden bağlanması; reklamların rehber adımlarında gösterilmemesi;
20/B istisnasıyla başlanması.

**Uygulayıcıya bırakılanlar:** Flutter durum yönetimi (Riverpod önerilir), paket formatının detayı,
panelin teknolojisi, çizim stil rehberi.

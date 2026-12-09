# projectalpha — Arayüz Tasarım Eki

Tarih: 2026-12-09 · Ana tasarım: `2026-12-09-projectalpha-design.md` (bu ek, ekran ve gezinme kısımlarını değiştirir)

## Kullanıcının istedikleri

1. **Görünüm:** Güncel renk şemaları ve efektler. Kullanıcı kararı: **açık ve ferah** tema (beyaz / açık gri zemin,
   canlı mavi vurgu, yumuşak gölgeli kartlar). Telefonun ayarı koyuysa koyu tema da desteklenir.
2. **Karşılama ekranı:** Yalnızca ilk açılışta görünür, **Başla** tuşu ile ilerlenir.
3. **Kullanıcı sözleşmesi:** Maddeler tek tek işaretlenir ve onaylanır. Hepsi onaylanmadan bir sonraki aşamaya geçilemez.
4. **Araç ekle:** Sözleşmeden sonra kendiliğinden açılır. Yukarıdan aşağıya **Marka → Model → Yıl → Motor**, ardından
   **Kilometre** ve **Plaka** alanları gelir. Plaka boşluklu ya da boşluksuz yazılabilir; örnekler: `54 ASP 543`,
   `34 AG 4560`. Kilometre sonradan güncellenebilir. Uygulama aktif aracı ve durumunu (km) cihazda hatırlar.
   - Kullanıcı kararı: **birden fazla araç** kaydedilebilir, biri **aktif** olur.
   - Kullanıcı kararı: **kilometre zorunlu, plaka isteğe bağlı**.
5. **Araç ana ekranı:**
   - Lisans sorunu çıkarmayacak, siyah-beyaz bir araç **silüeti**.
   - Altında araç bilgileri ve plaka.
   - Onun altında **Tamir** ve **Bakım** tuşları.
6. **Sekmeler:**
   - **Tamir:** Motor · Yürüyen · Dış Aksam · İç Aksam · Kozmetik. Kullanıcı kararıyla **Uyarı Işıkları** ve
     **Arıza Tespiti** de Tamir'in sekmeleri olur. "Ustaya söylenecekler" arıza tespit akışının sonunda gösterilir.
   - **Bakım:** Motor Bakım · Yağ Bakım · İç Aksam Bakım · Dış Aksam Bakım.
7. **İşlem sayfası:**
   - Küçük bir **risk simgesi**: yeşil = risksiz, sarı = dikkat, kırmızı = riskli.
   - Açıklayıcı ve ekranda kolay okunan paragraflar.
   - İşlemi silüet tarzında, animasyonla anlatan bir görsel.

## Claude'un önerileri ve kararları (itiraz edilebilir)

- **Silüet:** Model başına çizim yapılmaz, **gövde tipine göre** 4 genel silüet çizilir: hatchback, sedan, SUV,
  station wagon. Bunlar kendi çizdiğimiz sade SVG'lerdir ve gerçek bir modeli taklit etmez (tasarım hakkı riski yok).
  Gövde tipi veritabanındaki `generation.body_types` alanından gelir.
- **Yıl:** Seçilen yıl nesli belirler. Bir yıl iki nesle düşüyorsa (örneğin 2019: Clio 4 ve Clio 5) listede
  `2019 · Clio 4` ve `2019 · Clio 5` olarak iki ayrı seçenek görünür. Üretimi süren nesiller için yıl listesi
  içinde bulunulan yıla kadar uzar.
- **Plaka kuralı:** İl kodu 01–81. Harf grubu 1–3 harftir ve Ç, Ğ, İ, Ö, Ş, Ü kullanılmaz. Rakam grubu harf
  sayısına bağlıdır:
  - 1 harf → 4 rakam
  - 2 harf → 3–4 rakam
  - 3 harf → 2–3 rakam

  Plaka standart biçimde (`34 AG 4560`) saklanır ve gösterilir. Küçük harf ve boşluksuz yazım kabul edilir.
- **Kilometre:** 0 ile 2.000.000 arasında tam sayı olmalı. Nokta ve boşluklu yazım (`123.456`) kabul edilir.
  Ana ekranda "son güncelleme" tarihi görünür. Kullanıcı daha düşük bir değer de girebilir (örneğin yanlış girişi
  düzeltmek için).
- **Gizlilik:** Plaka ve kilometre **yalnızca cihazda** tutulur, sunucuya gönderilmez. Gizlilik politikasına eklenir.
- **Risk eşlemesi:** Mevcut `guide.difficulty` alanı kullanılır, şema değişmez:

  | difficulty | Renk | Etiket |
  |---|---|---|
  | 1 | yeşil | Risksiz |
  | 2 | sarı | Dikkat |
  | 3 | kırmızı | Riskli · Ustaya bırak |

- **Animasyonlu görsel:** Adımın medyası varsa (Lottie ya da SVG) o gösterilir. Yoksa hareketli bir yer tutucu
  silüet gösterilir. Gerçek animasyon çizimleri içerik işidir. Görsellerin internetsiz önbelleğe alınması sonraki
  plana kalır.
- **Kategori yapısı:** Veritabanındaki kategoriler `section` (`tamir` | `bakim`) alanıyla iki gruba ayrılır.
  Eski 7 kategori yeni yapıya taşınır.
- **Efektler:**
  - Material 3.
  - Ekranlar arasında yumuşak geçişler.
  - Silüet için Hero animasyonu.
  - Kartlar sırayla belirir.
  - Büyük tuşlarda basınca hafif küçülme ve renk geçişi.
  - Yuvarlatılmış köşeler (20–28 px).

## Hedef olmayanlar (bu adımda)

- Bakım hatırlatıcıları ve km'ye bağlı bildirimler.
- Görsellerin internetsiz önbelleği.
- Gerçek animasyon içeriklerinin çizimi. Yalnızca altyapı ve yer tutucu yapılır.
- iOS.

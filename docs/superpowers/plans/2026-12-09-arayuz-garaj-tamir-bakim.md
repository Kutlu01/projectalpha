# Arayüz: Karşılama, Sözleşme, Garaj, Tamir/Bakım — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Uygulamanın arayüzü kullanıcının tarif ettiği akışa göre yeniden kurulur:
1. Karşılama ekranı ve işaretlemeli sözleşme.
2. Çoklu araçlı garaj: marka/model/yıl/motor/km/plaka.
3. Silüetli araç ana ekranı.
4. Tamir ve Bakım sekmeleri, risk rozetli işlem sayfaları, uyarı ışıkları ve arıza tespit akışı.

**Architecture:**
- **Veritabanı:** Kategoriler `section` alanıyla Tamir/Bakım olarak ikiye ayrılır. Katalog ve paket JSON'una gövde tipi eklenir.
- **Uygulama:** Seçili motor yerine cihazda tutulan bir **garaj** kullanılır (araç listesi + aktif araç, SharedPreferences JSON). İçerik katmanı (önbellek, senkronizasyon) aynen kalır.
- **Arayüz:** Ekranlar `features/` altında yeniden yazılır. Ortak görsel öğeler `ui/` altında toplanır.

**Tech Stack:** Önceki plana ek olarak `flutter_svg` (silüetler) ve `lottie` (adım animasyonları).

**Spec:**
- `docs/superpowers/specs/2026-12-09-frontend-tasarim-eki.md` (bu planın asıl kaynağı)
- `docs/superpowers/specs/2026-12-09-projectalpha-design.md`

## Global Constraints

- Önceki planın kuralları geçerlidir: `com.kutlu.projectalpha`, minSdk 24 / targetSdk 36, Türkçe metinler, test reklam kimlikleri. Feragatname/sözleşme ve araç ekleme ekranlarında reklam yoktur.
- Material import'u: `package:material_ui/material_ui.dart`. Riverpod 3. Testlerde `ProviderScope(retry: (_, _) => null)`.
- Tema: açık ve ferah. `ThemeMode.system` ile koyu tema da desteklenir.
  - Açık tema tohum rengi `#2563EB`, zemin `#F6F8FB`.
  - Kart köşeleri 20 px, büyük tuşların köşeleri 28 px.
- Risk eşlemesi (difficulty → renk/etiket):
  - 1 → yeşil `#16A34A` / `Risksiz`
  - 2 → sarı `#EAB308` / `Dikkat`
  - 3 → kırmızı `#DC2626` / `Riskli · Ustaya bırak`
- Kategori slug'ları, sırası ve adları sabittir:
  - **tamir:**
    1. `tamir-motor` Motor
    2. `tamir-yuruyen` Yürüyen
    3. `tamir-dis-aksam` Dış Aksam
    4. `tamir-ic-aksam` İç Aksam
    5. `tamir-kozmetik` Kozmetik
    6. `tamir-uyari-isiklari` Uyarı Işıkları
    7. `tamir-ariza-tespiti` Arıza Tespiti
  - **bakim:**
    1. `bakim-motor` Motor Bakım
    2. `bakim-yag` Yağ Bakım
    3. `bakim-ic-aksam` İç Aksam Bakım
    4. `bakim-dis-aksam` Dış Aksam Bakım
- Plaka kuralı:
  - İl kodu 01–81.
  - Harf grubu: A–Z, ancak Ç Ğ İ Ö Ş Ü yok.
  - Rakam grubu harf sayısına bağlı: 1 harf → 4 rakam; 2 harf → 3–4 rakam; 3 harf → 2–3 rakam.
  - Saklama ve gösterim biçimi: `<il> <HARF> <RAKAM>`.
- Kilometre: 0–2.000.000 arası tam sayı. `.`, `,` ve boşluk ayırıcı olarak kabul edilir. Zorunludur. Plaka isteğe bağlıdır.
- Plaka ve kilometre yalnızca cihazda (SharedPreferences) tutulur.
- Gövde tipleri ve silüet dosyaları: `hatchback`, `sedan`, `suv`, `wagon` → `assets/silhouettes/<tip>.svg`. Bilinmeyen tip `hatchback` sayılır. SVG'ler sade, tek renk (siyah dolgu) ve özgün çizimdir.

## Review Focus

1. **Aktif araç silinir** (son araç ya da başka bir araç): uygulama çökmez. Son araç silindiyse araç ekleme ekranı açılır. Başka araç varsa ilki aktif olur. → Task 3 ve 6 testleri.
2. **Garaj kaydı bozuk** (eski sürümden kalan ya da elle bozulmuş JSON): uygulama boş garajla açılır ve araç ekleme ekranına gider. → Task 3 testi.
3. **Yıl iki nesle düşüyor** (2019 Clio 4/5) ya da nesil hâlâ üretimde (`year_to = null`): seçenekler doğru etiketlenir, motor listesi seçilen nesle göre gelir. → Task 2 testi.
4. **Seçimler değişince** (marka değiştirilince altındaki model/yıl/motor seçimleri): alt seçimler sıfırlanır ve "Kaydet" pasifleşir. Eski motorla kayıt yapılamaz. → Task 6 testi.
5. **Sözleşmenin tek bir maddesi bile işaretli değilse** onay tuşu pasif kalır. Geri dönülse de onay kaydedilmez. → Task 5 testi.

---

## Dosya Yapısı

```
supabase/migrations/20261209000006_sections.sql   # category.section + yeni kategoriler + veri taşıma + RPC güncellemesi
supabase/seed.sql                                 # kategori ekleme migration'a taşındı; rehber/belirti yeni slug'larda
supabase/tests/006_sections.test.sql
app/
  assets/silhouettes/{hatchback,sedan,suv,wagon}.svg
  lib/core/models/catalog.dart          (+bodyTypes)   vehicle_bundle.dart (+section, +bodyType)
  lib/core/plate.dart                   # normalizePlate
  lib/core/km.dart                      # parseKm, formatKm
  lib/core/year_options.dart            # yearOptionsFor(ModelNode, {int? currentYear})
  lib/data/garage.dart                  # VehicleProfile, GarageState, GarageStore
  lib/data/providers.dart               (selectedEngine → garageProvider, activeVehicleProvider)
  lib/ui/theme.dart                     # buildLightTheme / buildDarkTheme
  lib/ui/risk_badge.dart  lib/ui/plate_badge.dart  lib/ui/vehicle_silhouette.dart
  lib/ui/readable_text.dart             # **kalın** destekli okunur paragraf
  lib/ui/step_visual.dart               # medya / hareketli yer tutucu
  lib/features/onboarding/welcome_page.dart  agreement_page.dart     (disclaimer_page.dart silinir)
  lib/features/garage/vehicle_add_page.dart  garage_page.dart        (vehicle_select_page.dart silinir)
  lib/features/vehicle_home/vehicle_home_page.dart  km_update_dialog.dart   (home/home_page.dart silinir)
  lib/features/section/section_page.dart  guide_page.dart
  lib/features/tamir/warning_light_page.dart  diagnosis_page.dart
  lib/app.dart                          # rotalar + yönlendirme
docs/privacy-policy.md                  # plaka/km notu
```

**Rotalar:** `/welcome`, `/agreement`, `/vehicle/add`, `/garage`, `/` (araç ana ekranı), `/section/:section` (`tamir`|`bakim`), `/guide/:slug`, `/light/:code`, `/diagnosis/:slug`.

**Yönlendirme kuralı:** Ayarlar yüklenirken `/splash` gösterilir. Sonra:
- Sözleşme onaylanmamışsa yalnızca `/welcome` ve `/agreement` açılabilir; varsayılan `/welcome`.
- Garaj boşsa → `/vehicle/add`.
- Diğer durumda istenen rota. Ancak `/welcome`, `/agreement` ve `/splash` → `/` olur.

---

### Task 1: Veritabanı — Tamir/Bakım bölümleri ve gövde tipi

**Files:**
- Create: `supabase/migrations/20261209000006_sections.sql`, `supabase/tests/006_sections.test.sql`
- Modify: `supabase/seed.sql`, `supabase/tests/005_seed.test.sql`, `app/test/fixtures/*.json` (betik üretir)

**Interfaces:**
- Produces (JSON sözleşmesine eklemeler):
  - `get_catalog()`: her `generations[]` öğesine `"body_types": ["hatchback"]` eklenir.
  - `get_vehicle_bundle()`:
    - `categories[]` öğelerine `"section": "tamir"|"bakim"` eklenir. Kategoriler `section, sort` sırasıyla gelir.
    - `vehicle` nesnesine `"body_type": "hatchback"` eklenir (`body_types[1]`, boşsa `'hatchback'`).

Migration 006 sırasıyla şunları yapar:
1. `alter table category add column section text check (section in ('tamir','bakim'))`
2. Global Constraints'teki 11 kategoriyi `insert ... on conflict (slug) do update` ile ekler. Simge (`icon`) değerleri: `engine, wheel, car-door, seat, spray, warning, search, engine, oil, seat, car-door`.
3. Eski kategoriye bağlı rehberleri ve belirtileri taşır:
   - `motor-bakim` → `bakim-yag`
   - `ariza-tespiti` → `tamir-ariza-tespiti`
   - Diğer eski kategoriler → `tamir-motor`
4. Eski 7 kategoriyi siler.
5. `section`'ı `not null` yapar.
6. `get_catalog` ve `get_vehicle_bundle` fonksiyonlarını `create or replace` ile, yalnızca yukarıdaki alanları ekleyerek yeniden tanımlar.
7. `grant execute` (20261209000005 ile aynı) tekrar verilir.

Bu sayede canlı veritabanı (eski kategorilerle) ve temiz test veritabanı aynı sonuca ulaşır. `seed.sql`'den kategori `insert`'leri kaldırılır. Rehber `bakim-yag`, belirti `tamir-ariza-tespiti` kategorisine eklenir.

- [ ] **Step 1: Başarısız testi yaz** — `006_sections.test.sql` (`plan(6)`, `anon` rolüyle):

```sql
select is((select count(*)::int from category where section='tamir'), 7, 'tamir: 7 kategori');
select is((select count(*)::int from category where section='bakim'), 4, 'bakım: 4 kategori');
select is((select count(*)::int from category where slug in ('motor-bakim','lastik','ustaya-soyle')), 0, 'eski kategoriler yok');
select is(get_vehicle_bundle('renault-clio-5-15dci-100')->'guides'->0->>'category', 'bakim-yag', 'yağ rehberi bakım-yağda');
select is(get_vehicle_bundle('renault-clio-5-15dci-100')->'vehicle'->>'body_type', 'hatchback', 'gövde tipi');
select ok(jsonb_path_exists(get_catalog(), '$.brands[*].models[*].generations[*] ? (@.body_types[0] == "hatchback")'), 'katalogda gövde tipleri');
```
`005_seed.test.sql` içindeki `categories` beklentisi 7 → **11** olarak güncellenir.

- [ ] **Step 2: Çalıştır, başarısız olduğunu gör** — `bash scripts/test_db.sh` · Expected: `006` FAIL (`section` sütunu yok).
- [ ] **Step 3: Migration'ı yaz ve seed'i güncelle.**
- [ ] **Step 4: Çalıştır, geçtiğini gör; fixture'ları üret** — `bash scripts/test_db.sh && bash scripts/export_fixtures.sh` · Expected: `Result: PASS`. `jq '.categories|length' app/test/fixtures/bundle_clio5_15dci.json` → `11`.
- [ ] **Step 5: Canlı Supabase'e uygula** — Önceki yükleme yöntemiyle: Management API `database/query`, migration geçmişine kayıt. Ardından publishable anahtarla `get_vehicle_bundle` çağrılır. Expected: `categories` 11, `guides[0].category == "bakim-yag"`.
- [ ] **Step 6: Commit** — `git commit -m "feat(db): Tamir/Bakım bölümleri ve gövde tipi"`

---

### Task 2: Model eklemeleri, plaka, kilometre ve yıl seçenekleri

**Files:**
- Modify: `app/lib/core/models/catalog.dart`, `app/lib/core/models/vehicle_bundle.dart`
- Create: `app/lib/core/plate.dart`, `app/lib/core/km.dart`, `app/lib/core/year_options.dart`
- Test: `app/test/core/models_test.dart` (ekleme), `app/test/core/plate_km_test.dart`, `app/test/core/year_options_test.dart`

**Interfaces:**
- Produces:
  - `GenerationNode.bodyTypes: List<String>`, `CategoryInfo.section: String`, `VehicleInfo.bodyType: String`
  - `VehicleBundle.categoriesIn(String section) → List<CategoryInfo>` (`sort` sırasıyla)
  - `String? normalizePlate(String input)` → geçerliyse `'34 AG 4560'` biçimi, değilse `null`. Boş ya da sadece boşluk → `null`.
  - `int? parseKm(String input)`, `String formatKm(int km)` → `'123.456 km'`
  - `class YearOption { final int year; final GenerationNode generation; final String label; }`
  - `List<YearOption> yearOptionsFor(ModelNode model, {required int currentYear})`: Yıllar azalan sırada gelir. Bir yıl birden fazla nesle düşüyorsa etiket `'2019 · Clio 4'` biçiminde olur, aksi halde `'2019'`. Tek bir yılda nesiller `yearFrom` artan sırada sıralanır.

- [ ] **Step 1: Başarısız testleri yaz**

```dart
// plate_km_test.dart
test('örnek plakalar', () {
  expect(normalizePlate('54 ASP 543'), '54 ASP 543');
  expect(normalizePlate('34 AG 4560'), '34 AG 4560');
  expect(normalizePlate('34ag4560'), '34 AG 4560');
  expect(normalizePlate('  06   a   1234 '), '06 A 1234');
});
test('geçersiz plakalar', () {
  for (final p in ['', '   ', '00 A 1234', '82 A 1234', '34 Ç 1234', '06 A 123', '06 AB 12',
                   '06 ABC 1234', '06 ABCD 12', '34 AG 45601', 'ABC']) {
    expect(normalizePlate(p), isNull, reason: p);
  }
});
test('kilometre', () {
  expect(parseKm('123.456'), 123456);
  expect(parseKm('123 456'), 123456);
  expect(parseKm('0'), 0);
  expect(parseKm('-5'), isNull);
  expect(parseKm('2000001'), isNull);
  expect(parseKm('abc'), isNull);
  expect(formatKm(123456), '123.456 km');
});
// year_options_test.dart — Clio 4 (2012–2019) + Clio 5 (2019–null), currentYear 2026
test('çakışan yıl iki seçenek, süren nesil bugüne kadar', () {
  final o = yearOptionsFor(model, currentYear: 2026);
  expect(o.first.label, '2026');
  expect(o.where((y) => y.year == 2019).map((y) => y.label), ['2019 · Clio 4', '2019 · Clio 5']);
  expect(o.last.label, '2012');
  expect(o.where((y) => y.year == 2019).last.generation.slug, 'clio-5');
});
// models_test.dart'a
expect(b.vehicle.bodyType, 'hatchback');
expect(b.categoriesIn('tamir').map((c) => c.slug).first, 'tamir-motor');
expect(b.categoriesIn('bakim').length, 4);
```

- [ ] **Step 2: Çalıştır, başarısız olduğunu gör** — `flutter test test/core` · Expected: derleme hatası.
- [ ] **Step 3: Yaz.** Plaka için regex: `^(0[1-9]|[1-7][0-9]|8[01])([A-Z]{1,3})(\d{2,4})$`. Boşluklar silinir ve metin büyük harfe çevrilir. Ardından harf/rakam sayısı kuralı ayrıca kontrol edilir. Türkçe büyük harf dönüşümünde `i` → `I` olur; `İ` reddedilir.
- [ ] **Step 4: Çalıştır, geçtiğini gör.**
- [ ] **Step 5: Commit** — `git commit -m "feat(app): plaka, kilometre ve yıl seçenekleri"`

---

### Task 3: Garaj — çoklu araç ve aktif araç

**Files:**
- Create: `app/lib/data/garage.dart`
- Modify: `app/lib/data/providers.dart`, `app/lib/data/settings_store.dart`, `docs/privacy-policy.md`
- Test: `app/test/data/garage_test.dart`

**Interfaces:**
- Produces:
  - `class VehicleProfile`:
    - Alanlar: `id` (String), `engineSlug`, `brand`, `model`, `generation`, `year` (int), `engineName`, `bodyType`, `km` (int), `kmUpdatedAt` (DateTime), `plate` (String?).
    - Metotlar: `toJson`, `fromJson`, `copyWith({int? km, DateTime? kmUpdatedAt})`.
    - Getter'lar: `String get title` → `'Renault Clio 5 · 1.5 dCi 100 hp'`; `String get subtitle` → `'2021 · 123.456 km'`.
  - `class GarageState { final List<VehicleProfile> vehicles; final String? activeId; VehicleProfile? get active; }`:
    - `active` önce `activeId` ile eşleşen aracı döner.
    - `activeId` boşsa ya da eşleşmiyorsa listenin ilk aracını döner.
    - Liste boşsa `null` döner.
  - `class GarageStore { Future<GarageState> load(); Future<void> save(GarageState s); }`:
    - SharedPreferences anahtarları: `garage_v1` (JSON liste) ve `garage_active_v1`.
    - JSON bozuksa boş garaj döner.
  - `garageProvider = AsyncNotifierProvider<Garage, GarageState>`. Notifier metotları:
    - `Future<void> add(VehicleProfile v)`: aracı ekler ve aktif yapar.
    - `Future<void> remove(String id)`
    - `Future<void> setActive(String id)`
    - `Future<void> updateKm(String id, int km)`: `kmUpdatedAt = now` olur.
  - `activeVehicleProvider = Provider<VehicleProfile?>`: `garageProvider`'ın `active` değeri.
  - `bundleProvider` artık `activeVehicleProvider?.engineSlug` değerine göre yüklenir.
  - `selectedEngineProvider` kaldırılır.
  - `SettingsStore`: `disclaimer_v1` → `agreement_v1` anahtarına geçilir. Eski anahtar okunmaz, henüz yayında kullanıcı yok.
  - `disclaimerAcceptedProvider` → `agreementAcceptedProvider` olarak yeniden adlandırılır. Metodu aynı: `accept()`.
- `id` üretimi: `DateTime.now().microsecondsSinceEpoch.toString()`.

- [ ] **Step 1: Başarısız testleri yaz** — `garage_test.dart` (`SharedPreferences.setMockInitialValues` ve `ProviderContainer(retry: (_, _) => null)` ile):
  - `ekle → aktif olur ve kalıcıdır` (yeni bir container aynı veriyi okur)
  - `iki araç: setActive ikinciyi aktif yapar`
  - `aktif araç silinince ilk kalan aktif olur; son araç silinince active null`
  - `updateKm km'yi ve tarihi günceller, diğer alanlar aynı kalır`
  - `bozuk garage_v1 JSON → boş garaj` (`setMockInitialValues({'garage_v1': '{bozuk'})`)
  - `title/subtitle biçimi` (`subtitle` → `'2021 · 123.456 km'`)
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör.**
- [ ] **Step 3: Yaz.** `docs/privacy-policy.md`'ye şu madde eklenir: "Araç bilgileri, kilometre ve (girerseniz) plaka yalnızca cihazınızda saklanır; sunucuya gönderilmez. Aracı sildiğinizde bu bilgiler de silinir."
- [ ] **Step 4: Çalıştır, geçtiğini gör.** Eski ekranlar (`home_page`, `vehicle_select_page`, `disclaimer_page`) yeni sağlayıcılara uyacak en küçük değişiklikle derlenir halde tutulur (örneğin `selectedEngineProvider` yerine `activeVehicleProvider`). Bu ekranlar Task 5–7'de silinir. Run: `flutter analyze && flutter test test/data test/core` · Expected: analiz temiz, testler geçer.
- [ ] **Step 5: Commit** — `git commit -m "feat(app): çoklu araçlı garaj"`

---

### Task 4: Tema ve ortak görsel öğeler

**Files:**
- Create: `app/lib/ui/theme.dart`, `risk_badge.dart`, `plate_badge.dart`, `vehicle_silhouette.dart`, `readable_text.dart`, `step_visual.dart`, `app/assets/silhouettes/*.svg`
- Modify: `app/pubspec.yaml` (`flutter pub add flutter_svg lottie`, `assets/silhouettes/` kaydı)
- Test: `app/test/ui/ui_test.dart`

**Interfaces:**
- Produces:
  - `ThemeData buildLightTheme()`, `ThemeData buildDarkTheme()`:
    - Material 3, `ColorScheme.fromSeed(#2563EB)`.
    - Açık temada `scaffoldBackgroundColor #F6F8FB`.
    - Kartlar: `CardThemeData(elevation 0, radius 20, surfaceTint yok, ince kenarlık outlineVariant)`.
    - `FilledButton` yüksekliği 52.
    - `pageTransitionsTheme`: Android için `FadeForwardsPageTransitionsBuilder`.
  - `RiskBadge({required int difficulty, bool compact = false})`:
    - Renkli nokta + etiket (Global Constraints'teki renk ve metinler).
    - `compact` true ise yalnızca nokta gösterilir ve `Semantics(label: etiket)` ile sarılır.
  - `PlateBadge({required String plate})`: Beyaz zemin, sol kenarda mavi `TR` şeridi, siyah kalın tek aralıklı metin.
  - `VehicleSilhouette({required String bodyType, double height = 140})`:
    - `SvgPicture.asset('assets/silhouettes/$tip.svg')`. Bilinmeyen tip `hatchback` sayılır.
    - `Hero(tag: 'vehicle-silhouette')` ile sarılır.
    - `Semantics(label: 'Araç silüeti')`.
  - `ReadableText(String md)`: `**kalın**` işaretlerini kalına çevirir. Diğer markdown düz metin kalır. Yazı boyutu `bodyLarge` (17 sp), satır yüksekliği 1.5.
  - `StepVisual({MediaRef? media, required String supabaseUrl})`:
    - `lottie` → `Lottie.network`; `svg` → `SvgPicture.network`; `photo` → `Image.network`.
    - URL: `'$supabaseUrl/storage/v1/object/public/media/${media.path}'`.
    - Medya yoksa ya da yükleme hatası olursa `_PlaceholderAnimation` gösterilir: yavaşça nefes alan (ölçek 0.97↔1.0, 1,6 sn) gri silüet ve ortasında bir anahtar simgesi.
- Silüet SVG'leri: 400×160 `viewBox`, düz siyah (`#111`) dolgu, iki tekerlek boşluğu. Gerçek bir modelin karakteristik çizgileri (ızgara, far biçimi) çizilmez.

- [ ] **Step 1: Başarısız testleri yaz** — `ui_test.dart`:
  - `RiskBadge 1/2/3 doğru etiket ve renk` (`find.text('Risksiz')`; `Container` dekorasyon rengi `Color(0xFF16A34A)`)
  - `PlateBadge plakayı ve TR'yi gösterir`
  - `VehicleSilhouette bilinmeyen tip için hatchback dosyasını kullanır` (`SvgPicture` widget'ının `bytesLoader` anahtarı `assets/silhouettes/hatchback.svg` içerir)
  - `ReadableText **kalın** parçayı kalın yazar` (`RichText` içinde `FontWeight.w700` olan `TextSpan` metni `'düz bir zemine'`)
  - `StepVisual medya yoksa yer tutucu gösterir` (`find.byKey(const Key('step-placeholder'))`)
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör.**
- [ ] **Step 3: Yaz** ve `main`/`app.dart` içinde `theme: buildLightTheme(), darkTheme: buildDarkTheme(), themeMode: ThemeMode.system` olarak ayarla.
- [ ] **Step 4: Çalıştır, geçtiğini gör.**
- [ ] **Step 5: Commit** — `git commit -m "feat(app): açık tema ve ortak görsel öğeler"`

---

### Task 5: Karşılama ve sözleşme, yeni yönlendirme

**Files:**
- Create: `app/lib/features/onboarding/welcome_page.dart`, `agreement_page.dart`
- Delete: `app/lib/features/onboarding/disclaimer_page.dart`
- Modify: `app/lib/app.dart`, `app/test/support/app_harness.dart`
- Test: `app/test/features/onboarding_flow_test.dart` (yeniden yazılır)

**Interfaces:**
- Consumes: `agreementAcceptedProvider`, `garageProvider` (Task 3).
- Produces: Rotalar ve yönlendirme kuralı (Dosya Yapısı bölümünde). `pumpApp(..., prefs:)` aynı kalır.

**Ekranlar:**
- **Karşılama:**
  - Yumuşak mavi→beyaz dikey gradyan üzerinde hatchback silüeti (Hero) yer alır.
  - Başlık `Aracını tanı, bakımını kendin yap` ve alt metin `Basit bakım ve arıza rehberi. Riskli işler için ne zaman ustaya gitmen gerektiğini de söyler.`
  - Altta tam genişlikte `Başla` tuşu → `/agreement`.
  - Öğeler 120 ms arayla aşağıdan yukarı kayarak belirir.
- **Sözleşme:**
  - Başlık `Kullanıcı sözleşmesi`.
  - 4 madde: önceki `disclaimerItems` metinleri. Beşinci madde: `Plaka ve kilometre bilgilerim yalnızca bu cihazda saklanır.`
  - Her madde bir `CheckboxListTile`'dır. Altta `Tümünü onaylıyorum` tuşu var; hepsi işaretlenmeden pasif kalır.
  - Tuşa basılınca onay kaydedilir ve yönlendirici `/vehicle/add`'e götürür.
  - Geri tuşu `/welcome`'a döner ve işaretler kaydedilmez.

- [ ] **Step 1: Başarısız testleri yaz**
  - `ilk açılışta karşılama → Başla → sözleşme`
  - `madde işaretlenmeden onay tuşu pasif; 4/5 işaretliyken de pasif; 5/5 işaretlenince aktif` (`tester.widget<FilledButton>(...).onPressed` null / null değil)
  - `onay sonrası araç ekleme ekranı açılır` (`find.text('Araç ekle')`)
  - `sözleşmeden geri dönüp uygulama yeniden açılınca yine karşılama görünür` (onay kaydedilmemiş)
  - `onaylı ve garajı dolu kullanıcı doğrudan araç ana ekranına gelir` (`prefs` içine `agreement_v1: true` ve tek araçlı `garage_v1` JSON'u)
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör.**
- [ ] **Step 3: Yaz.**
- [ ] **Step 4: Çalıştır, geçtiğini gör.**
- [ ] **Step 5: Commit** — `git commit -m "feat(app): karşılama ekranı ve işaretlemeli sözleşme"`

---

### Task 6: Araç ekle ve Garaj sayfaları

**Files:**
- Create: `app/lib/features/garage/vehicle_add_page.dart`, `garage_page.dart`
- Delete: `app/lib/features/vehicle_select/vehicle_select_page.dart`
- Test: `app/test/features/vehicle_add_test.dart`, `app/test/features/garage_page_test.dart`

**Interfaces:**
- Consumes: `catalogProvider`, `yearOptionsFor`, `normalizePlate`, `parseKm`, `garageProvider.notifier.add/remove/setActive`.

**Araç ekle ekranı** (başlık `Araç ekle`), yukarıdan aşağıya:
1. `DropdownMenu` alanları: `Marka`, `Model`, `Yıl`, `Motor`.
   - Her alan bir öncekinden seçim yapılmadan pasiftir.
   - Bir üst seçim değişince alttaki seçimler sıfırlanır.
2. `Kilometre` alanı: sayısal klavye, zorunlu, hata metni `Geçerli bir kilometre girin`.
3. `Plaka (isteğe bağlı)` alanı: büyük harf klavye, ipucu `Örn. 34 AG 4560`, hata metni `Plaka biçimi geçersiz`.
4. `Kaydet` tuşu: tüm zorunlu alanlar geçerli olana kadar pasif.
   - Kaydedince `VehicleProfile` oluşturulur: `bodyType = generation.bodyTypes.first ?? 'hatchback'`, `plate = normalizePlate(...)`.
   - Ardından `add()` çağrılır ve `context.go('/')` ile ana ekrana gidilir.
5. Katalog yüklenemezse `RetryView` gösterilir.
6. Garajda en az bir araç varsa AppBar'da geri tuşu olur. Garaj boşsa geri tuşu yoktur.

**Garaj ekranı** (`/garage`, başlık `Araçlarım`):
- Kartlar silüet küçük resmi, `title`, `subtitle` ve varsa `PlateBadge` içerir. Aktif araçta `Aktif` çipi vardır.
- Karta dokununca o araç aktif olur ve `/` açılır.
- Her kartta `Sil` simge tuşu vardır. Onay diyaloğu: `Bu aracı silmek istiyor musunuz?` → `Sil` / `Vazgeç`.
- FAB `Araç ekle` → `/vehicle/add`.

- [ ] **Step 1: Başarısız testleri yaz**
  - `Clio 5 seçilir, km '45.000', plaka '34ag4560' → kaydet → ana ekranda 'Renault Clio 5 · 1.5 dCi 100 hp' ve '34 AG 4560'`
  - `plaka boş bırakılabilir`
  - `geçersiz plaka '06 A 123' → hata metni, Kaydet pasif`
  - `km boş → Kaydet pasif`
  - `marka değişince model/yıl/motor sıfırlanır ve Kaydet pasifleşir` (testte ikinci marka için fixture katalog genişletilir: `catalog.json`'a programatik olarak `Fiat > Egea` eklenir)
  - `garaj: aktif araç silinince kalan aktif olur; son araç silinince araç ekleme ekranı açılır`
  - `garaj: başka araca dokununca o aktif olur`
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör.**
- [ ] **Step 3: Yaz.**
- [ ] **Step 4: Çalıştır, geçtiğini gör.**
- [ ] **Step 5: Commit** — `git commit -m "feat(app): araç ekleme ve garaj"`

---

### Task 7: Araç ana ekranı

**Files:**
- Create: `app/lib/features/vehicle_home/vehicle_home_page.dart`, `km_update_dialog.dart`
- Delete: `app/lib/features/home/home_page.dart`
- Modify: `app/lib/features/ads/banner_slot.dart` (yalnızca yorum), `app/test/features/banner_slot_test.dart` (yeni akışa göre)
- Test: `app/test/features/vehicle_home_test.dart`

**Interfaces:**
- Consumes: `activeVehicleProvider`, `bundleProvider`, `garageProvider.notifier.updateKm`, `adsServiceProvider`.

**Ekran:**
- **AppBar:**
  - Solda uygulama adı.
  - Sağda `Araçlarım` (tooltip) → `/garage`.
  - Gerekirse `Diğer` menüsünde `Reklam tercihleri` (önceki davranış korunur).
- **Gövde:**
  - Üst kart: `VehicleSilhouette(bodyType)`, altında `title` (titleLarge) ve `year`.
  - Plaka varsa `PlateBadge` gösterilir.
  - Km satırı: `formatKm(km)` · `Son güncelleme: 09.12.2026` ve yanında `Güncelle` tuşu → `KmUpdateDialog`.
    - Diyalogdaki alan `parseKm` ile doğrulanır.
    - `Kaydet` → `updateKm`.
  - Altta iki büyük eş genişlikte tuş:
    - **Tamir:** `Icons.build_circle_outlined`, alt metin `Arıza, ışıklar, onarım`.
    - **Bakım:** `Icons.event_available_outlined`, alt metin `Periyodik kontroller`.
    - Tuşlar açık mavi ve açık yeşil gradyanlı, 28 px köşeli. Basınca 0.97 ölçeğine küçülür.
    - `/section/tamir` ve `/section/bakim` sayfalarını açar.
- **Alt:** `BannerSlot`.
- **Hata durumları:**
  - Paket indirilemezse araç kartı (silüet, bilgiler, km) görünür kalır; Tamir/Bakım tuşlarının yerinde `RetryView` çıkar.
  - `EngineNotFoundException` → `Bu aracın içeriği artık mevcut değil.` mesajı ve `Aracı sil` tuşu (`remove` → yönlendirici gereğini yapar).

- [ ] **Step 1: Başarısız testleri yaz**
  - `ana ekranda silüet, başlık, plaka ve km görünür`
  - `plaka yoksa PlateBadge yok`
  - `km güncelle: '50.500' → ekranda '50.500 km'; geçersiz '-1' → Kaydet pasif`
  - `Tamir tuşu /section/tamir açar (başlık 'Tamir'); Bakım → 'Bakım'`
  - `motor sunucudan kaldırıldıysa 'Aracı sil' görünür ve basınca araç ekleme açılır`
  - `banner_slot_test`: karşılama, sözleşme ve araç ekle ekranlarında `BannerSlot` yok; araç ana ekranında var.
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör.**
- [ ] **Step 3: Yaz.**
- [ ] **Step 4: Çalıştır, geçtiğini gör.**
- [ ] **Step 5: Commit** — `git commit -m "feat(app): silüetli araç ana ekranı"`

---

### Task 8: Tamir/Bakım sekmeleri ve işlem sayfası

**Files:**
- Create: `app/lib/features/section/section_page.dart`, `guide_page.dart`
- Test: `app/test/features/section_guide_test.dart`

**Interfaces:**
- Consumes: `bundleProvider`, `VehicleBundle.categoriesIn`, `guidesIn`, `RiskBadge`, `ReadableText`, `StepVisual`, `AppConfig.supabaseUrl`.
- Produces: `SectionPage({required String section})`. Kategori sekmesi içeriği, `tamir-uyari-isiklari` ve `tamir-ariza-tespiti` için Task 9'un `WarningLightList` / `SymptomList` widget'larını çağırır. Bu görevde o ikisi için `Placeholder` yerine `Yakında` metni gösterilir, Task 9 değiştirir.

**Bölüm sayfası:**
- Başlık `Tamir` ya da `Bakım`.
- `TabBar(isScrollable: true)` ile `categoriesIn(section)` sekmeleri.
- Her sekmede rehber kartları:
  - Sol tarafta `RiskBadge(compact: true)`.
  - `title` ve `summary` (2 satır).
  - Altta süre çipi (`10 dk`) ve `RiskBadge` etiketi.
- Kategori boşsa: `Bu bölüm için içerik hazırlanıyor.`

**İşlem sayfası** (`/guide/:slug`):
- Üstte büyük başlık ve `RiskBadge`.
- Süre, `Kendin yapabilirsin` / `Ustaya bırak` çipi (`diyAllowed`'a göre).
- `safetyNotes` varsa sarı zeminli `Güvenlik` kutusu.
- Alet ve parça çipleri.
- Adımlar: her biri bir kart.
  - Numara dairesi ve başlık.
  - `StepVisual`.
  - `ReadableText(bodyMd)`.
  - `warning` varsa kırmızı kenarlı uyarı satırı.
- Rehber pakette yoksa: `Rehber bulunamadı.`

- [ ] **Step 1: Başarısız testleri yaz**
  - `Bakım sekmeleri: 'Motor Bakım','Yağ Bakım','İç Aksam Bakım','Dış Aksam Bakım' sırasıyla`
  - `Tamir sekmeleri 7 adet, ilk 'Motor', son 'Arıza Tespiti'`
  - `Yağ Bakım sekmesinde 'Motor yağı seviye kontrolü' kartı ve 'Risksiz'`
  - `karta dokununca işlem sayfası: 5 adım başlığı, 'Güvenlik' kutusu, 'Temiz bez' çipi, adım 2 uyarısı 'Motor sıcaksa parçalara dokunmayın.'`
  - `boş kategori (Kozmetik) 'Bu bölüm için içerik hazırlanıyor.'`
  - `bilinmeyen slug → 'Rehber bulunamadı.'`
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör.**
- [ ] **Step 3: Yaz.**
- [ ] **Step 4: Çalıştır, geçtiğini gör.**
- [ ] **Step 5: Commit** — `git commit -m "feat(app): Tamir/Bakım sekmeleri ve işlem sayfası"`

---

### Task 9: Uyarı ışıkları ve arıza tespit akışı

**Files:**
- Create: `app/lib/features/tamir/warning_light_page.dart`, `diagnosis_page.dart`
- Modify: `app/lib/features/section/section_page.dart`
- Test: `app/test/features/tamir_test.dart`

**Interfaces:**
- Produces: `WarningLightList()`, `WarningLightPage({required String code})`, `SymptomList()`, `DiagnosisPage({required String slug})`.

**Uyarı ışıkları:**
- Liste kırmızı → sarı → yeşil/mavi sırasıyla gruplanır (`severity desc`). Her satırda renkli daire simgesi ve ad bulunur.
- Detay sayfası:
  - Büyük renkli simge.
  - `Ne anlama gelir?` → `meaning`.
  - `Ne yapmalıyım?` → `whatToDo`.
  - `canDrive` false ise kırmızı şerit `Sürmeye devam etmeyin`, true ise sarı şerit `Dikkatli sürebilirsiniz`.
  - `notes` varsa liste.
  - Bu sayfada reklam yok.

**Arıza tespiti:**
- Belirti listesi → `/diagnosis/:slug`.
- Akış:
  - Kök düğüm (`parentId == null`) `question` metnini gösterir. Çocukları `answerLabel` tuşlarıdır (`sort` sırasıyla).
  - Yaprakta (çocuğu olmayan düğüm) `checkText` gösterilir.
  - `resultGuide` varsa `Rehberi aç` tuşu → `/guide/:slug`.
  - `escalate` ise kırmızı kutu `Ustaya gidin` ve altında **Ustaya söyleyecekleriniz** başlığıyla `handover` maddeleri (etiket + ipucu).
  - Escalate olmayan yaprakta da handover listesi `Ustaya giderseniz söyleyin` başlığıyla gösterilir.
  - `Baştan başla` tuşu kök düğüme döner.

- [ ] **Step 1: Başarısız testleri yaz**
  - `Uyarı Işıkları sekmesi: ilk satır 'Yağ basıncı uyarısı'`
  - `ışık detayı: 'Sürmeye devam etmeyin' ve what_to_do metni`
  - `arıza: 'Yağ uyarı ışığı yandı' → soru görünür → 'Evet' → 'Ustaya gidin' ve 3 handover maddesi`
  - `arıza: 'Hayır, kısa süre yanıp söndü' → check metni 'ustaya' içerir ve 'Rehberi aç' → işlem sayfası`
  - `Baştan başla kök soruya döner`
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör.**
- [ ] **Step 3: Yaz.**
- [ ] **Step 4: Çalıştır, geçtiğini gör + tam doğrulama** — `flutter analyze && flutter test && flutter build appbundle --release --dart-define=SUPABASE_URL=https://piagwjkicetmveipjvhx.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_placeholder` · Expected: üçü de başarılı.
- [ ] **Step 5: Ekran görüntüleri** — Görüntüler emülatör yerine widget testlerinden alınır: `test/screenshots/screenshots_test.dart`, `matchesGoldenFile('../../../docs/screenshots/<ad>.png')`.
  - Testler varsayılan olarak kutu font kullandığından, test başında Flutter'ın `bin/cache/artifacts/material_fonts/Roboto-*.ttf` ve `MaterialIcons-Regular.otf` dosyaları `FontLoader` ile yüklenir.
  - Ekran boyutu 1080×2340, `devicePixelRatio` 3.
  - Görüntüsü alınacak ekranlar: karşılama, sözleşme, araç ekle, ana ekran, Bakım sekmesi, işlem sayfası, arıza akışı.
  - Üretme komutu: `flutter test --update-goldens test/screenshots`. Bu test normal `flutter test` çalıştırmasında `@Tags(['screenshots'])` ile atlanır (`dart_test.yaml`: `tags: screenshots: skip: true` yerine `flutter test --exclude-tags screenshots` varsayılan komut olur).
  - Görüntüler kullanıcıya gösterilir.
- [ ] **Step 6: Commit** — `git commit -m "feat(app): uyarı ışıkları ve arıza tespit akışı"`

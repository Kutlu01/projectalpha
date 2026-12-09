# Backend ve Uygulama Temeli — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Supabase veritabanı (şema, güvenlik kuralları, içerik RPC'leri, örnek veri) ve Google Play'e uygun Flutter Android uygulama iskeleti kurulur: ilk açılışta feragatname, araç seçimi, internetsiz araç paketi ve kategori ana sayfası, reklam onayı ve test reklamı.

**Architecture:** İçerik Supabase PostgreSQL'de durur. Okuma yalnızca RLS kurallarıyla korunan iki RPC üzerinden yapılır: `get_catalog()` araç ağacını, `get_vehicle_bundle(slug)` bir motorun tüm içeriğini tek JSON olarak döndürür. Uygulama bu JSON'ları dosyaya kaydedip internetsiz okur. Yeni indirme ancak `get_content_release()` sayısı arttığında yapılır.

**Tech Stack:** PostgreSQL 16 + pgTAP (testler), Supabase CLI 3.x (migration biçimi), Flutter 3.50 / Dart 3.14, `supabase_flutter`, `flutter_riverpod`, `go_router`, `shared_preferences`, `path_provider`, `google_mobile_ads`.

**Spec:** `docs/superpowers/specs/2026-12-09-projectalpha-design.md`

**Tasarımdan bilinçli sapmalar (spec'teki hedefleri değiştirmez):**
- Spec'teki "Edge Function araç paketi" yerine bir **PostgreSQL RPC** kullanılır. Aynı işi görür, ayrı bir çalışma zamanı gerektirmez ve RLS'i otomatik uygular.
- Spec'teki "yerel SQLite (drift)" yerine **JSON dosya önbelleği** kullanılır. İçerik salt okunur ve araç başına tek pakettir, sorgu gerekmez. İleride arama özelliği eklenirse SQLite'a geçilir.
- Görsellerin internetsiz önbelleğe alınması ve rehber/uyarı ışığı/arıza tespiti ekranları **bu planın kapsamı dışında**, sonraki planda ele alınacak.

## Global Constraints

- Android: `minSdk 24`, `targetSdk 36`, `compileSdk 36`, NDK `28.2.13676358` (Flutter 3.50 varsayılanları).
- `applicationId`: **`com.kutlu.projectalpha`** — yayından sonra değiştirilemez, uygulamaya başlamadan önce kullanıcıya teyit ettirilir.
- Uygulama görünen adı (`android:label`): `ProjectAlpha` (geçici; marka adı ve logo kullanılmaz).
- Kullanıcı hesabı yok. Kişisel veri toplanmaz. Saklanan tek şeyler: seçili motor slug'ı, feragatname onayı, önbellek dosyaları.
- Kullanıcıya görünen tüm metinler Türkçe.
- Reklamlar yalnızca Google test kimlikleriyle: App ID `ca-app-pub-3940256099942544~3347511713`, banner `ca-app-pub-3940256099942544/6300978111`. Feragatname, araç seçimi ve "kırmızı uyarı" ekranlarında reklam yok.
- Kategori slug'ları ve sırası sabit: `motor-bakim`, `uyari-isiklari`, `ekran-multimedya`, `lastik`, `genel-bilgi`, `ariza-tespiti`, `ustaya-soyle`.
- `guide.difficulty`: 1 = Kolay, 2 = Orta, 3 = Ustaya bırak. `guide.status` ∈ `draft | review | published`.
- Anonim istemci (`anon` rolü) hiçbir tabloya yazamaz. Yalnızca `published` durumundaki rehberleri ve bunlara bağlı satırları okuyabilir.
- Gizli bilgiler (Supabase URL/anon key, keystore şifreleri) repoya girmez. `--dart-define` ve `android/key.properties` (gitignore'da) ile verilir.

## Review Focus

1. **İlk açılışta internet yok** (önbellekte katalog yok): uygulama çökmez ve boş ekran göstermez. "İnternet bağlantısı gerekiyor" mesajı ve "Tekrar dene" düğmesi çıkar. → Task 8 ve 9'daki testler.
2. **Yarım yazılmış ya da bozuk paket dosyası** (yazma sırasında uygulama kapanmış): dosya geçici adla yazılıp sonra yeniden adlandırılır. Bozuk dosya okunursa yok sayılır ve yeniden indirilir. → Task 8 testi.
3. **Seçili motor katalogdan kalkmış**: uygulama çökmez, kullanıcıyı araç seçimine geri gönderir. → Task 8 ve 9'daki testler.
4. **Taslak rehberin RPC üzerinden sızması** (`security definer` hatası ya da eksik filtre): `anon` olarak çağrılan paket yalnızca `published` rehberleri içerir. → Task 4 testi.
5. **Bir rehber araca birden fazla kapsamdan bağlı** (örneğin hem `engine_family` hem `model`): pakette bir kez görünür. Arıza tespitindeki `result_guide`, bu araca uygulanmayan bir rehberi göstermez. → Task 4 testi.

---

## Dosya Yapısı

```
supabase/
  config.toml                         # supabase init çıktısı
  migrations/
    20261209000001_vehicle_tree.sql   # brand, model, generation, engine_family, engine, category, media, tool
    20261209000002_content.sql        # guide*, spec, warning_light*, symptom, diag_node, handover_item, content_release
    20261209000003_rls.sql            # RLS + politikalar
    20261209000004_rpc.sql            # applicable_guide_ids, get_catalog, get_vehicle_bundle, get_content_release
  seed.sql                            # 7 kategori + Clio 5 1.5 dCi örneği
  tests/
    000_bootstrap.sql                 # (yalnızca yerel test) Supabase rollerini taklit eder
    001_vehicle_tree.test.sql
    002_content.test.sql
    003_rls.test.sql
    004_rpc.test.sql
    005_seed.test.sql
scripts/
  test_db.sh                          # temiz test DB kur, migration+seed uygula, pg_prove çalıştır
  export_fixtures.sh                  # seed'den Flutter test fixture JSON'ları üretir
app/                                  # Flutter projesi
  lib/
    main.dart
    app.dart                          # MaterialApp.router, tema, router
    core/config.dart                  # dart-define okuma
    core/models/catalog.dart
    core/models/vehicle_bundle.dart
    data/content_api.dart             # ContentApi arayüzü + SupabaseContentApi
    data/content_store.dart           # atomik dosya önbelleği
    data/settings_store.dart          # SharedPreferences sarmalayıcı
    data/content_repository.dart      # senkronizasyon mantığı
    data/providers.dart               # Riverpod sağlayıcıları
    features/onboarding/disclaimer_page.dart
    features/vehicle_select/vehicle_select_page.dart
    features/home/home_page.dart
    features/ads/ads_service.dart
    features/ads/banner_slot.dart
  test/
    fixtures/catalog.json
    fixtures/bundle_clio5_15dci.json
    core/models_test.dart
    data/content_store_test.dart
    data/content_repository_test.dart
    features/onboarding_flow_test.dart
    features/banner_slot_test.dart
    support/fakes.dart
  android/app/build.gradle.kts
  android/app/src/main/AndroidManifest.xml
docs/privacy-policy.md
```

---

### Task 1: Veritabanı test altyapısı ve araç ağacı tabloları

**Files:**
- Create: `supabase/config.toml` (`npx supabase init` ile)
- Create: `supabase/tests/000_bootstrap.sql`, `scripts/test_db.sh`
- Create: `supabase/migrations/20261209000001_vehicle_tree.sql`
- Test: `supabase/tests/001_vehicle_tree.test.sql`

**Interfaces:**
- Produces: `scripts/test_db.sh` — çıkış kodu 0 = tüm testler geçti. Tablolar: `brand, model, generation, engine_family, engine, category, media, tool` (sütunlar aşağıda).

- [ ] **Step 1: Bağımlılıkları kur ve Supabase klasörünü oluştur**

```bash
apt-get install -y postgresql-16-pgtap libtap-parser-sourcehandler-pgtap-perl
cd /home/user/projectalpha && npx -y supabase init
```
Beklenen: `supabase/config.toml` oluşur, `which pg_prove` bir yol döndürür.

> Not: `test_db.sh` seed'i testlerden **önce** uygular. Bu yüzden her test yalnızca kendi eklediği satırlara (kendi slug'larına) göre filtreleme yapar ve kendi `begin … rollback` bloğunda çalışır.

- [ ] **Step 2: `scripts/test_db.sh` ve bootstrap dosyasını yaz**

`test_db.sh`: `pg_ctlcluster 16 main start` (zaten çalışıyorsa hata yok sayılır). `runuser -u postgres` ile `projectalpha_test` veritabanını düşürüp yeniden oluşturur. Sırasıyla `supabase/tests/000_bootstrap.sql`, `supabase/migrations/*.sql` (ad sırasıyla), `supabase/seed.sql` (varsa) uygulanır, hepsi `ON_ERROR_STOP=1` ile. Ardından `pg_prove -d projectalpha_test supabase/tests/*.test.sql` çalışır.

`000_bootstrap.sql` Supabase ortamını taklit eder:
```sql
create extension if not exists pgtap;
do $$ begin
  create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
exception when duplicate_object then null; end $$;
grant usage on schema public to anon, authenticated, service_role;
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
alter default privileges in schema public grant execute on functions to anon, authenticated, service_role;
```
(Gerçek Supabase'de bu izinler zaten bu şekilde verilidir. Bu yüzden asıl kısıtlama RLS ile yapılır.)

- [ ] **Step 3: Başarısız testi yaz** — `001_vehicle_tree.test.sql`

```sql
begin; select plan(9);
select has_table('brand'); select has_table('model'); select has_table('generation');
select has_table('engine_family'); select has_table('engine'); select has_table('category');
select has_table('media'); select has_table('tool');
select throws_ok(
  $$insert into brand(slug,name) values ('test-marka','A'),('test-marka','B')$$,
  '23505', null, 'brand.slug benzersiz');
select * from finish(); rollback;
```

- [ ] **Step 4: Çalıştır, başarısız olduğunu gör**

Run: `bash scripts/test_db.sh` · Expected: `has_table('brand')` FAIL.

- [ ] **Step 5: Migration'ı yaz** — `20261209000001_vehicle_tree.sql`

Tüm kimlikler `bigint generated always as identity primary key`. Tüm tablolarda `created_at`/`updated_at timestamptz not null default now()` bulunur.

```sql
brand        (id, slug text unique not null, name text not null, sort int not null default 0)
model        (id, brand_id → brand on delete cascade, slug text not null, name text not null, sort int default 0, unique(brand_id, slug))
generation   (id, model_id → model cascade, slug text not null, name text not null,
              year_from int not null, year_to int null, body_types text[] not null default '{}', unique(model_id, slug))
engine_family(id, code text unique not null, name text not null,
              fuel text not null check (fuel in ('benzin','dizel','hibrit','elektrik','lpg')))
engine       (id, generation_id → generation cascade, engine_family_id → engine_family restrict,
              slug text unique not null,          -- küresel benzersiz, örn. 'renault-clio-5-15dci-100'
              display_name text not null, power_hp int, transmission text check (transmission in ('manuel','otomatik','cvt','edc')))
category     (id, slug text unique not null, name text not null, icon text not null, sort int not null)
media        (id, kind text not null check (kind in ('svg','lottie','photo')), path text unique not null,
              width int, height int, alt_text text not null, license text not null, credit text)
tool         (id, name text unique not null, icon text)
```

- [ ] **Step 6: Testleri çalıştır, geçtiğini gör**

Run: `bash scripts/test_db.sh` · Expected: `001_vehicle_tree.test.sql .. ok`, `All tests successful.`

- [ ] **Step 7: Commit**

```bash
git add supabase scripts && git commit -m "feat(db): test altyapısı ve araç ağacı tabloları"
```

---

### Task 2: İçerik tabloları

**Files:**
- Create: `supabase/migrations/20261209000002_content.sql`
- Test: `supabase/tests/002_content.test.sql`

**Interfaces:**
- Consumes: Task 1 tabloları.
- Produces: aşağıdaki tablolar ve `content_release` sayacı.

```sql
guide (id, slug text unique not null, category_id → category restrict, title text not null, summary text not null,
       difficulty smallint not null check (difficulty between 1 and 3), duration_min int not null check (duration_min > 0),
       diy_allowed bool not null, safety_notes text, status text not null default 'draft'
       check (status in ('draft','review','published')), version int not null default 1)
guide_step (id, guide_id → guide cascade, step_no int not null, title text not null, body_md text not null,
            media_id → media set null, warning text, unique(guide_id, step_no))
guide_tool (guide_id → guide cascade, tool_id → tool restrict, note text, primary key(guide_id, tool_id))
guide_part (id, guide_id → guide cascade, part_type text not null, spec text not null, quantity text)
guide_applicability (guide_id → guide cascade,
       scope text not null check (scope in ('all','brand','model','generation','engine','engine_family')),
       scope_id bigint null, check ((scope = 'all') = (scope_id is null)),
       unique nulls not distinct (guide_id, scope, scope_id))
spec (id, engine_id → engine cascade, key text not null, value text not null, unit text, source_note text, unique(engine_id, key))
warning_light (id, iso_code text unique not null, name text not null,
       color text not null check (color in ('kirmizi','sari','yesil','mavi')),
       severity smallint not null check (severity between 1 and 3),   -- 3 = hemen dur
       meaning text not null, what_to_do text not null, can_drive bool not null, svg_media_id → media set null)
warning_light_variant (id, warning_light_id → warning_light cascade, scope text not null (aynı check, 'all' hariç),
       scope_id bigint not null, note text not null)
symptom (id, slug text unique not null, title text not null, category_id → category restrict)
diag_node (id, symptom_id → symptom cascade, parent_id → diag_node cascade null, sort int not null default 0,
       question text, answer_label text, check_text text, result_guide_id → guide set null, escalate bool not null default false)
handover_item (id, symptom_id → symptom null cascade, label text not null, hint text, sort int not null default 0)
content_release (id bigint generated always as identity primary key, note text, published_at timestamptz not null default now())
```

- [ ] **Step 1: Başarısız testi yaz** — `002_content.test.sql`

```sql
begin; select plan(6);
select has_table('guide'); select has_table('guide_applicability'); select has_table('diag_node');
select has_table('content_release');
-- yardımcı: tek bir kategori ve rehber
insert into category(slug,name,icon,sort) values ('t','T','x',1);
insert into guide(slug,category_id,title,summary,difficulty,duration_min,diy_allowed)
  values ('g', (select id from category where slug='t'), 'G','S',1,5,true);
select throws_ok($$insert into guide_applicability(guide_id,scope,scope_id)
  values ((select id from guide where slug='g'),'all',5)$$, '23514', null, 'all kapsamı scope_id almaz');
select throws_ok($$insert into guide(slug,category_id,title,summary,difficulty,duration_min,diy_allowed)
  values ('g2',(select id from category where slug='t'),'G','S',4,5,true)$$, '23514', null, 'zorluk 1-3');
select * from finish(); rollback;
```

- [ ] **Step 2: Çalıştır, başarısız olduğunu gör** — `bash scripts/test_db.sh` · Expected: `has_table('guide')` FAIL.
- [ ] **Step 3: Migration'ı yaz** (yukarıdaki tanımlar).
- [ ] **Step 4: Çalıştır, geçtiğini gör** — Expected: `All tests successful.`
- [ ] **Step 5: Commit** — `git commit -m "feat(db): içerik tabloları"`

---

### Task 3: Satır düzeyi güvenlik (RLS)

**Files:**
- Create: `supabase/migrations/20261209000003_rls.sql`
- Test: `supabase/tests/003_rls.test.sql`

**Interfaces:**
- Produces: `anon`/`authenticated` için yalnızca `select` politikaları, yazma politikası yok. Editörler Supabase Studio'yu service role ile kullanır.

Kurallar: Task 1–2'deki **her** tabloda `enable row level security` açılır. `guide` için politika: `using (status = 'published')`. `guide_step`, `guide_tool`, `guide_part`, `guide_applicability` için politika: `using (exists (select 1 from guide g where g.id = guide_id and g.status = 'published'))`. Diğer tüm tablolar için `using (true)`. Politikalar `to anon, authenticated` olarak tanımlanır.

- [ ] **Step 1: Başarısız testi yaz** — `003_rls.test.sql`

```sql
begin; select plan(5);
insert into category(slug,name,icon,sort) values ('t','T','x',1);
insert into guide(slug,category_id,title,summary,difficulty,duration_min,diy_allowed,status) values
  ('pub',(select id from category where slug='t'),'P','S',1,5,true,'published'),
  ('drf',(select id from category where slug='t'),'D','S',1,5,true,'draft');
insert into guide_step(guide_id,step_no,title,body_md) select id,1,'a','b' from guide;
set local role anon;
select results_eq($$select slug from guide where slug in ('pub','drf') order by slug$$, $$values ('pub')$$, 'anon yalnız yayındakini görür');
select is((select count(*)::int from guide_step s join guide g on g.id = s.guide_id where g.slug in ('pub','drf')), 1, 'taslağın adımları gizli');
select is((select count(*)::int from category where slug='t'), 1, 'kategori herkese açık');
select throws_ok($$insert into brand(slug,name) values ('x','X')$$, '42501', null, 'anon yazamaz');
select is_empty($$update guide set title='hack' returning id$$, 'anon güncelleyemez');
select * from finish(); rollback;
```

- [ ] **Step 2: Çalıştır, başarısız olduğunu gör** — Expected: ilk test 2 satır döndürdüğü için FAIL.
- [ ] **Step 3: Migration'ı yaz.**
- [ ] **Step 4: Çalıştır, geçtiğini gör.**
- [ ] **Step 5: Commit** — `git commit -m "feat(db): RLS politikaları"`

---

### Task 4: İçerik RPC'leri

**Files:**
- Create: `supabase/migrations/20261209000004_rpc.sql`
- Test: `supabase/tests/004_rpc.test.sql`

**Interfaces:**
- Produces (hepsi `language sql stable security invoker`, `grant execute to anon, authenticated`):
  - `applicable_guide_ids(p_engine_id bigint) returns setof bigint`: `scope='all'` olan rehberler ile motorun kendisine, motor ailesine, nesline, modeline ya da markasına bağlı rehberlerin `distinct` birleşimi.
  - `get_content_release() returns bigint`: `coalesce(max(id), 0)` from `content_release`.
  - `get_catalog() returns jsonb`: biçimi aşağıda. Her seviye `sort`'a, sonra `name`'e göre sıralanır; `generation` ise `year_from desc` ile sıralanır.
  - `get_vehicle_bundle(p_engine_slug text) returns jsonb`: biçimi aşağıda. Slug bulunamazsa `null` döner.

**JSON sözleşmesi (Flutter modelleri buna göre yazılır):**

```jsonc
// get_catalog()
{ "release": 3, "brands": [ { "slug": "renault", "name": "Renault", "models": [
  { "slug": "clio", "name": "Clio", "generations": [
    { "slug": "clio-5", "name": "Clio 5", "year_from": 2019, "year_to": null, "engines": [
      { "slug": "renault-clio-5-15dci-100", "display_name": "1.5 dCi 100 hp", "power_hp": 100,
        "transmission": "manuel", "fuel": "dizel" } ] } ] } ] } ] }

// get_vehicle_bundle('renault-clio-5-15dci-100')
{ "release": 3,
  "vehicle": { "brand": "Renault", "model": "Clio", "generation": "Clio 5", "year_from": 2019, "year_to": null,
               "engine": { "slug": "...", "display_name": "...", "power_hp": 100, "transmission": "manuel",
                           "fuel": "dizel", "family_code": "K9K" } },
  "categories": [ { "slug": "motor-bakim", "name": "Motor ve Bakım", "icon": "oil", "sort": 1 } ],
  "specs": [ { "key": "yag_kapasitesi", "value": "4.5", "unit": "L" } ],
  "guides": [ { "slug": "...", "category": "motor-bakim", "title": "...", "summary": "...", "difficulty": 1,
                "duration_min": 10, "diy_allowed": true, "safety_notes": "...", "version": 1,
                "steps": [ { "step_no": 1, "title": "...", "body_md": "...", "warning": null,
                             "media": { "kind": "svg", "path": "...", "alt_text": "..." } } ],
                "tools": [ { "name": "Bez", "icon": null, "note": null } ],
                "parts": [ { "part_type": "Motor yağı", "spec": "5W-30 RN17", "quantity": "4,5 L" } ] } ],
  "warning_lights": [ { "iso_code": "...", "name": "...", "color": "kirmizi", "severity": 3, "meaning": "...",
                        "what_to_do": "...", "can_drive": false, "media": null, "notes": ["araca özel not"] } ],
  "symptoms": [ { "slug": "...", "title": "...", "category": "ariza-tespiti",
                  "nodes": [ { "id": 1, "parent_id": null, "sort": 0, "question": "...", "answer_label": null,
                               "check_text": null, "result_guide": "guide-slug-or-null", "escalate": false } ],
                  "handover": [ { "label": "...", "hint": "..." } ] } ] }
```
Kurallar: Diziler boşsa `[]` olur, asla `null` olmaz. `steps` `step_no` sırasıyla gelir. `warning_lights.notes` yalnızca bu araca uyan `warning_light_variant` notlarını içerir. `result_guide` yalnızca bu araca uygulanan **ve** okunabilir bir rehberse dolar, değilse `null` olur.

- [ ] **Step 1: Başarısız testi yaz** — `004_rpc.test.sql`

Testin başında bir test aracı kurulur: marka `b`, model `m`, nesil `g`, motor ailesi `F1`, motor `e1` (slug `b-m-g-e1`), ayrıca ikinci bir motor `e2` (farklı aile `F2`, aynı nesil). Rehberler şunlardır:
- `r-all` (kapsam all, yayında)
- `r-fam` (kapsam engine_family F1 **ve** kapsam model m, yayında)
- `r-e2` (kapsam engine e2, yayında)
- `r-draft` (kapsam all, taslak)

Ayrıca bir `symptom` ve ona bağlı iki düğüm vardır: biri `result_guide_id = r-e2`, diğeri `result_guide_id = r-all`.

```sql
select results_eq($$select g.slug from guide g where g.id in (select applicable_guide_ids(
  (select id from engine where slug='b-m-g-e1'))) order by 1$$,
  $$values ('r-all'),('r-draft'),('r-fam')$$, 'uygulanabilir rehberler (RLS öncesi, superuser)');
set local role anon;
select is(jsonb_array_length(get_vehicle_bundle('b-m-g-e1')->'guides'), 2, 'taslak yok, r-fam tek kez');
select ok(not (get_vehicle_bundle('b-m-g-e1')->'guides') @> '[{"slug":"r-e2"}]', 'başka motorun rehberi yok');
select is((select count(*)::int from jsonb_array_elements(get_vehicle_bundle('b-m-g-e1')->'symptoms'->0->'nodes') n
          where n->>'result_guide' is not null), 1, 'uygulanmayan result_guide null');
select is(get_vehicle_bundle('yok-boyle-motor'), null, 'bilinmeyen slug null');
select is(get_vehicle_bundle('b-m-g-e1')->'specs', '[]'::jsonb, 'boş dizi null değil');
select ok(jsonb_path_exists(get_catalog(), '$.brands[*].models[*].generations[*].engines[*] ? (@.slug == "b-m-g-e1")'), 'katalog');
select is(get_content_release(), (select coalesce(max(id),0) from content_release), 'release = max(id), boşsa 0');
```
(`select plan(8)` ile.)

- [ ] **Step 2: Çalıştır, başarısız olduğunu gör** — Expected: `function applicable_guide_ids does not exist`.
- [ ] **Step 3: Fonksiyonları yaz.** `jsonb_build_object` ve `coalesce(jsonb_agg(... order by ...), '[]'::jsonb)` kullanılır. `get_vehicle_bundle` içinde rehber listesi `guide` tablosundan okunur ve RLS taslakları otomatik eler. Bunun için fonksiyon `security invoker` olmalıdır.
- [ ] **Step 4: Çalıştır, geçtiğini gör.**
- [ ] **Step 5: Commit** — `git commit -m "feat(db): katalog ve araç paketi RPC'leri"`

---

### Task 5: Örnek veri ve Flutter fixture'ları

**Files:**
- Create: `supabase/seed.sql`, `scripts/export_fixtures.sh`
- Create: `app/test/fixtures/catalog.json`, `app/test/fixtures/bundle_clio5_15dci.json` (script üretir)
- Test: `supabase/tests/005_seed.test.sql`

**Interfaces:**
- Produces: motor slug'ı `renault-clio-5-15dci-100` ve iki fixture dosyası. Task 7–9 bu dosyaları kullanır.

Seed içeriği:
- 7 kategori (Global Constraints'teki slug ve sırayla). Adlar: Motor ve Bakım, Uyarı Işıkları, Ekran ve Multimedya, Lastik, Genel Bilgiler, Arıza Tespiti, Ustaya Söylenecekler.
- Araç: Renault > Clio > Clio 5 (2019–) > K9K 1.5 dCi 100 hp manuel.
- Teknik veri: `lastik_olcusu`.
- Bir yayında rehber: `motor-yagi-seviye-kontrolu` (zorluk 1, 10 dk, 5 adım, alet: bez). Kapsamı `engine_family K9K`.
- Bir taslak rehber.
- 3 uyarı ışığı: yağ basıncı (kırmızı, severity 3, can_drive false), motor arıza (sarı, 2), lastik basıncı (sarı, 2).
- 1 belirti: "Yağ uyarı ışığı yandı". Akışı 3 düğümlü olur ve sonucu ya yukarıdaki rehber ya da `escalate`. Belirtiye 3 `handover_item` bağlanır.
- 1 `content_release` satırı.

Seed metni genel ve güvenli bilgidir. Dosyanın başına `-- ÖRNEK VERİ: yayından önce usta tarafından doğrulanacak` notu eklenir. Bu araç için doğrulanmamış sayısal değerler (yağ kapasitesi gibi) seed'e girmez.

- [ ] **Step 1: Başarısız testi yaz** — `005_seed.test.sql`: `anon` rolüyle şunlar doğrulanır: `get_vehicle_bundle('renault-clio-5-15dci-100')->'guides'` uzunluğu 1, `->'categories'` uzunluğu 7, `->'warning_lights'` uzunluğu 3, `get_content_release() = 1` (`plan(4)`).
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör.**
- [ ] **Step 3: `seed.sql` dosyasını yaz.**
- [ ] **Step 4: Çalıştır, geçtiğini gör.**
- [ ] **Step 5: `scripts/export_fixtures.sh` dosyasını yaz ve çalıştır.** Script `test_db.sh`'in kurduğu DB'den `psql -At` ile şu iki çağrının sonucunu `jq .` ile biçimleyip fixture dosyalarına yazar: `set role anon; select get_catalog();` ve `select get_vehicle_bundle('renault-clio-5-15dci-100');`.
  Run: `bash scripts/test_db.sh && bash scripts/export_fixtures.sh && jq '.guides|length' app/test/fixtures/bundle_clio5_15dci.json` · Expected: `1`
- [ ] **Step 6: Commit** — `git commit -m "feat(db): örnek Clio 5 verisi ve fixture'lar"`

---

### Task 6: Flutter projesi ve Google Play'e uygun Android yapılandırması

**Files:**
- Create: `app/` (`flutter create`)
- Modify: `app/android/app/build.gradle.kts`, `app/android/app/src/main/AndroidManifest.xml`, `app/pubspec.yaml`, `.gitignore`
- Create: `app/android/key.properties.example`, `app/lib/core/config.dart`, `docs/privacy-policy.md`
- Test: `app/test/widget_smoke_test.dart`

**Interfaces:**
- Produces: `class AppConfig { static const supabaseUrl = String.fromEnvironment('SUPABASE_URL'); static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY'); static bool get hasBackend; }`

- [ ] **Step 1: Projeyi oluştur**

```bash
cd /home/user/projectalpha && flutter create --org com.kutlu --project-name projectalpha --platforms android app
cd app && flutter pub add supabase_flutter flutter_riverpod go_router shared_preferences path_provider google_mobile_ads
```
Expected: `app/android/app/build.gradle.kts` içinde `applicationId = "com.kutlu.projectalpha"` bulunur.

- [ ] **Step 2: Android yapılandırması**
  - `build.gradle.kts`: `minSdk = 24`, `targetSdk = 36`, `compileSdk = 36`. Release imzası `key.properties` dosyasından okunur. Dosya yoksa debug imzasına düşülür ve bir uyarı yazdırılır. `release` için `isMinifyEnabled = true`, `isShrinkResources = true`. Uygulama Play'e `flutter build appbundle` ile AAB olarak yüklenir.
  - `AndroidManifest.xml`: `android:label="ProjectAlpha"`, `INTERNET` izni, `com.google.android.gms.permission.AD_ID` izni, test App ID'li `com.google.android.gms.ads.APPLICATION_ID` meta-data. Yedekleme önbelleği kapsamasın diye `android:allowBackup="false"` yapılır.
  - `.gitignore`: `app/android/key.properties`, `*.jks`, `*.keystore`.
- [ ] **Step 3: `docs/privacy-policy.md` yaz (Türkçe).** İçeriği: hesap yok, kişisel veri toplanmıyor; AdMob reklam kimliği ve Firebase olmadığı bilgisi; cihazda yalnızca araç seçimi ve önbellek tutulduğu; iletişim adresi için `<doldurulacak>` yer tutucusu. Play "Veri güvenliği" formunda beyan edilecekler: Reklam kimliği → Reklam amaçlı, üçüncü tarafla (Google) paylaşılır.
- [ ] **Step 4: Duman testini yaz** — `widget_smoke_test.dart`: `ProviderScope(child: ProjectAlphaApp())` pompalanır, ardından `find.byType(MaterialApp)` bir eleman bulur. Bu testin derlenmesi için `lib/app.dart`'ta boş bir `ProjectAlphaApp` (`ConsumerWidget`, `MaterialApp.router`, tek rota `/` → `Placeholder`) oluşturulur.
- [ ] **Step 5: Doğrula**

Run: `cd app && flutter analyze && flutter test && flutter build appbundle --release`
Expected: `No issues found!`, `All tests passed!`, `✓ Built build/app/outputs/bundle/release/app-release.aab` (debug imzası uyarısıyla).
- [ ] **Step 6: Commit** — `git commit -m "feat(app): Flutter iskeleti ve Play uyumlu Android yapılandırması"`

---

### Task 7: Veri modelleri

**Files:**
- Create: `app/lib/core/models/catalog.dart`, `app/lib/core/models/vehicle_bundle.dart`
- Test: `app/test/core/models_test.dart`

**Interfaces:**
- Produces (değiştirilemez sınıflar, `factory X.fromJson(Map<String, dynamic>)`):
  - `Catalog { int release; List<BrandNode> brands; EngineRef? findEngine(String slug); }`
  - `BrandNode {slug, name, List<ModelNode> models}`, `ModelNode {slug, name, List<GenerationNode> generations}`, `GenerationNode {slug, name, int yearFrom, int? yearTo, List<EngineRef> engines; String get yearLabel}` → `"2019–"` ya da `"2012–2019"`
  - `EngineRef {slug, displayName, int? powerHp, String? transmission, String fuel}`
  - `VehicleBundle { int release; VehicleInfo vehicle; List<CategoryInfo> categories; List<SpecItem> specs; List<Guide> guides; List<WarningLight> warningLights; List<Symptom> symptoms; List<Guide> guidesIn(String categorySlug); }`
  - `VehicleInfo {brand, model, generation, int yearFrom, int? yearTo, EngineRef engine, String familyCode; String get title}` → `"Renault Clio 5 · 1.5 dCi 100 hp"`
  - `CategoryInfo {slug, name, icon, sort}`, `Guide {slug, category, title, summary, difficulty, durationMin, diyAllowed, safetyNotes, version, steps, tools, parts}`, `GuideStep`, `GuideTool`, `GuidePart`, `MediaRef {kind, path, altText}`, `WarningLight {..., List<String> notes}`, `Symptom {slug, title, category, List<DiagNode> nodes, List<HandoverItem> handover}`, `DiagNode`, `HandoverItem`, `SpecItem`
  - Bozuk ya da eksik zorunlu alan durumunda `FormatException` fırlatılır.

- [ ] **Step 1: Başarısız testleri yaz**

```dart
test('katalog fixture çözülür', () {
  final c = Catalog.fromJson(readFixture('catalog.json'));
  expect(c.brands.single.name, 'Renault');
  expect(c.findEngine('renault-clio-5-15dci-100')?.fuel, 'dizel');
  expect(c.findEngine('yok'), isNull);
  expect(c.brands.single.models.single.generations.single.yearLabel, '2019–');
});
test('paket fixture çözülür', () {
  final b = VehicleBundle.fromJson(readFixture('bundle_clio5_15dci.json'));
  expect(b.categories.map((c) => c.slug).toList(),
      ['motor-bakim','uyari-isiklari','ekran-multimedya','lastik','genel-bilgi','ariza-tespiti','ustaya-soyle']);
  expect(b.guidesIn('motor-bakim').single.steps.map((s) => s.stepNo), [1,2,3,4,5]);
  expect(b.vehicle.title, 'Renault Clio 5 · 1.5 dCi 100 hp');
});
test('eksik alan FormatException', () {
  expect(() => VehicleBundle.fromJson({'release': 1}), throwsFormatException);
});
```
`readFixture(String name)` yardımcısı `test/support/fakes.dart` içinde yer alır ve `File('test/fixtures/$name')` dosyasını okuyup çözer.

- [ ] **Step 2: Çalıştır, başarısız olduğunu gör** — `flutter test test/core/models_test.dart` · Expected: derleme hatası (`Catalog` tanımsız).
- [ ] **Step 3: Modelleri yaz.**
- [ ] **Step 4: Çalıştır, geçtiğini gör.**
- [ ] **Step 5: Commit** — `git commit -m "feat(app): katalog ve araç paketi modelleri"`

---

### Task 8: Veri katmanı — API, önbellek, senkronizasyon

**Files:**
- Create: `app/lib/data/content_api.dart`, `content_store.dart`, `settings_store.dart`, `content_repository.dart`, `providers.dart`
- Test: `app/test/data/content_store_test.dart`, `app/test/data/content_repository_test.dart`, `app/test/support/fakes.dart`

**Interfaces:**
- Consumes: Task 7 modelleri.
- Produces:
  - `abstract class ContentApi { Future<int> fetchRelease(); Future<Map<String, dynamic>> fetchCatalog(); Future<Map<String, dynamic>?> fetchBundle(String engineSlug); }` ve `SupabaseContentApi implements ContentApi`, `SupabaseClient.rpc('get_content_release' | 'get_catalog' | 'get_vehicle_bundle', params: {'p_engine_slug': slug})` çağrılarını kullanır.
  - `class ContentStore { ContentStore(Directory root); Future<Map<String, dynamic>?> read(String key); Future<void> write(String key, Map<String, dynamic> json); }`: Yazma önce `$key.json.tmp` dosyasına yapılır, ardından `rename` ile asıl dosyaya taşınır. Okuma sırasında dosya yoksa ya da JSON bozuksa `null` döner.
  - `class SettingsStore { Future<bool> disclaimerAccepted(); Future<void> acceptDisclaimer(); Future<String?> selectedEngine(); Future<void> setSelectedEngine(String? slug); }` (SharedPreferences anahtarları: `disclaimer_v1`, `engine_slug`)
  - `class ContentRepository { ContentRepository(ContentApi api, ContentStore store); Future<Catalog> loadCatalog(); Future<VehicleBundle> loadBundle(String engineSlug); }`
  - Hata türleri: `class OfflineNoCacheException implements Exception` ve `class EngineNotFoundException implements Exception`.
  - `providers.dart`: `settingsStoreProvider`, `contentRepositoryProvider`, `catalogProvider` (`FutureProvider<Catalog>`), `selectedEngineProvider` (`AsyncNotifierProvider<SelectedEngine, String?>`), `bundleProvider` (`FutureProvider<VehicleBundle?>`, seçili motor yoksa `null`).

**Senkronizasyon kuralı (`loadCatalog`/`loadBundle` aynı mantık):**
1. Önbellekteki kayıt okunur (`catalog` ya da `bundle_<slug>`).
2. `api.fetchRelease()` çağrılır. İstek başarısız olursa önbellekteki kayıt döner. Önbellek de yoksa `OfflineNoCacheException` fırlatılır.
3. Önbellek varsa ve `cached.release >= remote` ise önbellek döner, yeni indirme yapılmaz.
4. Değilse veri indirilir. `fetchBundle` `null` dönerse `EngineNotFoundException` fırlatılır. İndirilen veri `store.write` ile kaydedilir ve döner.

- [ ] **Step 1: Önbellek testlerini yaz** — `content_store_test.dart` (`Directory.systemTemp.createTemp` kullanılır):
  - `write` sonrası `read` aynı haritayı döndürür ve klasörde `.tmp` dosyası kalmaz.
  - `bundle_x.json` dosyasına `{bozuk` yazılır, `read('bundle_x')` `null` döner.
  - Olmayan anahtar için `read` `null` döner.
- [ ] **Step 2: Depo testlerini yaz** — `content_repository_test.dart`. `FakeContentApi` (`fakes.dart` içinde) şu alanlara sahiptir: `int release`, `bool offline`, `int bundleCalls`, `Map<String, Map<String,dynamic>> bundles`. Testler:
  - `önbellek yok + çevrimdışı → OfflineNoCacheException`
  - `önbellek var + çevrimdışı → önbellek döner, bundleCalls == 0`
  - `release aynı → indirme yok (bundleCalls == 0)`
  - `release arttı → indirilir, önbellek güncellenir (bundleCalls == 1, store.read release yeni)`
  - `fetchBundle null → EngineNotFoundException`
  - `bozuk önbellek + çevrimiçi → yeniden indirilir`
- [ ] **Step 3: Çalıştır, başarısız olduğunu gör** — `flutter test test/data` · Expected: derleme hatası.
- [ ] **Step 4: Sınıfları yaz.**
- [ ] **Step 5: Çalıştır, geçtiğini gör.** `flutter test test/data` · Expected: `All tests passed!`
- [ ] **Step 6: Commit** — `git commit -m "feat(app): içerik önbelleği ve senkronizasyon"`

---

### Task 9: İlk açılış akışı — feragatname, araç seçimi, ana sayfa

**Files:**
- Create: `app/lib/features/onboarding/disclaimer_page.dart`, `app/lib/features/vehicle_select/vehicle_select_page.dart`, `app/lib/features/home/home_page.dart`
- Modify: `app/lib/app.dart` (router), `app/lib/main.dart`
- Test: `app/test/features/onboarding_flow_test.dart`

**Interfaces:**
- Consumes: Task 8 sağlayıcıları. Testlerde `ProviderScope(overrides: [...])` ile `FakeContentApi` ve `SharedPreferences.setMockInitialValues` kullanılır.
- Produces: rotalar `/disclaimer`, `/vehicle`, `/` (ana sayfa). `go_router` `redirect` kuralları:
  - feragatname onaylanmamışsa → `/disclaimer`
  - motor seçilmemişse → `/vehicle`
  - aksi halde istenen rota.

**Ekran davranışları ve sabit metinler:**
- Feragatname: Başlık `Başlamadan önce`. Metin özeti: rehberler genel bilgidir; üretici kılavuzu ve yetkili servis önceliklidir; güvenlik uyarılarına uyulmalıdır; yapılan işlemlerden kullanıcı sorumludur; uygulama hiçbir araç üreticisiyle bağlantılı değildir. Düğme `Okudum, kabul ediyorum`. Düğmeye basılınca onay kaydedilir ve `/vehicle`'a gidilir.
- Araç seçimi: Sırasıyla Marka → Model → Nesil (`yearLabel` ile) → Motor listeleri gösterilir, geri tuşu bir üst seviyeye döner. Motora dokunulunca seçim kaydedilir ve `/`'e gidilir. `catalogProvider` hata verirse `İnternet bağlantısı gerekiyor` mesajı ve `Tekrar dene` düğmesi gösterilir, düğme sağlayıcıyı yeniler.
- Ana sayfa: AppBar'da `bundle.vehicle.title` ve `Aracı değiştir` eylemi bulunur. 7 kategori kartı `sort` sırasıyla ızgarada gösterilir. Kartlara dokunmak bu planda yalnızca `Yakında` SnackBar'ı gösterir. Paket hatası `OfflineNoCacheException` ise aynı "Tekrar dene" görünümü çıkar. `EngineNotFoundException` ise seçim temizlenir ve `/vehicle`'a dönülür.

- [ ] **Step 1: Başarısız widget testlerini yaz**
  - `ilk açılışta feragatname görünür; kabul edince araç seçimine geçer`
  - `Renault → Clio → Clio 5 → 1.5 dCi seçilince ana sayfada başlık "Renault Clio 5 · 1.5 dCi 100 hp" ve 7 kategori kartı görünür`
  - `uygulama yeniden açıldığında (aynı mock prefs ile) doğrudan ana sayfa açılır`
  - `çevrimdışı ve önbellek yokken araç seçiminde "Tekrar dene" görünür; çevrimiçi yapıp dokununca marka listesi gelir`
  - `seçili motor artık yoksa (fetchBundle null) araç seçimine dönülür`
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör.**
- [ ] **Step 3: Ekranları ve router'ı yaz.** `main.dart`: `AppConfig.hasBackend` doğruysa `Supabase.initialize` çağrılır. Değilse uygulama açılır ama araç seçimi "Tekrar dene" durumunda kalır. Bu sayede testler ve backend'siz derleme çalışır.
- [ ] **Step 4: Çalıştır, geçtiğini gör.** `flutter test` · Expected: `All tests passed!`
- [ ] **Step 5: Commit** — `git commit -m "feat(app): feragatname, araç seçimi ve ana sayfa"`

---

### Task 10: Reklam onayı ve banner yerleşimi

**Files:**
- Create: `app/lib/features/ads/ads_service.dart`, `app/lib/features/ads/banner_slot.dart`
- Modify: `app/lib/features/home/home_page.dart` (alta `BannerSlot`), `app/lib/main.dart`, `app/lib/data/providers.dart`
- Test: `app/test/features/banner_slot_test.dart`

**Interfaces:**
- Produces:
  - `abstract class AdsService { Future<void> init(); bool get canShowAds; Widget buildBanner(); }`
  - `GoogleAdsService implements AdsService`: `init()` UMP akışını çalıştırır (`ConsentInformation.instance.requestConsentInfoUpdate`, gerekirse `ConsentForm.loadAndShowConsentFormIfRequired`). Ardından `canRequestAds()` doğruysa `MobileAds.instance.initialize()` çağrılır. Hata durumunda `canShowAds = false` olur ve uygulama çalışmaya devam eder.
  - `adsServiceProvider`. `BannerSlot` (`ConsumerWidget`): `canShowAds` yanlışsa `SizedBox.shrink()` döner.
- Kural: `BannerSlot` yalnızca ana sayfada kullanılır. Feragatname ve araç seçimi ekranlarında kullanılmaz.

- [ ] **Step 1: Başarısız testleri yaz** — `FakeAdsService(canShowAds: false)` ile `BannerSlot` hiçbir şey çizmez. `true` ile `Key('banner')` bulunur. Onboarding testinde feragatname ve araç seçimi ekranlarında `find.byType(BannerSlot)` hiçbir şey bulmaz.
- [ ] **Step 2: Çalıştır, başarısız olduğunu gör.**
- [ ] **Step 3: Yaz.** `main.dart`: `AdsService.init()` `runApp`'ten sonra beklenmeden başlatılır, böylece açılış yavaşlamaz.
- [ ] **Step 4: Çalıştır, geçtiğini gör + derle.** `flutter analyze && flutter test && flutter build appbundle --release` · Expected: üçü de başarılı.
- [ ] **Step 5: Commit** — `git commit -m "feat(app): UMP reklam onayı ve test banner"`

---

### Task 11: Gerçek Supabase projesine bağlama (kullanıcıyla birlikte)

Bu görev kullanıcının hesabını gerektirir. Kod yazılmaz.

- [ ] **Step 1:** Kullanıcı supabase.com'da `projectalpha` projesini açar (bölge: `eu-central-1` Frankfurt, Türkiye'ye en yakın bölge).
- [ ] **Step 2:** Bulut ortamına Supabase erişimi eklenir: `api.supabase.com` ve proje alan adı izinli adreslere eklenir, `SUPABASE_ACCESS_TOKEN` `request_credential` ile alınır. Sonra şu komutlar çalıştırılır:
  ```bash
  npx supabase link --project-ref <ref>
  ```
  ```bash
  npx supabase db push --include-seed
  ```
  Expected: 4 migration uygulanır.
- [ ] **Step 3: Gerçek backend'e karşı doğrula:** `curl` ile `rest/v1/rpc/get_vehicle_bundle` anon key kullanılarak çağrılır ve `.guides|length == 1` olduğu kontrol edilir. Ardından şu komutla APK derlenip telefonda denenir:
  ```bash
  flutter build apk --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
  ```
- [ ] **Step 4:** Release keystore kullanıcının bilgisayarında `keytool` ile üretilir. Keystore ve şifresi kullanıcıda kalır, repoya girmez.

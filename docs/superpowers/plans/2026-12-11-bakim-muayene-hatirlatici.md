# Bakım ve muayene hatırlatıcı Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ana sayfayı reklamsız yapmak; bakım (km/yıl) ve muayene (tarih) için 1 ay ve 1 hafta önce yerel bildirim
gönderen, dokununca "Hatırlatıcılar" sayfasını açan bir hatırlatıcı sistemi eklemek.

**Architecture:** Saf Dart hesap katmanı (`reminder_calc.dart`) tarih hesaplar; araç başına girdiler `VehicleProfile`'a
isteğe bağlı alanlar olarak eklenir (cihazda kalır). `ReminderScheduler` soyutlaması testte sahte, uygulamada
`flutter_local_notifications` ile çalışır; garaj her değiştiğinde ve uygulama açıldığında bütün bildirimler yeniden
kurulur. Yağ/filtre değerleri `araclar.yaml` `degerler` → paket `specs` yoluyla gelir.

**Tech Stack:** Flutter, Riverpod 3, go_router, shared_preferences, flutter_local_notifications, timezone.

**Spec:** `docs/superpowers/specs/2026-12-11-bakim-muayene-hatirlatici-design.md`

## Global Constraints

- Bildirimler 1 ay (30 gün) ve 1 hafta (7 gün) önce, yerel saat 10:00 (Europe/Istanbul).
- Muayene: ilk muayene tescilden 3 yıl sonra, sonra 2 yılda bir. Yalnız tarih.
- Yıllık km varsayılanı 15.000. Bakım aralığı yoksa varsayılan 12 ay / 15.000 km ("varsayım" diye gösterilir).
- Plaka, km, tarihler cihazdan çıkmaz. Kaynaksız yağ/filtre değeri gösterilmez.
- Ana sayfada reklam yok; Tamir/Bakım bölüm sayfalarında var.
- Mevcut garaj JSON'u (`garage_v1`) yeni alanlar olmadan da okunmalı.

## Review Focus

- Geçmişe düşen bildirim zamanları kurulmamalı (aksi hâlde açılışta bildirim yağar) → Task 2 testi.
- Eski kayıtlı garaj (yeni alanlar yok) açılınca çökmemeli → Task 3 testi.
- Km güncellemesi son bakım km'sinden küçükse (hatalı giriş) negatif/garip tahmin olmamalı → Task 2 testi.
- Araç silinince o aracın bildirimleri iptal edilmeli → Task 4 testi.
- Bildirim izni reddedilse de sayfa çalışmalı → Task 5 testi.

---

### Task 1: Reklam yeri

**Files:** Modify `app/lib/features/vehicle_home/vehicle_home_page.dart` (bottomNavigationBar BannerSlot kaldırılır).
Test: `app/test/features/banner_slot_test.dart`.

- [ ] Test: `ana sayfada banner yok, bolum sayfasinda var` — reklam gösterebilen sahte AdsService ile ana sayfada
  `find.byKey(Key('banner'))` → findsNothing; `/section/bakim` sayfasında → findsOneWidget.
- [ ] RED → kaldır → GREEN → commit.

### Task 2: Hesap katmanı

**Files:** Create `app/lib/features/reminders/reminder_calc.dart`; Test `app/test/features/reminders/reminder_calc_test.dart`.

**Interfaces (Produces):**
- `class ServiceInterval { final int km; final int months; final bool assumed; }`;
  `ServiceInterval serviceIntervalFrom(List<SpecItem> specs)` — `bakim_araligi_km`, `bakim_araligi_ay` anahtarları;
  yoksa `ServiceInterval(15000, 12, assumed: true)`.
- `int estimatedYearlyKm(VehicleProfile v)` — `v.yearlyKm ?? 15000`; `lastServiceKm`/`lastServiceDate` ile güncel
  km/tarih arasında ≥30 gün ve km farkı > 0 ise gerçek kullanım (yıla ölçeklenmiş).
- `DateTime? serviceDue(VehicleProfile v, ServiceInterval i)` — `lastServiceDate` yoksa null. Tarih sınırı
  (lastServiceDate + i.months ay) ile km sınırının tahmini günü (güncel km'den kalan km / günlük km) önce geleni;
  kalan km ≤ 0 ise bugün.
- `DateTime? inspectionDue(VehicleProfile v)` — `lastInspectionDate` varsa +2 yıl; yoksa `registrationDate` varsa +3 yıl;
  ikisi de yoksa null.
- `List<DateTime> notifyTimes(DateTime due, DateTime now)` — due−30 gün ve due−7 gün, saat 10:00; `now`'dan önce olanlar atılır.

- [ ] Testler: tarih sınırı önce gelir; km sınırı önce gelir; kalan km negatifse bugün; eksik bilgi → null;
  muayene sıfır araç (+3 yıl) ve sonraki (+2 yıl, 29 Şubat → 28 Şubat); notifyTimes geçmişi atar (due 10 gün sonra →
  yalnız 7 gün önceki); spec varsa onu, yoksa varsayılanı kullanır; km girişi son bakım km'sinden küçükse tahmin
  varsayılan yıllık km'ye düşer.
- [ ] RED → uygula → GREEN → commit.

### Task 3: Araç girdileri

**Files:** Modify `app/lib/data/garage.dart`, `app/lib/data/providers.dart` (Garage notifier),
`app/lib/features/garage/vehicle_add_page.dart`. Test `app/test/data/garage_test.dart`, `app/test/features/vehicle_add_test.dart`.

**Interfaces (Produces):** `VehicleProfile` yeni isteğe bağlı alanlar: `int? yearlyKm`, `DateTime? lastServiceDate`,
`int? lastServiceKm`, `DateTime? lastInspectionDate`, `DateTime? registrationDate` (JSON: `yearly_km`,
`last_service_date`, `last_service_km`, `last_inspection_date`, `registration_date`; yoksa null).
`Garage.updateReminderInfo(String id, {...})` ve `Garage.markServiceDone(String id, DateTime today)` (son bakım = bugün,
km = güncel km), `Garage.markInspectionDone(String id, DateTime today)`.

- [ ] Testler: eski JSON (yeni alan yok) okunur; yeni alanlar gidiş-dönüş; markServiceDone tarih ve km yazar.
  Araç ekleme formunda "Yılda yaklaşık kaç km?" alanı, varsayılan 15.000, kaydedilen araçta `yearlyKm`.
- [ ] RED → uygula → GREEN → commit.

### Task 4: Bildirim zamanlayıcı

**Files:** Create `app/lib/features/reminders/reminder_scheduler.dart`; modify `app/lib/main.dart`, `app/lib/app.dart`,
`app/pubspec.yaml`, `app/android/app/build.gradle.kts` (core library desugaring), AndroidManifest (izinler,
alıcılar). Test `app/test/features/reminders/reminder_sync_test.dart`.

**Interfaces (Produces):**
- `abstract class ReminderScheduler { Future<void> init(void Function(String payload) onTap); Future<bool> requestPermission(); Future<void> cancelAll(); Future<void> schedule(int id, DateTime at, String title, String body, String payload); }`
- `final reminderSchedulerProvider = Provider<ReminderScheduler>` (varsayılan no-op; main'de gerçek olan override).
- `Future<void> syncReminders(ReminderScheduler s, List<VehicleProfile> vs, Map<String, ServiceInterval> intervals, DateTime now)` — hepsini iptal edip yeniden kurar; payload `/reminders`; id'ler araç sırası ve tür/kademeye göre sabit.
- Aralıklar araç motorunun önbellekteki paketinden (`ContentRepository.loadBundle`), alınamazsa varsayılan.
- Bildirime dokunma → `router.go('/reminders')`; uygulama bildirimle açıldıysa da aynı.

- [ ] Testler (sahte scheduler): iki araç → doğru sayıda ve doğru zamanda kayıt; eksik bilgili araç kurulmaz; araç
  silinince yeniden senkronda onun bildirimi yok; geçmiş zaman kurulmaz; başlık/gövde metni araç adını içerir.
- [ ] RED → uygula → GREEN → `flutter build apk --debug` derlenir → commit.

### Task 5: Hatırlatıcılar sayfası ve ana sayfa düğmesi

**Files:** Create `app/lib/features/reminders/reminders_page.dart`; modify `app/lib/app.dart` (route `/reminders`),
`vehicle_home_page.dart` (Tamir/Bakım altında `Key('reminders-button')` "Hatırlatıcılar"). Test
`app/test/features/reminders/reminders_page_test.dart`.

- Sayfa, aktif araç için: Bakım kartı (sonraki bakım tarihi, kalan gün, varsayımsa not, "Bakım yapıldı", bilgileri
  düzenle), Muayene kartı (sonraki tarih, "Muayene yapıldı", son muayene / ilk tescil tarihi girişi), Bakımda yapılacaklar
  listesi, yağ/filtre değerleri (spec etiketleri: `yag_viskozite` "Yağ viskozitesi", `yag_onay` "Yağ onayı",
  `yag_miktari` "Yağ miktarı (filtreyle)", `bakim_araligi_km`, `bakim_araligi_ay`; yoksa "Kılavuzdaki değer"),
  ilgili rehber bağlantıları (pakette varsa `motor-yagi-degisimi*`, `hava-filtresi-degisimi`, `polen-filtresi-degisimi`).
  Bildirim izni kapalıysa "Bildirimlere izin ver" düğmesi; reddedilse de sayfa çalışır.

- [ ] Testler: ana sayfa düğmesi sayfayı açar; bilgi yoksa "bilgi eksik"; tarih geçmişse "Bakım zamanı geldi";
  "Bakım yapıldı" sonrası sonraki tarih ileri gider; spec yoksa "Kılavuzdaki değer"; izin reddinde çökme yok.
- [ ] RED → uygula → GREEN → commit.

### Task 6: Yağ/bakım değerleri (içerik)

**Files:** `content/araclar.yaml` (`degerler`, her değerde `kaynak`).

- Yalnız kaynaklı değerler: Renault motor yağı kataloğu (cdn.group.renault.com) → Clio 4 1.5 dCi `yag_onay: RN0720`,
  Clio 5 1.5 dCi ve 1.0 TCe `yag_onay: RN17`; Corolla 1.8 Hybrid (CarsGuide + Toyota yağlama verisi) `yag_miktari: 4.2 L`,
  `yag_viskozite: 0W-16 (0W-20 de olur)`, `bakim_araligi_km: 15000`, `bakim_araligi_ay: 12`; Egea (araclo)
  `bakim_araligi_km: 15000`, `bakim_araligi_ay: 12`.
- [ ] `kontrol` 0 hata → yerel yayın → canlı yayın → commit.

### Task 7: Doğrulama ve APK

- [ ] `flutter analyze`, `flutter test`, içerik testleri.
- [ ] Release APK; emülatörde açılış, Hatırlatıcılar sayfası, test bildirimi dokununca sayfa (mümkünse). APK gönderilir.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/features/reminders/reminder_calc.dart';
import 'package:projectalpha/features/reminders/reminder_scheduler.dart';
import 'package:projectalpha/features/reminders/reminders_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/app_harness.dart';
import '../../support/fakes.dart';
import 'reminder_calc_test.dart' show arac;

Map<String, Object> prefsWith(Map<String, Object?> extra) => {
  'agreement_v1': true,
  'garage_v1': jsonEncode([{...clioVehicleJson(id: 'v1'), ...extra}]),
  'garage_active_v1': 'v1',
};

Future<FakeReminderScheduler> openReminders(WidgetTester tester, Map<String, Object> prefs,
    {bool permission = true}) async {
  final s = FakeReminderScheduler(permission: permission);
  await pumpApp(tester, api: clioApi(), prefs: prefs, extra: [reminderSchedulerProvider.overrideWithValue(s)]);
  await openRemindersPage(tester);
  await tester.pumpAndSettle();
  return s;
}

Future<void> openRemindersPage(WidgetTester tester) async {
  final b = find.byKey(const Key('reminders-button'));
  await tester.scrollUntilVisible(b, 200, scrollable: find.byType(Scrollable).first);
  await tester.tap(b);
}

Future<Map<String, dynamic>> storedVehicle() async {
  final p = await SharedPreferences.getInstance();
  return (jsonDecode(p.getString('garage_v1')!) as List).single as Map<String, dynamic>;
}

void main() {
  testWidgets('ana sayfa dugmesi sayfayi acar; bilgi yoksa eksik yazar', (tester) async {
    await openReminders(tester, readyPrefs());
    expect(find.text('Hatırlatıcılar'), findsWidgets);
    expect(find.text('Bakım bilgisi eksik'), findsOneWidget);
    expect(find.text('Muayene bilgisi eksik'), findsOneWidget);
  });

  testWidgets('bakim zamani gecmisse uyari; yapildi deyince ileri gider', (tester) async {
    await openReminders(tester, prefsWith({'last_service_date': '2020-01-01T00:00:00.000', 'last_service_km': 10000}));
    expect(find.text('Bakım zamanı geldi'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('service-date')));
    await tester.tap(find.byKey(const Key('service-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    expect(find.text('Bakım zamanı geldi'), findsNothing);
    final v = await storedVehicle();
    expect(v['last_service_km'], 45000);
    expect(DateTime.parse(v['last_service_date'] as String).year, DateTime.now().year);
  });

  testWidgets('spec yoksa kilavuzdaki deger ve varsayim notu', (tester) async {
    await openReminders(tester, prefsWith({'last_service_date': DateTime.now().toIso8601String()}));
    await tester.scrollUntilVisible(find.text('Motor yağı seviye kontrolü'), 300);
    expect(find.text('Kılavuzdaki değer'), findsWidgets);
    expect(find.textContaining('varsayım'), findsOneWidget);
    expect(find.text('Motor yağı seviye kontrolü'), findsOneWidget); // ilgili rehber bağlantısı
  });

  testWidgets('bilgiler formdan girilir ve bildirim kurulur', (tester) async {
    final s = await openReminders(tester, readyPrefs());
    await tester.tap(find.text('Bilgileri düzenle'));
    await tester.pumpAndSettle();
    final y = DateTime.now().year;
    await tester.enterText(find.byKey(const Key('Son bakım tarihi')), '01.06.$y');
    await tester.enterText(find.byKey(const Key('Son bakımdaki km')), '40.000');
    await tester.enterText(find.byKey(const Key('Son muayene tarihi')), '01.06.$y');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final v = await storedVehicle();
    expect(v['last_service_km'], 40000);
    expect(v['last_inspection_date'], startsWith('$y-06-01'));
    expect(find.textContaining('Sonraki muayene'), findsOneWidget);
    expect(s.scheduled, isNotEmpty);
  });

  testWidgets('gecersiz tarih kaydedilmez', (tester) async {
    await openReminders(tester, readyPrefs());
    await tester.tap(find.text('Bilgileri düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('Son bakım tarihi')), '32.13.2026');
    await tester.pump();
    expect(find.text('GG.AA.YYYY biçiminde geçerli bir tarih girin'), findsOneWidget);
  });

  testWidgets('izin reddedilince sayfa calismaya devam eder', (tester) async {
    final s = await openReminders(tester, readyPrefs(), permission: false);
    await tester.tap(find.text('Bildirimlere izin ver'));
    await tester.pumpAndSettle();
    expect(s.permissionRequests, greaterThan(0));
    expect(find.textContaining('izni verilmedi'), findsOneWidget);
    expect(find.text('Bakım bilgisi eksik'), findsOneWidget);
  });

  testWidgets('bildirime dokununca sayfa acilir', (tester) async {
    final s = FakeReminderScheduler();
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs(), extra: [reminderSchedulerProvider.overrideWithValue(s)]);
    s.onTap!(reminderPayload);
    await tester.pumpAndSettle();
    expect(find.text('Bakım bilgisi eksik'), findsOneWidget);
  });

  testWidgets('bildirimden acilan sayfadan geri donunce ana sayfa gelir', (tester) async {
    final s = FakeReminderScheduler();
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs(), extra: [reminderSchedulerProvider.overrideWithValue(s)]);
    s.onTap!(reminderPayload);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'ProjectAlpha'), findsOneWidget);
    // Aynı bildirime ikinci kez dokunmak da sayfayı açar.
    s.onTap!(reminderPayload);
    await tester.pumpAndSettle();
    expect(find.text('Bakım bilgisi eksik'), findsOneWidget);
  });

  testWidgets('bildirimler ancak bildirim sistemi hazir olunca kurulur', (tester) async {
    final gate = Completer<void>();
    final s = FakeReminderScheduler(initGate: gate);
    await pumpApp(
      tester,
      api: clioApi(),
      prefs: prefsWith({'last_inspection_date': DateTime.now().toIso8601String()}),
      extra: [reminderSchedulerProvider.overrideWithValue(s)],
    );
    expect(s.scheduled, isEmpty);
    gate.complete();
    await tester.pumpAndSettle();
    expect(s.scheduled, isNotEmpty);
  });

  testWidgets('ticari secilince muayene yillik hesaplanir ve kaydedilir', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final n = DateTime.now();
    await openReminders(tester, prefsWith({'last_inspection_date': DateTime(n.year, n.month, n.day).toIso8601String()}));
    expect(find.textContaining('ilk muayeneye 3 yılda'), findsOneWidget);
    await tester.tap(find.text('Ticari / kamyonet'));
    await tester.pumpAndSettle();
    final bugun = DateTime(n.year, n.month, n.day);
    expect(find.textContaining('Sonraki muayene: ${tarihYaz(addMonths(bugun, 12))}'), findsOneWidget);
    expect(find.textContaining('her yıl'), findsOneWidget);
    expect((await storedVehicle())['commercial'], true);
  });

  testWidgets('kullanici kendi bakim araligini girer; bakim tarihi secince silinmez', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openReminders(tester, prefsWith({'last_service_date': DateTime.now().toIso8601String()}));
    await tester.tap(find.text('Bilgileri düzenle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('Bakım aralığı (km)')), '10.000');
    await tester.enterText(find.byKey(const Key('Bakım aralığı (ay)')), '99');
    await tester.pump();
    expect(find.text('1 ile 60 arasında bir ay sayısı girin'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('Bakım aralığı (ay)')), '6');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Aralık: 6 ay ya da 10.000 km'), findsOneWidget);
    expect(find.textContaining('varsayım'), findsNothing);
    await tester.tap(find.byKey(const Key('service-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    final v = await storedVehicle();
    expect([v['service_interval_km'], v['service_interval_months']], [10000, 6]);
  });

  testWidgets('takvimden muayene tarihi secilince sonraki muayene 2 yil sonra', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openReminders(tester, readyPrefs());
    await tester.tap(find.byKey(const Key('inspection-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    final n = DateTime.now();
    expect(find.textContaining('Sonraki muayene: ${tarihYaz(addMonths(DateTime(n.year, n.month, n.day), 24))}'), findsOneWidget);
  });

  test('gecmis bakim tarihinde km yillik kullanima gore tahmin edilir', () {
    final v = arac(km: 45000, yearlyKm: 18250, kmAt: DateTime.now());
    expect(kmOnDate(v, DateTime.now().subtract(const Duration(days: 100))), 40000);
    expect(kmOnDate(v, DateTime.now()), 45000);
  });

  testWidgets('elektrikli aracta yag yerine EV kontrolleri gosterilir', (tester) async {
    final bundle = readFixture('bundle_clio5_15dci.json');
    ((bundle['vehicle'] as Map)['engine'] as Map)['fuel'] = 'elektrik';
    final s = FakeReminderScheduler();
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      api: FakeContentApi(bundles: {clioSlug: bundle}, catalog: readFixture('catalog.json')),
      prefs: readyPrefs(),
      extra: [reminderSchedulerProvider.overrideWithValue(s)],
    );
    await openRemindersPage(tester);
    await tester.pumpAndSettle();
    expect(find.text('Aracınıza uygun yağ'), findsNothing);
    expect(find.text('Motor yağı değişimi'), findsNothing);
    expect(find.text('Yağ filtresi değişimi'), findsNothing);
    expect(find.text('Polen filtresi değişimi'), findsOneWidget);
    expect(find.textContaining('Fren hidroliği'), findsOneWidget);
    expect(find.textContaining('yüksek voltaj'), findsWidgets);
  });

  testWidgets('icten yanmali aracta yag bilgileri gosterilir', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openReminders(tester, readyPrefs());
    expect(find.text('Aracınıza uygun yağ'), findsOneWidget);
    expect(find.text('Motor yağı değişimi'), findsOneWidget);
  });
}

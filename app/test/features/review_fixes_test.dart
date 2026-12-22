import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/data/garage.dart';
import 'package:projectalpha/data/providers.dart';
import 'package:projectalpha/data/settings_store.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../support/app_harness.dart';

class FailingGarageStore extends GarageStore {
  @override
  Future<void> save(GarageState s) async => throw Exception('disk dolu');
}

class FailingSettingsStore extends SettingsStore {
  @override
  Future<void> acceptAgreement() async => throw Exception('disk dolu');
}

void setSmallPhone(WidgetTester tester, {required double textScale}) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  testWidgets('büyük yazı boyutunda karşılama taşmaz ve Başla erişilebilir', (tester) async {
    setSmallPhone(tester, textScale: 2.0);
    await pumpApp(tester, api: clioApi(), prefs: {});
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Başla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    expect(find.text('Kullanıcı sözleşmesi'), findsOneWidget);
  });

  testWidgets("büyük yazı boyutunda 'Ustaya gidin' şeridi taşmaz", (tester) async {
    disableAnimations(tester);
    setSmallPhone(tester, textScale: 2.0);
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    tester.takeException();
    goTo(tester, '/diagnosis/yag-uyari-isigi-yandi');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Evet'), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Evet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evet'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Ustaya gidin'), findsOneWidget);
  });

  testWidgets('büyük yazı boyutunda ana sayfa, araç bilgileri, rehber ve seçim listesi taşmaz', (tester) async {
    disableAnimations(tester);
    setSmallPhone(tester, textScale: 2.0);
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs(plate: '34 AG 4560'));
    for (final yer in ['/', '/vehicle-info', '/guide/motor-yagi-seviye-kontrolu', '/search', '/vehicle/add']) {
      goTo(tester, yer);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: yer);
      for (var i = 0; i < 6; i++) {
        final s = find.byType(ListView);
        if (s.evaluate().isEmpty) break;
        await tester.drag(s.first, const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: yer);
      }
    }
    await tester.drag(find.byType(ListView).first, const Offset(0, 4000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dd-brand')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('kayıt yazılamazsa Kaydet tekrar etkinleşir ve hata gösterilir', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      api: clioApi(),
      prefs: {'agreement_v1': true},
      extra: [garageStoreProvider.overrideWithValue(FailingGarageStore())],
    );
    await pickFrom(tester, 'brand', 'Renault');
    await pickFrom(tester, 'model', 'Clio');
    await pickFrom(tester, 'year', '2021');
    await pickFrom(tester, 'engine', '1.5 dCi 100 hp');
    await tester.enterText(find.widgetWithText(TextField, 'Kilometre'), '1000');
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Kaydedilemedi. Lütfen tekrar deneyin.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Kaydet')).onPressed, isNotNull);
    expect(find.text('Araç ekle'), findsOneWidget);
  });

  testWidgets('sözleşme onayı yazılamazsa hata gösterilir', (tester) async {
    await pumpApp(
      tester,
      api: clioApi(),
      prefs: {},
      extra: [settingsStoreProvider.overrideWithValue(FailingSettingsStore())],
    );
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    final boxes = find.byType(CheckboxListTile);
    for (var i = 0; i < 5; i++) {
      await tester.ensureVisible(boxes.at(i));
      await tester.tap(boxes.at(i));
      await tester.pump();
    }
    await tester.tap(find.text('Tümünü onaylıyorum'));
    await tester.pumpAndSettle();
    expect(find.text('Kaydedilemedi. Lütfen tekrar deneyin.'), findsOneWidget);
    expect(find.text('Kullanıcı sözleşmesi'), findsOneWidget);
  });

  test('garaj: eş zamanlı ekle ve sil güncelleme kaybetmez', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer(retry: (_, _) => null);
    addTearDown(c.dispose);
    await c.read(garageProvider.future);
    final g = c.read(garageProvider.notifier);
    VehicleProfile v(String id) => VehicleProfile.fromJson({...clioVehicleJson(id: id)});
    await g.add(v('a'));
    await g.add(v('b'));
    await Future.wait([g.add(v('c')), g.remove('b')]);
    expect(c.read(garageProvider).value!.vehicles.map((e) => e.id), ['a', 'c']);
    final fresh = await GarageStore().load();
    expect(fresh.vehicles.map((e) => e.id), ['a', 'c']);
  });
}

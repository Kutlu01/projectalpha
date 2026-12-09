import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/app_harness.dart';

Map<String, Object> twoCars() => {
  'agreement_v1': true,
  'garage_v1': jsonEncode([
    clioVehicleJson(id: 'a', plate: '34 AG 4560', year: 2021),
    clioVehicleJson(id: 'b', km: 9000, year: 2024),
  ]),
  'garage_active_v1': 'a',
};

Future<String?> activeId() async => (await SharedPreferences.getInstance()).getString('garage_active_v1');

Future<void> openGarage(WidgetTester tester, Map<String, Object> prefs) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await pumpApp(tester, api: clioApi(), prefs: prefs);
  goTo(tester, '/garage');
  await tester.pumpAndSettle();
  expect(find.text('Araçlarım'), findsOneWidget);
}

Future<void> deleteCar(WidgetTester tester, int index) async {
  await tester.tap(find.byTooltip('Sil').at(index));
  await tester.pumpAndSettle();
  expect(find.text('Bu aracı silmek istiyor musunuz?'), findsOneWidget);
  await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('kartlarda başlık, alt başlık, plaka ve Aktif çipi', (tester) async {
    await openGarage(tester, twoCars());
    expect(find.text('Renault Clio 5 · 1.5 dCi 100 hp'), findsNWidgets(2));
    expect(find.text('2021 · 45.000 km'), findsOneWidget);
    expect(find.text('2024 · 9.000 km'), findsOneWidget);
    expect(find.text('34 AG 4560'), findsOneWidget);
    expect(find.text('Aktif'), findsOneWidget);
  });

  testWidgets('Vazgeç silmez', (tester) async {
    await openGarage(tester, twoCars());
    await tester.tap(find.byTooltip('Sil').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Sil'), findsNWidgets(2));
  });

  testWidgets('aktif araç silinince kalan aktif olur; son araç silinince araç ekleme açılır', (tester) async {
    await openGarage(tester, twoCars());
    await deleteCar(tester, 0);
    expect(await activeId(), 'b');
    expect(find.text('Aktif'), findsOneWidget);
    expect(find.text('34 AG 4560'), findsNothing);
    await deleteCar(tester, 0);
    expect(find.text('Araç ekle'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
  });

  testWidgets('başka araca dokununca o aktif olur ve ana ekran açılır', (tester) async {
    await openGarage(tester, twoCars());
    await tester.tap(find.text('2024 · 9.000 km'));
    await tester.pumpAndSettle();
    expect(await activeId(), 'b');
    expect(find.text('Araçlarım'), findsNothing);
  });

  testWidgets('Araç ekle tuşu araç ekleme ekranını geri tuşuyla açar', (tester) async {
    await openGarage(tester, twoCars());
    await tester.tap(find.text('Araç ekle'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dd-brand')), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });
}

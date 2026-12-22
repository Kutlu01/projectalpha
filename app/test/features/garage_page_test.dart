import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:projectalpha/data/garage_backup.dart';
import 'package:projectalpha/features/garage/backup.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

Map<String, Object> twoCars() => {
  'agreement_v1': true,
  'garage_v1': jsonEncode([
    clioVehicleJson(id: 'a', plate: '34 AG 4560', year: 2021),
    clioVehicleJson(id: 'b', km: 9000, year: 2024),
  ]),
  'garage_active_v1': 'a',
};

Future<String?> activeId() async => (await SharedPreferences.getInstance()).getString('garage_active_v1');

Future<void> openGarage(WidgetTester tester, Map<String, Object> prefs, {FakeBackupFiles? files}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    api: clioApi(),
    prefs: prefs,
    extra: [backupFilesProvider.overrideWithValue(files ?? FakeBackupFiles())],
  );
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
  testWidgets('garaj dosyaya yedeklenir', (tester) async {
    final files = FakeBackupFiles();
    await openGarage(tester, twoCars(), files: files);
    await tester.tap(find.byTooltip('Yedekleme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yedeği kaydet'));
    await tester.pumpAndSettle();
    expect(files.savedName, matches(r'^projectalpha-garaj-\d{4}-\d{2}-\d{2}\.json$'));
    expect(decodeGarageBackup(files.saved!).vehicles.map((v) => v.id), ['a', 'b']);
    expect(find.textContaining('Yedek kaydedildi'), findsOneWidget);
  });

  testWidgets('dolu garajda geri yükleme önce sorar', (tester) async {
    final yedek = jsonEncode({
      'format': 'projectalpha-garaj',
      'version': 1,
      'vehicles': [clioVehicleJson(id: 'c', plate: '06 A 1234')],
    });
    await openGarage(tester, twoCars(), files: FakeBackupFiles(toOpen: yedek));
    await tester.tap(find.byTooltip('Yedekleme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yedekten geri yükle'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Yedekte 1 araç var'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Geri yükle'));
    await tester.pumpAndSettle();
    expect(await activeId(), 'c');
  });

  testWidgets('geçersiz dosyada garaj değişmez', (tester) async {
    await openGarage(tester, twoCars(), files: FakeBackupFiles(toOpen: 'fatura'));
    await tester.tap(find.byTooltip('Yedekleme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yedekten geri yükle'));
    await tester.pumpAndSettle();
    expect(find.text('Bu dosya geçerli bir garaj yedeği değil.'), findsOneWidget);
    expect(await activeId(), 'a');
  });

  testWidgets('garaj boşken araç ekleme sayfasından geri yüklenir', (tester) async {
    final yedek = jsonEncode({
      'format': 'projectalpha-garaj',
      'version': 1,
      'vehicles': [clioVehicleJson(id: 'c', plate: '06 A 1234')],
    });
    await pumpApp(
      tester,
      api: clioApi(),
      prefs: {'agreement_v1': true},
      extra: [backupFilesProvider.overrideWithValue(FakeBackupFiles(toOpen: yedek))],
    );
    await tester.scrollUntilVisible(find.text('Yedekten geri yükle'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Yedekten geri yükle'));
    await tester.pumpAndSettle();
    expect(find.text('06 A 1234'), findsOneWidget);
    expect(find.text('Tamir'), findsOneWidget);
  });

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

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

FilledButton saveButton(WidgetTester t) =>
    t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Kaydet'));

/// Fixture kataloğuna ikinci marka (Fiat > Egea) eklenir.
FakeContentApi twoBrandApi() {
  final catalog = readFixture('catalog.json');
  (catalog['brands'] as List).add({
    'slug': 'fiat',
    'name': 'Fiat',
    'models': [
      {
        'slug': 'egea',
        'name': 'Egea',
        'generations': [
          {
            'slug': 'egea-1',
            'name': 'Egea',
            'year_from': 2015,
            'year_to': null,
            'body_types': ['sedan'],
            'engines': [
              {
                'slug': 'fiat-egea-13mjet',
                'display_name': '1.3 Multijet 95 hp',
                'power_hp': 95,
                'transmission': 'manuel',
                'fuel': 'dizel',
              },
            ],
          },
        ],
      },
    ],
  });
  return FakeContentApi(bundles: {clioSlug: readFixture('bundle_clio5_15dci.json')}, catalog: catalog);
}

Future<void> openAdd(WidgetTester tester, {FakeContentApi? api}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await pumpApp(tester, api: api ?? clioApi(), prefs: {'agreement_v1': true});
  expect(find.text('Araç ekle'), findsOneWidget);
}

Future<void> pickClio(WidgetTester tester) async {
  await pickFrom(tester, 'brand', 'Renault');
  await pickFrom(tester, 'model', 'Clio');
  await pickFrom(tester, 'year', '2024');
  await pickFrom(tester, 'engine', '1.5 dCi 100 hp');
}

Future<List<dynamic>> storedGarage() async =>
    jsonDecode((await SharedPreferences.getInstance()).getString('garage_v1')!) as List<dynamic>;

void main() {
  testWidgets('Clio 5, km 45.000, plaka 34ag4560 → kaydet → ana ekran ve kayıt', (tester) async {
    await openAdd(tester);
    expect(find.byTooltip('Back'), findsNothing); // garaj boşken geri tuşu yok
    await pickClio(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Kilometre'), '45.000');
    await tester.enterText(find.widgetWithText(TextField, 'Plaka (isteğe bağlı)'), '34ag4560');
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Araç ekle'), findsNothing);
    final v = (await storedGarage()).single as Map<String, dynamic>;
    expect(v['plate'], '34 AG 4560');
    expect(v['km'], 45000);
    expect(v['yearly_km'], 15000); // varsayılan
    expect(v['year'], 2024);
    expect(v['engine_slug'], clioSlug);
    expect(v['generation'], 'Clio 5');
    expect(v['body_type'], 'hatchback');
  });

  testWidgets('plaka boş bırakılabilir', (tester) async {
    await openAdd(tester);
    await pickClio(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Kilometre'), '120000');
    await tester.pump();
    expect(saveButton(tester).onPressed, isNotNull);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(((await storedGarage()).single as Map)['plate'], isNull);
  });

  testWidgets("geçersiz plaka '06 A 123' → hata metni, Kaydet pasif", (tester) async {
    await openAdd(tester);
    await pickClio(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Kilometre'), '1000');
    await tester.enterText(find.widgetWithText(TextField, 'Plaka (isteğe bağlı)'), '06 A 123');
    await tester.pump();
    expect(find.text('Plaka biçimi geçersiz'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
  });

  testWidgets('km boş → Kaydet pasif; geçersiz km hata metni', (tester) async {
    await openAdd(tester);
    await pickClio(tester);
    await tester.pump();
    expect(saveButton(tester).onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Kilometre'), '3000000');
    await tester.pump();
    expect(find.text('Geçerli bir kilometre girin'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
  });

  testWidgets('marka değişince model/yıl/motor sıfırlanır ve Kaydet pasifleşir', (tester) async {
    await openAdd(tester, api: twoBrandApi());
    await pickClio(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Kilometre'), '1000');
    await tester.pump();
    expect(saveButton(tester).onPressed, isNotNull);
    await pickFrom(tester, 'brand', 'Fiat');
    expect(saveButton(tester).onPressed, isNull);
    expect(find.text('Clio'), findsNothing);
    expect(find.text('1.5 dCi 100 hp'), findsNothing);
    await pickFrom(tester, 'model', 'Egea');
    await pickFrom(tester, 'year', '2024');
    await pickFrom(tester, 'engine', '1.3 Multijet 95 hp');
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('katalog yüklenemezse Tekrar dene; bağlantı gelince markalar gelir', (tester) async {
    final api = clioApi()..offline = true;
    await openAdd(tester, api: api);
    expect(find.text('İnternet bağlantısı gerekiyor'), findsOneWidget);
    api.offline = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dd-brand')), findsOneWidget);
  });

  testWidgets('yillik km girilirse kaydedilir', (tester) async {
    await openAdd(tester);
    await pickClio(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Kilometre'), '45.000');
    await tester.enterText(find.widgetWithText(TextField, 'Yılda yaklaşık kaç km?'), '22.000');
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final v = (await storedGarage()).single as Map<String, dynamic>;
    expect(v['yearly_km'], 22000);
  });
}

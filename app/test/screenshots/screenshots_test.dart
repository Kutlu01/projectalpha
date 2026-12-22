@Tags(['screenshots'])
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/app.dart';

import '../support/app_harness.dart';

/// Testler varsayılan olarak kutu font kullanır; gerçek görünüm için Flutter'ın Roboto ve
/// Material Icons dosyaları yüklenir.
Future<void> loadFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter';
  final dir = Directory('$flutterRoot/bin/cache/artifacts/material_fonts');
  Future<ByteData> read(File f) async => ByteData.view((await f.readAsBytes()).buffer);
  final roboto = dir.listSync().whereType<File>().where((f) => f.path.contains('/Roboto-')).toList();
  for (final family in ['Roboto', 'monospace']) {
    final loader = FontLoader(family);
    for (final f in roboto) {
      loader.addFont(read(f));
    }
    await loader.load();
  }
  await (FontLoader('MaterialIcons')..addFont(read(File('${dir.path}/MaterialIcons-Regular.otf')))).load();
}

Future<void> shot(WidgetTester tester, String name) async {
  // SVG silüetlerin çözülmesi için gerçek zamanlı kısa bir bekleme.
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  await tester.pumpAndSettle();
  await expectLater(find.byType(ProjectAlphaApp), matchesGoldenFile('../../../docs/screenshots/$name.png'));
}

Future<void> setUpPhone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  disableAnimations(tester);
  debugDisableShadows = false;
  addTearDown(() => debugDisableShadows = true);
}

void main() {
  setUpAll(loadFonts);

  testWidgets('01 karşılama', (tester) async {
    await setUpPhone(tester);
    await pumpApp(tester, api: clioApi(), prefs: {});
    await shot(tester, '01_karsilama');
  });

  testWidgets('02 sözleşme', (tester) async {
    await setUpPhone(tester);
    await pumpApp(tester, api: clioApi(), prefs: {});
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byType(CheckboxListTile).at(i));
    }
    await shot(tester, '02_sozlesme');
  });

  testWidgets('03 araç ekle', (tester) async {
    await setUpPhone(tester);
    await pumpApp(tester, api: clioApi(), prefs: {'agreement_v1': true});
    await pickFrom(tester, 'brand', 'Renault');
    await pickFrom(tester, 'model', 'Clio');
    await pickFrom(tester, 'year', '2021');
    await pickFrom(tester, 'engine', '1.5 dCi 100 hp');
    await tester.enterText(find.widgetWithText(TextField, 'Kilometre'), '45.000');
    await tester.enterText(find.widgetWithText(TextField, 'Plaka (isteğe bağlı)'), '34ag4560');
    FocusManager.instance.primaryFocus?.unfocus();
    await shot(tester, '03_arac_ekle');
  });

  testWidgets('04 araç ana ekranı', (tester) async {
    await setUpPhone(tester);
    await pumpApp(
      tester,
      api: clioApi(),
      prefs: readyPrefs(plate: '34 AG 4560'),
    );
    await shot(tester, '04_ana_ekran');
  });

  testWidgets('05 Bakım sekmesi', (tester) async {
    await setUpPhone(tester);
    await pumpApp(
      tester,
      api: clioApi(),
      prefs: readyPrefs(plate: '34 AG 4560'),
    );
    await tester.tap(find.text('Bakım'));
    await tester.pumpAndSettle();
    await openTab(tester, 'Yağ Bakım');
    await shot(tester, '05_bakim_sekmesi');
  });

  testWidgets('06 işlem sayfası', (tester) async {
    await setUpPhone(tester);
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    goTo(tester, '/guide/motor-yagi-seviye-kontrolu');
    await tester.pumpAndSettle();
    await shot(tester, '06_islem_sayfasi');
  });

  testWidgets('07 arıza akışı', (tester) async {
    await setUpPhone(tester);
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    goTo(tester, '/diagnosis/yag-uyari-isigi-yandi');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evet'));
    await tester.pumpAndSettle();
    await shot(tester, '07_ariza_akisi');
  });

  testWidgets('08 uyarı ışığı', (tester) async {
    await setUpPhone(tester);
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    goTo(tester, '/light/yag-basinci');
    await tester.pumpAndSettle();
    await shot(tester, '08_uyari_isigi');
  });

  testWidgets('09 marka seçimi', (tester) async {
    await setUpPhone(tester);
    await pumpApp(tester, api: clioApi(), prefs: {'agreement_v1': true});
    await tester.tap(find.byKey(const Key('dd-brand')));
    await tester.pumpAndSettle();
    await shot(tester, '09_marka_secimi');
  });

  testWidgets('10 araç bilgileri', (tester) async {
    await setUpPhone(tester);
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    goTo(tester, '/vehicle-info');
    await tester.pumpAndSettle();
    await shot(tester, '10_arac_bilgileri');
  });

  testWidgets('11 koyu tema işlem sayfası', (tester) async {
    await setUpPhone(tester);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    goTo(tester, '/guide/motor-yagi-seviye-kontrolu');
    await tester.pumpAndSettle();
    await shot(tester, '11_koyu_tema');
  });
}

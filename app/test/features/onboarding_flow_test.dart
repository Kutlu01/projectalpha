import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

Future<void> selectClio(WidgetTester tester) async {
  for (final label in ['Renault', 'Clio', 'Clio 5', '1.5 dCi 100 hp']) {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('ilk açılışta feragatname görünür; kabul edince araç seçimine geçer', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: {});
    expect(find.text('Başlamadan önce'), findsOneWidget);
    await tester.tap(find.text('Okudum, kabul ediyorum'));
    await tester.pumpAndSettle();
    expect(find.text('Aracınızı seçin'), findsOneWidget);
    expect(find.text('Renault'), findsOneWidget);
  });

  testWidgets('Clio 1.5 dCi seçilince ana sayfada başlık ve 7 kategori görünür', (tester) async {
    tester.view.physicalSize = const Size(800, 2400); // 7 kartın hepsi ekrana sığsın
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, api: clioApi(), prefs: {'disclaimer_v1': true});
    await selectClio(tester);
    expect(find.text('Renault Clio 5 · 1.5 dCi 100 hp'), findsOneWidget);
    expect(find.byKey(const Key('category-motor-bakim')), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('category-'),
      ),
      findsNWidgets(7),
    );
  });

  testWidgets('nesil listesinde yıl aralığı görünür', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: {'disclaimer_v1': true});
    await tester.tap(find.text('Renault'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clio'));
    await tester.pumpAndSettle();
    expect(find.text('2019–'), findsOneWidget);
  });

  testWidgets('geri tuşu araç seçiminde bir üst seviyeye döner', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: {'disclaimer_v1': true});
    await tester.tap(find.text('Renault'));
    await tester.pumpAndSettle();
    expect(find.text('Clio'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Renault'), findsOneWidget);
    expect(find.text('Clio'), findsNothing);
  });

  testWidgets('yeniden açılınca doğrudan ana sayfa açılır', (tester) async {
    final api = clioApi();
    final store = MemoryContentStore();
    await pumpApp(tester, api: api, store: store, prefs: {'disclaimer_v1': true});
    await selectClio(tester);
    api.offline = true; // ikinci açılışta internet yok: önbellekten açılmalı
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, api: api, store: store);
    expect(find.text('Renault Clio 5 · 1.5 dCi 100 hp'), findsOneWidget);
  });

  testWidgets('çevrimdışı ve önbellek yokken "Tekrar dene" çıkar; bağlantı gelince liste yüklenir', (
    tester,
  ) async {
    final api = clioApi()..offline = true;
    await pumpApp(tester, api: api, prefs: {'disclaimer_v1': true});
    expect(find.text('İnternet bağlantısı gerekiyor'), findsOneWidget);
    api.offline = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Renault'), findsOneWidget);
  });

  testWidgets('seçili motor artık yoksa araç seçimine dönülür', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: {'disclaimer_v1': true, 'engine_slug': 'kaldirilmis-motor'});
    expect(find.text('Aracınızı seçin'), findsOneWidget);
  });

  testWidgets('"Aracı değiştir" araç seçimini açar', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: {'disclaimer_v1': true, 'engine_slug': clioSlug});
    await tester.tap(find.byTooltip('Aracı değiştir'));
    await tester.pumpAndSettle();
    expect(find.text('Aracınızı seçin'), findsOneWidget);
  });
}

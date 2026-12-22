import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/ui/plate_badge.dart';
import 'package:projectalpha/ui/vehicle_silhouette.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

FilledButton dialogSave(WidgetTester t) => t.widget<FilledButton>(
  find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton)),
);

void main() {
  testWidgets('ana ekranda silüet, başlık, plaka ve km görünür', (tester) async {
    await pumpApp(
      tester,
      api: clioApi(),
      prefs: readyPrefs(plate: '34 AG 4560'),
    );
    expect(find.byType(VehicleSilhouette), findsOneWidget);
    expect(find.text('Renault Clio 5 · 1.5 dCi 100 hp'), findsOneWidget);
    expect(find.text('34 AG 4560'), findsOneWidget);
    expect(find.text('45.000 km'), findsOneWidget);
    expect(find.text('Son güncelleme: 01.12.2026'), findsOneWidget);
    expect(find.text('Tamir'), findsOneWidget);
    expect(find.text('Bakım'), findsOneWidget);
  });

  testWidgets('plaka yoksa PlateBadge yok', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    expect(find.byType(PlateBadge), findsNothing);
  });

  testWidgets("km güncelle: '50.500' → '50.500 km'; geçersiz değer → Kaydet pasif", (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    await tester.tap(find.text('Güncelle'));
    await tester.pumpAndSettle();
    // Eksi işareti klavyeden girilemez; aralık dışı ve boş değer Kaydet'i pasif yapar.
    await tester.enterText(find.byType(TextField), '-1');
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '3.000.000');
    await tester.pump();
    expect(dialogSave(tester).onPressed, isNull);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(dialogSave(tester).onPressed, isNull);
    await tester.enterText(find.byType(TextField), '50.500');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('50.500 km'), findsOneWidget);
    expect(find.text('Son güncelleme: 01.12.2026'), findsNothing);
  });

  testWidgets("Tamir tuşu /section/tamir açar; Bakım → 'Bakım'", (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    await tester.tap(find.text('Tamir'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Tamir'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bakım'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Bakım'), findsOneWidget);
  });

  testWidgets("motor sunucudan kaldırıldıysa 'Aracı sil' görünür ve basınca araç ekleme açılır", (
    tester,
  ) async {
    await pumpApp(
      tester,
      api: clioApi(),
      prefs: readyPrefs(engine: 'kaldirilmis-motor'),
    );
    expect(find.text('Bu aracın içeriği artık mevcut değil.'), findsOneWidget);
    expect(find.text('Renault Clio 5 · 1.5 dCi 100 hp'), findsOneWidget);
    await tester.tap(find.text('Aracı sil'));
    await tester.pumpAndSettle();
    expect(find.text('Araç ekle'), findsOneWidget);
  });

  testWidgets('Araçlarım tuşu garaj sayfasını açar', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    await tester.tap(find.byTooltip('Araçlarım'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Araçlarım'), findsOneWidget);
  });

  testWidgets('çevrimdışı ve önbellek yokken araç kartı kalır, Tamir/Bakım yerine Tekrar dene çıkar', (
    tester,
  ) async {
    final api = clioApi()..offline = true;
    await pumpApp(tester, api: api, prefs: readyPrefs());
    expect(find.text('Renault Clio 5 · 1.5 dCi 100 hp'), findsOneWidget);
    expect(find.text('İnternet bağlantısı gerekiyor'), findsOneWidget);
    expect(find.text('Tamir'), findsNothing);
    api.offline = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Tamir'), findsOneWidget);
  });

  testWidgets('sunucu hata verirse internet suçlanmaz', (tester) async {
    final api = clioApi()..serverDown = true;
    await pumpApp(tester, api: api, prefs: readyPrefs());
    expect(find.text('Sunucuya ulaşılamıyor'), findsOneWidget);
    expect(find.text('İnternet bağlantısı gerekiyor'), findsNothing);
    api.serverDown = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Tamir'), findsOneWidget);
  });

  testWidgets('içerik bir kez indirildiyse internetsiz yeniden açılışta önbellekten açılır', (tester) async {
    final api = clioApi();
    final store = MemoryContentStore();
    await pumpApp(tester, api: api, store: store, prefs: readyPrefs());
    expect(find.text('Tamir'), findsOneWidget);
    api.offline = true;
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, api: api, store: store);
    expect(find.text('Tamir'), findsOneWidget);
    expect(find.text('İnternet bağlantısı gerekiyor'), findsNothing);
  });
}

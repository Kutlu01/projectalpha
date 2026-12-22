import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/app.dart';
import 'package:projectalpha/data/content_repository.dart';
import 'package:projectalpha/data/providers.dart';
import 'package:projectalpha/features/ads/ads_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const clioSlug = 'renault-clio-5-15dci-100';

FakeContentApi clioApi() => FakeContentApi(
  bundles: {clioSlug: readFixture('bundle_clio5_15dci.json')},
  catalog: readFixture('catalog.json'),
);

/// Sözleşmesi onaylı, garajında tek Clio 5 olan kullanıcının ayarları.
Map<String, Object> readyPrefs({String? plate, int km = 45000, String engine = clioSlug}) => {
  'agreement_v1': true,
  'garage_v1': jsonEncode([clioVehicleJson(id: 'v1', plate: plate, km: km, engine: engine)]),
  'garage_active_v1': 'v1',
};

Map<String, Object?> clioVehicleJson({
  required String id,
  String? plate,
  int km = 45000,
  String engine = clioSlug,
  int year = 2021,
}) => {
  'id': id,
  'engine_slug': engine,
  'brand': 'Renault',
  'model': 'Clio',
  'generation': 'Clio 5',
  'year': year,
  'engine_name': '1.5 dCi 100 hp',
  'body_type': 'hatchback',
  'km': km,
  'km_updated_at': '2026-12-01T10:00:00.000',
  'plate': plate,
};

/// Uygulamayı sahte içerik API'si ve bellek içi önbellekle açar.
/// [prefs] verilirse SharedPreferences o değerlerle sıfırlanır; verilmezse önceki durum korunur
/// (uygulamanın kapatılıp yeniden açılmasını taklit etmek için).
Future<void> pumpApp(
  WidgetTester tester, {
  required FakeContentApi api,
  MemoryContentStore? store,
  Map<String, Object>? prefs,
  List<Override> extra = const [],
  FakeAdsService? ads,
}) async {
  if (prefs != null) SharedPreferences.setMockInitialValues(prefs);
  final s = store ?? MemoryContentStore();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        contentApiProvider.overrideWithValue(api),
        contentRepositoryProvider.overrideWith((ref) async => ContentRepository(api, s)),
        adsServiceProvider.overrideWithValue(ads ?? FakeAdsService()),
        ...extra,
      ],
      child: const ProjectAlphaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Uygulamanın yönlendiricisiyle bir rotaya gider (ekranda henüz tuşu olmayan rotalar için).
void goTo(WidgetTester tester, String location) {
  ProviderScope.containerOf(tester.element(find.byType(ProjectAlphaApp))).read(routerProvider).go(location);
}

/// Araç ekleme sayfasında bir alanı açıp listeden seçer.
Future<void> pickFrom(WidgetTester tester, String field, String item) async {
  await tester.tap(find.byKey(Key('dd-$field')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item).last);
  await tester.pumpAndSettle();
}

/// "Animasyonları kapat" erişilebilirlik ayarını açar: sürekli dönen yer tutucu animasyonlar durur,
/// böylece pumpAndSettle tamamlanır.
void disableAnimations(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
    disableAnimations: true,
  );
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// Hazır kullanıcıyla uygulamayı açıp bir bölüm sayfasına gider.
Future<void> openSection(WidgetTester tester, String section) async {
  disableAnimations(tester);
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
  await tester.tap(find.text(section == 'bakim' ? 'Bakım' : 'Tamir'));
  await tester.pumpAndSettle();
}

/// Sekme çubuğunda bir sekmeye dokunur (gerekirse kaydırarak).
Future<void> openTab(WidgetTester tester, String name) async {
  final tab = find.descendant(of: find.byType(TabBar), matching: find.text(name));
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

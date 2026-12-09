import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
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

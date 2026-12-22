import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/features/ads/ads_service.dart';
import 'package:projectalpha/features/ads/banner_slot.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

Future<void> pumpSlot(WidgetTester tester, FakeAdsService ads) => tester.pumpWidget(
  ProviderScope(
    overrides: [adsServiceProvider.overrideWithValue(ads)],
    child: const MaterialApp(home: Scaffold(body: BannerSlot())),
  ),
);

void main() {
  testWidgets('onay yoksa banner çizilmez', (tester) async {
    await pumpSlot(tester, FakeAdsService(canShowAds: false));
    expect(find.byKey(const Key('banner')), findsNothing);
  });

  testWidgets('reklam izni varsa banner çizilir', (tester) async {
    await pumpSlot(tester, FakeAdsService(canShowAds: true));
    expect(find.byKey(const Key('banner')), findsOneWidget);
  });

  testWidgets('onay sonradan gelince banner belirir', (tester) async {
    final ads = FakeAdsService(canShowAds: false);
    await pumpSlot(tester, ads);
    ads.canShowAds = true;
    await tester.pump();
    expect(find.byKey(const Key('banner')), findsOneWidget);
  });

  testWidgets(
    'karşılama, sözleşme, araç ekleme ve araç ana ekranında reklam yok; Tamir/Bakım sayfasında var',
    (tester) async {
      final ads = FakeAdsService(canShowAds: true);
      await pumpApp(tester, api: clioApi(), prefs: {}, ads: ads);
      expect(find.text('Başla'), findsOneWidget);
      expect(find.byType(BannerSlot), findsNothing);
      await tester.tap(find.text('Başla'));
      await tester.pumpAndSettle();
      expect(find.byType(BannerSlot), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, api: clioApi(), prefs: {'agreement_v1': true}, ads: ads);
      expect(find.text('Araç ekle'), findsOneWidget);
      expect(find.byType(BannerSlot), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, api: clioApi(), prefs: readyPrefs(), ads: ads);
      expect(find.byKey(const Key('banner')), findsNothing);
      await tester.tap(find.byKey(const Key('section-bakim')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('banner')), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('section-tamir')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('banner')), findsOneWidget);
    },
  );

  testWidgets('gerekliyse "Reklam tercihleri" menüden açılır', (tester) async {
    final ads = FakeAdsService(privacyOptionsRequired: true);
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs(), ads: ads);
    await tester.tap(find.byTooltip('Diğer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reklam tercihleri'));
    await tester.pumpAndSettle();
    expect(ads.privacyOptionsShown, 1);
  });

  testWidgets('gerekli değilse "Reklam tercihleri" menüde yok', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    await tester.tap(find.byTooltip('Diğer'));
    await tester.pumpAndSettle();
    expect(find.text('Hakkında'), findsOneWidget);
    expect(find.text('Reklam tercihleri'), findsNothing);
  });

  test('reklam yüklenemezse aralığı artan sınırlı sayıda yeniden denenir', () {
    expect([for (var i = 1; i <= 6; i++) adRetryDelay(i)?.inSeconds], [30, 60, 120, 240, 480, null]);
  });
}

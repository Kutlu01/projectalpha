import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/features/common/share_text.dart';
import 'package:projectalpha/ui/theme.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

void phone(WidgetTester tester) {
  disableAnimations(tester);
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
}

/// Fixture paketine istenen uyarı ışıklarını koyar.
FakeContentApi apiWith(void Function(Map<String, dynamic> bundle) change) {
  final b = readFixture('bundle_clio5_15dci.json');
  change(b);
  return FakeContentApi(bundles: {clioSlug: b}, catalog: readFixture('catalog.json'));
}

Map<String, Object?> light(String code, String name, String color, {required bool canDrive, int severity = 1}) => {
  'iso_code': code,
  'name': name,
  'color': color,
  'severity': severity,
  'meaning': 'Anlamı.',
  'what_to_do': 'Yapılacak.',
  'can_drive': canDrive,
  'notes': <String>[],
};

void main() {
  group('marka ve model seçimi', () {
    FakeContentApi manyBrands() {
      final c = readFixture('catalog.json');
      final clio = (c['brands'] as List).first as Map<String, dynamic>;
      c['brands'] = [
        for (final (slug, ad) in [('volvo', 'Volvo'), ('skoda', 'Škoda'), ('renault', 'Renault'), ('audi', 'Audi')])
          {...clio, 'slug': slug, 'name': ad},
      ];
      return FakeContentApi(bundles: {clioSlug: readFixture('bundle_clio5_15dci.json')}, catalog: c);
    }

    testWidgets('markalar alfabetik gelir, yazınca süzülür', (tester) async {
      phone(tester);
      await pumpApp(tester, api: manyBrands(), prefs: {'agreement_v1': true});
      await tester.tap(find.byKey(const Key('dd-brand')));
      await tester.pumpAndSettle();
      final ys = [for (final m in ['Audi', 'Renault', 'Škoda', 'Volvo']) tester.getTopLeft(find.text(m)).dy];
      expect(ys, [...ys]..sort());
      await tester.enterText(find.widgetWithText(TextField, 'Marka ara'), 'skod');
      await tester.pumpAndSettle();
      expect(find.text('Volvo'), findsNothing);
      await tester.tap(find.text('Škoda'));
      await tester.pumpAndSettle();
      expect(find.text('Škoda'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Marka ara'), findsNothing);
    });

    testWidgets('sonuç yoksa söyler', (tester) async {
      phone(tester);
      await pumpApp(tester, api: manyBrands(), prefs: {'agreement_v1': true});
      await tester.tap(find.byKey(const Key('dd-brand')));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Marka ara'), 'xyz');
      await tester.pumpAndSettle();
      expect(find.text('Sonuç yok'), findsOneWidget);
    });
  });

  testWidgets('araç bilgileri sayfası: kayıtlı değerler ve uyarı notu', (tester) async {
    phone(tester);
    final api = apiWith(
      (b) => b['specs'] = [
        {'key': 'tork', 'value': '260', 'unit': 'Nm'},
        {'key': 'lastik_olcusu', 'value': '185/65 R15'},
        {'key': 'yakit_deposu', 'value': '39', 'unit': 'L'},
        {'key': 'bilinmeyen_anahtar', 'value': 'x'},
      ],
    );
    await pumpApp(tester, api: api, prefs: readyPrefs());
    await tester.scrollUntilVisible(find.text('Araç bilgileri'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Araç bilgileri'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Tork'), findsOneWidget);
    expect(find.text('260 Nm'), findsOneWidget);
    expect(find.text('185/65 R15'), findsOneWidget);
    expect(find.text('39 L'), findsOneWidget);
    expect(find.text('Dizel'), findsOneWidget);
    expect(find.textContaining('bilinmeyen'), findsNothing);
    expect(find.textContaining('kapısının yanındaki etikete'), findsOneWidget);
  });

  group('uyarı ışıkları', () {
    FakeContentApi lights() => apiWith(
      (b) => b['warning_lights'] = [
        light('airbag', 'Hava yastığı uyarısı', 'kirmizi', canDrive: true, severity: 2),
        light('yag-basinci', 'Yağ basıncı uyarısı', 'kirmizi', canDrive: false, severity: 3),
        light('uzun-far', 'Uzun far', 'mavi', canDrive: true),
      ],
    );

    testWidgets('sürülebilen kırmızı ışık "Hemen durun" başlığı altında değil', (tester) async {
      phone(tester);
      await pumpApp(tester, api: lights(), prefs: readyPrefs());
      goTo(tester, '/section/tamir?tab=tamir-uyari-isiklari');
      await tester.pumpAndSettle();
      double y(String t) => tester.getTopLeft(find.text(t)).dy;
      expect(y('Kırmızı · Hemen durun'), lessThan(y('Yağ basıncı uyarısı')));
      expect(y('Yağ basıncı uyarısı'), lessThan(y('Kırmızı · Önemli uyarı')));
      expect(y('Kırmızı · Önemli uyarı'), lessThan(y('Hava yastığı uyarısı')));
    });

    testWidgets('sürülebilen kırmızı ışığın detayı ilgilenmek gerektiğini söyler', (tester) async {
      phone(tester);
      await pumpApp(tester, api: lights(), prefs: readyPrefs());
      goTo(tester, '/light/airbag');
      await tester.pumpAndSettle();
      expect(find.text('Hemen ilgilenin, dikkatli sürebilirsiniz'), findsOneWidget);
    });

    testWidgets('mavi ışıkta "Dikkatli sürebilirsiniz" yazmaz', (tester) async {
      phone(tester);
      await pumpApp(tester, api: lights(), prefs: readyPrefs());
      goTo(tester, '/light/uzun-far');
      await tester.pumpAndSettle();
      expect(find.text('Dikkatli sürebilirsiniz'), findsNothing);
      expect(find.text('Bilgi ışığı, sürebilirsiniz'), findsOneWidget);
    });

    testWidgets('ana sayfadaki "Bir ışık mı yandı?" ışık sekmesini açar', (tester) async {
      phone(tester);
      await pumpApp(tester, api: lights(), prefs: readyPrefs());
      await tester.tap(find.text('Bir ışık mı yandı?'));
      await tester.pumpAndSettle();
      expect(find.text('Kırmızı · Hemen durun'), findsOneWidget);
    });
  });

  testWidgets('ana sayfadan arama: rehber, ışık ve belirti bulunur', (tester) async {
    phone(tester);
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    await tester.tap(find.byKey(const Key('home-search')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'yag');
    await tester.pumpAndSettle();
    expect(find.text('Motor yağı seviye kontrolü'), findsOneWidget);
    expect(find.text('Yağ basıncı uyarısı'), findsOneWidget);
    expect(find.text('Yağ uyarı ışığı yandı'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'uzay mekiği');
    await tester.pumpAndSettle();
    expect(find.text('Sonuç yok'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'seviye kontrol');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Motor yağı seviye kontrolü'));
    await tester.pumpAndSettle();
    expect(find.text('Adımlar'), findsOneWidget);
  });

  group('arıza tespiti', () {
    const soru = 'Işık kırmızı mı ve motor çalışırken sürekli yanıyor mu?';

    testWidgets('önceki soru bir adım geri götürür', (tester) async {
      phone(tester);
      await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
      goTo(tester, '/diagnosis/yag-uyari-isigi-yandi');
      await tester.pumpAndSettle();
      expect(find.text('Önceki soru'), findsNothing);
      await tester.tap(find.text('Evet'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Önceki soru'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Önceki soru'));
      await tester.pumpAndSettle();
      expect(find.text(soru), findsOneWidget);
    });

    testWidgets('ustaya söylenecekler paylaşılır; plaka gitmez', (tester) async {
      phone(tester);
      final giden = <String>[];
      await pumpApp(
        tester,
        api: clioApi(),
        prefs: readyPrefs(plate: '34 AG 4560'),
        extra: [shareTextProvider.overrideWithValue((t) async => giden.add(t))],
      );
      goTo(tester, '/diagnosis/yag-uyari-isigi-yandi');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Evet'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Listeyi paylaş'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Listeyi paylaş'));
      await tester.pumpAndSettle();
      final t = giden.single;
      expect(t, contains('Renault Clio 5 · 1.5 dCi 100 hp'));
      expect(t, contains('45.000 km'));
      expect(t, contains('Yağ uyarı ışığı yandı'));
      expect(t, contains('$soru Evet'));
      expect(t, contains('Son yağ değişimi ne zaman yapıldı?'));
      expect(t, isNot(contains('34 AG')));
    });
  });

  group('rehber adımları', () {
    Future<void> openGuide(WidgetTester tester) async {
      goTo(tester, '/guide/motor-yagi-seviye-kontrolu');
      await tester.pumpAndSettle();
    }

    testWidgets('adım işaretlenir, sayfa kapanıp açılınca kalır, sıfırlanır', (tester) async {
      phone(tester);
      await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
      await openGuide(tester);
      expect(find.text('0 / 5 adım tamam'), findsOneWidget);
      final kutu = find.byKey(const Key('step-done-1'));
      await tester.scrollUntilVisible(kutu, 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(kutu);
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(kutu).value, isTrue);

      // Uygulama kapanıp yeniden açılır.
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, api: clioApi());
      await openGuide(tester);
      expect(find.text('1 / 5 adım tamam'), findsOneWidget);
      await tester.tap(find.text('Sıfırla'));
      await tester.pumpAndSettle();
      expect(find.text('0 / 5 adım tamam'), findsOneWidget);
      expect(find.text('Sıfırla'), findsNothing);
    });

    testWidgets('bir haftadan eski işaretler silinir', (tester) async {
      phone(tester);
      final eski = DateTime.now().subtract(const Duration(days: 8)).toIso8601String();
      await pumpApp(
        tester,
        api: clioApi(),
        prefs: {
          ...readyPrefs(),
          'guide_steps_v1': jsonEncode({
            'v1/motor-yagi-seviye-kontrolu': {'at': eski, 'steps': [1, 2]},
          }),
        },
      );
      await openGuide(tester);
      expect(find.text('0 / 5 adım tamam'), findsOneWidget);
    });
  });

  test('uyarı kutusu renkleri iki temada da okunaklı', () {
    double kontrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
    }

    for (final b in Brightness.values) {
      for (final c in [NoticeColors.safety(b), NoticeColors.danger(b)]) {
        expect(kontrast(c.text, c.background), greaterThan(4.5), reason: '$b');
        expect(c.background.computeLuminance() < 0.2, b == Brightness.dark);
      }
    }
  });
}

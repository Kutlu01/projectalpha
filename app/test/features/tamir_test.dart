import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/features/ads/banner_slot.dart';

import '../support/app_harness.dart';

Future<void> openSymptom(WidgetTester tester) async {
  await openSection(tester, 'tamir');
  await openTab(tester, 'Arıza Tespiti');
  await tester.tap(find.text('Yağ uyarı ışığı yandı'));
  await tester.pumpAndSettle();
  expect(find.text('Işık kırmızı mı ve motor çalışırken sürekli yanıyor mu?'), findsOneWidget);
}

Future<void> tapScrolled(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets("Uyarı Işıkları sekmesi: ilk satır 'Yağ basıncı uyarısı', kırmızılar önce", (tester) async {
    await openSection(tester, 'tamir');
    await openTab(tester, 'Uyarı Işıkları');
    final names = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title as Text).data)
        .toList();
    expect(names, ['Yağ basıncı uyarısı', 'Lastik basıncı uyarısı', 'Motor arıza lambası']);
  });

  testWidgets("ışık detayı: 'Sürmeye devam etmeyin', anlam ve ne yapmalı; reklam yok", (tester) async {
    await openSection(tester, 'tamir');
    await openTab(tester, 'Uyarı Işıkları');
    await tester.tap(find.text('Yağ basıncı uyarısı'));
    await tester.pumpAndSettle();
    expect(find.text('Sürmeye devam etmeyin'), findsOneWidget);
    expect(find.text('Ne anlama gelir?'), findsOneWidget);
    expect(find.text('Ne yapmalıyım?'), findsOneWidget);
    expect(find.byType(BannerSlot), findsNothing);
  });

  testWidgets("sarı ışık: 'Dikkatli sürebilirsiniz'", (tester) async {
    await openSection(tester, 'tamir');
    await openTab(tester, 'Uyarı Işıkları');
    await tester.tap(find.text('Motor arıza lambası'));
    await tester.pumpAndSettle();
    expect(find.text('Dikkatli sürebilirsiniz'), findsOneWidget);
  });

  testWidgets("arıza: 'Evet' → 'Ustaya gidin' ve 3 handover maddesi", (tester) async {
    await openSymptom(tester);
    await tester.tap(find.text('Evet'));
    await tester.pumpAndSettle();
    expect(find.text('Ustaya gidin'), findsOneWidget);
    expect(find.text('Ustaya söyleyecekleriniz'), findsOneWidget);
    for (final l in [
      'Işık ne zaman yandı?',
      'Son yağ değişimi ne zaman yapıldı?',
      'Işık yanarken motordan ses geldi mi?',
    ]) {
      await tester.scrollUntilVisible(find.text(l), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(l), findsOneWidget);
    }
  });

  testWidgets("arıza: 'Hayır...' → kontrol metni ustaya der; 'Rehberi aç' → işlem sayfası", (tester) async {
    await openSymptom(tester);
    await tester.tap(find.text('Hayır, kısa süre yanıp söndü'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ustaya'), findsOneWidget);
    expect(find.text('Ustaya gidin'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Ustaya giderseniz söyleyin'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ustaya söyleyecekleriniz'), findsNothing);
    await tapScrolled(tester, find.text('Rehberi aç'));
    expect(find.text('Gerekenler'), findsOneWidget);
    expect(find.text('Motor yağı seviye kontrolü'), findsOneWidget);
  });

  testWidgets('Baştan başla kök soruya döner', (tester) async {
    await openSymptom(tester);
    await tester.tap(find.text('Evet'));
    await tester.pumpAndSettle();
    expect(find.text('Işık kırmızı mı ve motor çalışırken sürekli yanıyor mu?'), findsNothing);
    await tapScrolled(tester, find.text('Baştan başla'));
    expect(find.text('Işık kırmızı mı ve motor çalışırken sürekli yanıyor mu?'), findsOneWidget);
    expect(find.text('Evet'), findsOneWidget);
  });

  testWidgets("bilinmeyen ışık ve belirti 'bulunamadı' gösterir", (tester) async {
    await openSection(tester, 'tamir');
    goTo(tester, '/light/yok');
    await tester.pumpAndSettle();
    expect(find.text('Uyarı ışığı bulunamadı.'), findsOneWidget);
    goTo(tester, '/diagnosis/yok');
    await tester.pumpAndSettle();
    expect(find.text('Belirti bulunamadı.'), findsOneWidget);
  });
}

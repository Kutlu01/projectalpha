import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/ui/risk_badge.dart';

import '../support/app_harness.dart';

List<String> tabNames(WidgetTester t) =>
    t.widgetList<Tab>(find.byType(Tab)).map((tab) => tab.text ?? ((tab.child as Text?)?.data ?? '')).toList();

void main() {
  testWidgets("Bakım sekmeleri: 'Motor Bakım','Yağ Bakım','İç Aksam Bakım','Dış Aksam Bakım'", (
    tester,
  ) async {
    await openSection(tester, 'bakim');
    expect(find.widgetWithText(AppBar, 'Bakım'), findsOneWidget);
    expect(tabNames(tester), ['Motor Bakım', 'Yağ Bakım', 'İç Aksam Bakım', 'Dış Aksam Bakım']);
  });

  testWidgets("Tamir sekmeleri 7 adet, ilk 'Motor', son 'Arıza Tespiti'", (tester) async {
    await openSection(tester, 'tamir');
    final names = tabNames(tester);
    expect(names.length, 7);
    expect(names.first, 'Motor');
    expect(names.last, 'Arıza Tespiti');
  });

  testWidgets("Yağ Bakım sekmesinde 'Motor yağı seviye kontrolü' kartı ve 'Risksiz'", (tester) async {
    await openSection(tester, 'bakim');
    await openTab(tester, 'Yağ Bakım');
    expect(find.text('Motor yağı seviye kontrolü'), findsOneWidget);
    expect(find.text('Risksiz'), findsOneWidget);
    expect(find.text('10 dk'), findsOneWidget);
  });

  testWidgets('karta dokununca işlem sayfası: adımlar, Güvenlik, alet çipi, adım uyarısı', (tester) async {
    await openSection(tester, 'bakim');
    await openTab(tester, 'Yağ Bakım');
    await tester.tap(find.text('Motor yağı seviye kontrolü'));
    await tester.pumpAndSettle();
    expect(find.text('Motor yağı seviye kontrolü'), findsWidgets);
    expect(find.byType(RiskBadge), findsOneWidget);
    expect(find.text('Kendin yapabilirsin'), findsOneWidget);
    expect(find.text('Güvenlik'), findsOneWidget);
    expect(find.text('Temiz bez'), findsOneWidget);
    final scroll = find.byType(Scrollable).first;
    for (final step in [
      'Aracı hazırlayın',
      'Bekleyin',
      'Yağ çubuğunu çıkarın',
      'Ölçün',
      'Sonucu değerlendirin',
    ]) {
      await tester.scrollUntilVisible(find.text(step), 300, scrollable: scroll);
      expect(find.text(step), findsOneWidget);
    }
    await tester.scrollUntilVisible(
      find.text('Motor sıcaksa parçalara dokunmayın.'),
      -300,
      scrollable: scroll,
    );
    expect(find.text('Motor sıcaksa parçalara dokunmayın.'), findsOneWidget);
    expect(find.byKey(const Key('step-asset-visual')), findsWidgets);
  });

  testWidgets("boş kategori (Kozmetik) 'Bu bölüm için içerik hazırlanıyor.'", (tester) async {
    await openSection(tester, 'tamir');
    await openTab(tester, 'Kozmetik');
    expect(find.text('Bu bölüm için içerik hazırlanıyor.'), findsOneWidget);
  });

  testWidgets("bilinmeyen slug → 'Rehber bulunamadı.'", (tester) async {
    await openSection(tester, 'tamir');
    goTo(tester, '/guide/yok-boyle-rehber');
    await tester.pumpAndSettle();
    expect(find.text('Rehber bulunamadı.'), findsOneWidget);
  });
}

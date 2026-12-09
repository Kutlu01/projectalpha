import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

FilledButton confirmButton(WidgetTester t) =>
    t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Tümünü onaylıyorum'));

Future<void> openAgreement(WidgetTester tester) async {
  await pumpApp(tester, api: clioApi(), prefs: {});
  await tester.tap(find.text('Başla'));
  await tester.pumpAndSettle();
}

Future<void> checkAll(WidgetTester tester, {int count = 5}) async {
  final boxes = find.byType(CheckboxListTile);
  for (var i = 0; i < count; i++) {
    await tester.ensureVisible(boxes.at(i));
    await tester.tap(boxes.at(i));
    await tester.pump();
  }
}

void main() {
  testWidgets('ilk açılışta karşılama → Başla → sözleşme', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: {});
    expect(find.text('Aracını tanı, bakımını kendin yap'), findsOneWidget);
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    expect(find.text('Kullanıcı sözleşmesi'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNWidgets(5));
  });

  testWidgets('madde işaretlenmeden onay pasif; 4/5 pasif; 5/5 aktif', (tester) async {
    await openAgreement(tester);
    expect(confirmButton(tester).onPressed, isNull);
    await checkAll(tester, count: 4);
    expect(confirmButton(tester).onPressed, isNull);
    final last = find.byType(CheckboxListTile).at(4);
    await tester.ensureVisible(last);
    await tester.tap(last);
    await tester.pump();
    expect(confirmButton(tester).onPressed, isNotNull);
    // Bir işaret kaldırılınca tekrar pasif.
    await tester.tap(last);
    await tester.pump();
    expect(confirmButton(tester).onPressed, isNull);
  });

  testWidgets('onay sonrası araç ekleme ekranı açılır', (tester) async {
    await openAgreement(tester);
    await checkAll(tester);
    await tester.tap(find.text('Tümünü onaylıyorum'));
    await tester.pumpAndSettle();
    expect(find.text('Araç ekle'), findsOneWidget);
  });

  testWidgets('sözleşmeden geri dönüp uygulama yeniden açılınca yine karşılama görünür', (tester) async {
    await openAgreement(tester);
    await checkAll(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Başla'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, api: clioApi());
    expect(find.text('Başla'), findsOneWidget);
  });

  testWidgets('onaylı ve garajı dolu kullanıcı doğrudan araç ana ekranına gelir', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    expect(find.text('Başla'), findsNothing);
    expect(find.text('Araç ekle'), findsNothing);
    expect(find.textContaining('Renault Clio 5 · 1.5 dCi 100 hp'), findsWidgets);
  });

  testWidgets('onaylı ama garajı boş kullanıcı araç eklemeye gider', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: {'agreement_v1': true});
    expect(find.text('Araç ekle'), findsOneWidget);
  });
}

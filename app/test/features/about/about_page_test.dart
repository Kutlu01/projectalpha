import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

void main() {
  testWidgets('Hakkında menüden açılır ve ODbL atfını gösterir', (tester) async {
    await pumpApp(tester, api: clioApi(), prefs: readyPrefs());
    await tester.tap(find.byTooltip('Diğer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hakkında'));
    await tester.pumpAndSettle();
    expect(find.text('Veri kaynakları'), findsOneWidget);
    expect(find.textContaining('gor3a/vehicle-makes-models'), findsWidgets);
    expect(find.textContaining('ODbL-1.0'), findsWidgets);
  });
}

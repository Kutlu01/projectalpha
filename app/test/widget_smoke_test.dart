import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/app.dart';

void main() {
  testWidgets('uygulama açılır', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ProjectAlphaApp()));
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}

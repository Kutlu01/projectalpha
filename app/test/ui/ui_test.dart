import 'dart:io';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectalpha/ui/plate_badge.dart';
import 'package:projectalpha/ui/readable_text.dart';
import 'package:projectalpha/ui/risk_badge.dart';
import 'package:projectalpha/ui/step_visual.dart';
import 'package:projectalpha/ui/theme.dart';
import 'package:projectalpha/ui/vehicle_silhouette.dart';
import 'package:projectalpha/ui/warning_light_icon.dart';

Future<void> pump(WidgetTester t, Widget w) => t.pumpWidget(
  MaterialApp(
    theme: buildLightTheme(),
    home: Scaffold(body: Center(child: w)),
  ),
);

Color? dotColor(WidgetTester t) =>
    ((t.widget<Container>(find.byKey(const Key('risk-dot'))).decoration!) as BoxDecoration).color;

void main() {
  testWidgets('RiskBadge 1/2/3 doğru etiket ve renk', (t) async {
    const cases = {
      1: ('Risksiz', Color(0xFF16A34A)),
      2: ('Dikkat', Color(0xFFEAB308)),
      3: ('Riskli · Ustaya bırak', Color(0xFFDC2626)),
    };
    for (final MapEntry(key: d, value: (label, color)) in cases.entries) {
      await pump(t, RiskBadge(difficulty: d));
      expect(find.text(label), findsOneWidget);
      expect(dotColor(t), color);
    }
  });

  testWidgets('RiskBadge compact yalnız nokta, etiket semantikte', (t) async {
    await pump(t, const RiskBadge(difficulty: 3, compact: true));
    expect(find.text('Riskli · Ustaya bırak'), findsNothing);
    expect(find.bySemanticsLabel('Riskli · Ustaya bırak'), findsOneWidget);
  });

  testWidgets('PlateBadge plakayı ve TR\'yi gösterir', (t) async {
    await pump(t, const PlateBadge(plate: '34 AG 4560'));
    expect(find.text('34 AG 4560'), findsOneWidget);
    expect(find.text('TR'), findsOneWidget);
  });

  testWidgets('VehicleSilhouette bilinmeyen tip için hatchback dosyasını kullanır', (t) async {
    await pump(t, const VehicleSilhouette(bodyType: 'uzay-gemisi'));
    final svg = t.widget<SvgPicture>(find.byType(SvgPicture));
    expect((svg.bytesLoader as SvgAssetLoader).assetName, 'assets/silhouettes/hatchback.svg');
    expect(find.bySemanticsLabel('Araç silüeti'), findsOneWidget);
  });

  testWidgets('VehicleSilhouette bilinen tip kendi dosyası', (t) async {
    await pump(t, const VehicleSilhouette(bodyType: 'suv'));
    final svg = t.widget<SvgPicture>(find.byType(SvgPicture));
    expect((svg.bytesLoader as SvgAssetLoader).assetName, 'assets/silhouettes/suv.svg');

    await pump(t, const VehicleSilhouette(bodyType: 'sw'));
    final swSvg = t.widget<SvgPicture>(find.byType(SvgPicture));
    expect((swSvg.bytesLoader as SvgAssetLoader).assetName, 'assets/silhouettes/wagon.svg');
  });

  testWidgets('ReadableText **kalın** parçayı kalın yazar', (t) async {
    await pump(t, const ReadableText('Aracı **düz bir zemine** park edin.'));
    final rich = t.widget<RichText>(find.byType(RichText).first);
    final spans = <TextSpan>[];
    rich.text.visitChildren((s) {
      if (s is TextSpan && s.text != null) spans.add(s);
      return true;
    });
    final bold = spans.where((s) => s.style?.fontWeight == FontWeight.w700).map((s) => s.text);
    expect(bold, ['düz bir zemine']);
    expect(spans.map((s) => s.text).join(), 'Aracı düz bir zemine park edin.');
  });

  testWidgets('StepVisual medya yoksa yer tutucu gösterir', (t) async {
    await pump(t, const StepVisual(media: null, supabaseUrl: 'https://x.supabase.co'));
    expect(find.byKey(const Key('step-placeholder')), findsOneWidget);
  });

  testWidgets('StepVisual ortak rehber adımı için yerel varlık fotoğrafı gösterir', (t) async {
    expect(stepVisualAsset('motor-yagi-seviye-kontrolu', 1), 'assets/steps/01-park-el-freni.webp');
    await pump(t, const StepVisual(media: null, supabaseUrl: '', guideSlug: 'motor-yagi-seviye-kontrolu', stepNo: 1));
    expect(find.byKey(const Key('step-asset-visual')), findsOneWidget);
    final clip = t.widget<ClipRRect>(find.byKey(const Key('step-asset-visual')));
    expect(clip.borderRadius, BorderRadius.circular(16));
    final img = t.widget<Image>(find.byType(Image));
    expect((img.height, img.fit, img.width), (160.0, BoxFit.cover, double.infinity));
  });

  testWidgets('StepVisual hazır olmayan sahnede asset denemeden yer tutucu gösterir', (t) async {
    expect(bundledStepVisuals['motor-yagi-seviye-kontrolu/3'], '03-yag-cubugu-cek-sil');
    expect(stepVisualAsset('motor-yagi-seviye-kontrolu', 3), isNull);
    await pump(t, const StepVisual(media: null, supabaseUrl: '', guideSlug: 'motor-yagi-seviye-kontrolu', stepNo: 3));
    expect(find.byKey(const Key('step-placeholder')), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  test('availableStepScenes, assets/steps klasöründeki dosyalarla birebir aynı', () {
    final dosyalar = {
      for (final f in Directory('assets/steps').listSync().whereType<File>())
        if (f.path.endsWith('.webp')) f.uri.pathSegments.last.replaceAll('.webp', ''),
    };
    expect(availableStepScenes, dosyalar);
    expect(bundledStepVisuals.values.toSet().containsAll(availableStepScenes), isTrue);
  });

  test('temalar: açık zemin ve tohum', () {
    expect(buildLightTheme().scaffoldBackgroundColor, const Color(0xFFF6F8FB));
    expect(buildDarkTheme().brightness, Brightness.dark);
  });

  testWidgets('WarningLightIcon bilinen kod için yerel SVG, bilinmeyen için yedek ikon kullanır', (t) async {
    await pump(t, const WarningLightIcon(isoCode: 'yag-basinci', color: 'kirmizi'));
    final svg = t.widget<SvgPicture>(find.byType(SvgPicture));
    expect((svg.bytesLoader as SvgAssetLoader).assetName, 'assets/lights/yag-basinci.svg');

    await pump(t, const WarningLightIcon(isoCode: 'bilinmeyen-kod', color: 'sari'));
    expect(find.byIcon(Icons.emergency_outlined), findsOneWidget);
  });
}

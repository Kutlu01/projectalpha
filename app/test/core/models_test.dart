import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/core/models/catalog.dart';
import 'package:projectalpha/core/models/vehicle_bundle.dart';

import '../support/fakes.dart';

void main() {
  test('katalog fixture çözülür', () {
    final c = Catalog.fromJson(readFixture('catalog.json'));
    expect(c.release, 1);
    expect(c.brands.single.name, 'Renault');
    expect(c.findEngine('renault-clio-5-15dci-100')?.fuel, 'dizel');
    expect(c.findEngine('yok'), isNull);
    expect(c.brands.single.models.single.generations.single.yearLabel, '2019–');
  });

  test('yıl etiketi bitiş yılı varsa aralık gösterir', () {
    final g = GenerationNode.fromJson(
        {'slug': 'clio-4', 'name': 'Clio 4', 'year_from': 2012, 'year_to': 2019, 'engines': []});
    expect(g.yearLabel, '2012–2019');
  });

  test('paket fixture çözülür', () {
    final b = VehicleBundle.fromJson(readFixture('bundle_clio5_15dci.json'));
    expect(b.categories.map((c) => c.slug).toList(), [
      'motor-bakim', 'uyari-isiklari', 'ekran-multimedya', 'lastik',
      'genel-bilgi', 'ariza-tespiti', 'ustaya-soyle'
    ]);
    expect(b.guidesIn('motor-bakim').single.steps.map((s) => s.stepNo), [1, 2, 3, 4, 5]);
    expect(b.guidesIn('lastik'), isEmpty);
    expect(b.vehicle.title, 'Renault Clio 5 · 1.5 dCi 100 hp');
    expect(b.vehicle.familyCode, 'K9K');
    expect(b.warningLights.first.color, 'kirmizi');
    expect(b.symptoms.single.handover.length, 3);
    expect(b.symptoms.single.nodes.where((n) => n.escalate).length, 1);
  });

  test('eksik alan FormatException', () {
    expect(() => VehicleBundle.fromJson({'release': 1}), throwsFormatException);
    expect(() => Catalog.fromJson({'brands': 'x'}), throwsFormatException);
  });
}

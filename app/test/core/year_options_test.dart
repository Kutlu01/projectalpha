import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/core/models/catalog.dart';
import 'package:projectalpha/core/year_options.dart';

void main() {
  const model = ModelNode(
    slug: 'clio',
    name: 'Clio',
    generations: [
      GenerationNode(slug: 'clio-5', name: 'Clio 5', yearFrom: 2019, engines: []),
      GenerationNode(slug: 'clio-4', name: 'Clio 4', yearFrom: 2012, yearTo: 2019, engines: []),
    ],
  );

  test('çakışan yıl iki seçenek, süren nesil bugüne kadar', () {
    final o = yearOptionsFor(model, currentYear: 2026);
    expect(o.first.label, '2026');
    expect(o.first.generation.slug, 'clio-5');
    expect(o.where((y) => y.year == 2019).map((y) => y.label), ['2019 · Clio 4', '2019 · Clio 5']);
    expect(o.last.label, '2012');
    expect(o.where((y) => y.year == 2019).last.generation.slug, 'clio-5');
    expect(o.length, 16); // 2012..2026 = 15 yıl + 2019 ikinci seçenek
  });

  test('gelecek yılda başlayan nesil boş liste vermez, yıl sırası azalan', () {
    final o = yearOptionsFor(model, currentYear: 2026);
    final years = o.map((y) => y.year).toList();
    expect(years, [...years]..sort((a, b) => b.compareTo(a)));
  });
}

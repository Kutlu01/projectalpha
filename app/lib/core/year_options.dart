import 'models/catalog.dart';

class YearOption {
  const YearOption({required this.year, required this.generation, required this.label});

  final int year;
  final GenerationNode generation;
  final String label;

  /// Seçenek listesi her çizimde yeniden kurulur; aynı yıl ve nesil aynı seçimdir.
  @override
  bool operator ==(Object other) => other is YearOption && other.year == year && other.generation == generation;

  @override
  int get hashCode => Object.hash(year, generation);
}

/// Modelin yıl seçenekleri, azalan sırada. Bir yıl birden fazla nesle düşüyorsa her nesil
/// ayrı seçenektir ve etiket `'2019 · Clio 4'` olur; nesiller o yıl içinde `yearFrom` artan sıradadır.
/// Üretimi süren nesil (`yearTo == null`) [currentYear]'a kadar uzanır.
List<YearOption> yearOptionsFor(ModelNode model, {required int currentYear}) {
  final byYear = <int, List<GenerationNode>>{};
  for (final g in model.generations) {
    final to = g.yearTo ?? currentYear;
    for (var y = g.yearFrom; y <= to; y++) {
      byYear.putIfAbsent(y, () => []).add(g);
    }
  }
  final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final y in years)
      for (final g in byYear[y]!..sort((a, b) => a.yearFrom.compareTo(b.yearFrom)))
        YearOption(year: y, generation: g, label: byYear[y]!.length > 1 ? '$y · ${g.name}' : '$y'),
  ];
}

import 'json_read.dart';

/// `get_catalog()` RPC çıktısı: marka > model > nesil > motor ağacı.
class Catalog {
  const Catalog({required this.release, required this.brands});

  factory Catalog.fromJson(Map<String, dynamic> j) =>
      Catalog(release: req<int>(j, 'release'), brands: reqList(j, 'brands', BrandNode.fromJson));

  final int release;
  final List<BrandNode> brands;

  EngineRef? findEngine(String slug) {
    for (final b in brands) {
      for (final m in b.models) {
        for (final g in m.generations) {
          for (final e in g.engines) {
            if (e.slug == slug) return e;
          }
        }
      }
    }
    return null;
  }
}

class BrandNode {
  const BrandNode({required this.slug, required this.name, required this.models});

  factory BrandNode.fromJson(Map<String, dynamic> j) =>
      BrandNode(slug: req(j, 'slug'), name: req(j, 'name'), models: reqList(j, 'models', ModelNode.fromJson));

  final String slug;
  final String name;
  final List<ModelNode> models;
}

class ModelNode {
  const ModelNode({required this.slug, required this.name, required this.generations});

  factory ModelNode.fromJson(Map<String, dynamic> j) => ModelNode(
    slug: req(j, 'slug'),
    name: req(j, 'name'),
    generations: reqList(j, 'generations', GenerationNode.fromJson),
  );

  final String slug;
  final String name;
  final List<GenerationNode> generations;
}

class GenerationNode {
  const GenerationNode({
    required this.slug,
    required this.name,
    required this.yearFrom,
    this.yearTo,
    this.bodyTypes = const [],
    required this.engines,
  });

  factory GenerationNode.fromJson(Map<String, dynamic> j) => GenerationNode(
    slug: req(j, 'slug'),
    name: req(j, 'name'),
    yearFrom: req(j, 'year_from'),
    yearTo: opt(j, 'year_to'),
    bodyTypes: (opt<List<dynamic>>(j, 'body_types') ?? const []).cast<String>(),
    engines: reqList(j, 'engines', EngineRef.fromJson),
  );

  final String slug;
  final String name;
  final int yearFrom;
  final int? yearTo;

  /// Gövde tipleri (`hatchback`, `sedan`, `suv`, `wagon`); eski önbellekte yoksa boş.
  final List<String> bodyTypes;
  final List<EngineRef> engines;

  String get yearLabel => '$yearFrom–${yearTo ?? ''}';
}

class EngineRef {
  const EngineRef({
    required this.slug,
    required this.displayName,
    this.powerHp,
    this.transmission,
    required this.fuel,
  });

  factory EngineRef.fromJson(Map<String, dynamic> j) => EngineRef(
    slug: req(j, 'slug'),
    displayName: req(j, 'display_name'),
    powerHp: opt(j, 'power_hp'),
    transmission: opt(j, 'transmission'),
    fuel: req(j, 'fuel'),
  );

  final String slug;
  final String displayName;
  final int? powerHp;
  final String? transmission;
  final String fuel;
}

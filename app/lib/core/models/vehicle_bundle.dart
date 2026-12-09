import 'catalog.dart';
import 'json_read.dart';

/// `get_vehicle_bundle(slug)` RPC çıktısı: bir motorun internetsiz kullanılacak tüm içeriği.
class VehicleBundle {
  const VehicleBundle({
    required this.release,
    required this.vehicle,
    required this.categories,
    required this.specs,
    required this.guides,
    required this.warningLights,
    required this.symptoms,
  });

  factory VehicleBundle.fromJson(Map<String, dynamic> j) => VehicleBundle(
    release: req(j, 'release'),
    vehicle: VehicleInfo.fromJson(req(j, 'vehicle')),
    categories: reqList(j, 'categories', CategoryInfo.fromJson),
    specs: reqList(j, 'specs', SpecItem.fromJson),
    guides: reqList(j, 'guides', Guide.fromJson),
    warningLights: reqList(j, 'warning_lights', WarningLight.fromJson),
    symptoms: reqList(j, 'symptoms', Symptom.fromJson),
  );

  final int release;
  final VehicleInfo vehicle;
  final List<CategoryInfo> categories;
  final List<SpecItem> specs;
  final List<Guide> guides;
  final List<WarningLight> warningLights;
  final List<Symptom> symptoms;

  /// Bir bölümün (`tamir`/`bakim`) kategorileri, `sort` sırasıyla.
  List<CategoryInfo> categoriesIn(String section) =>
      categories.where((c) => c.section == section).toList()..sort((a, b) => a.sort.compareTo(b.sort));

  List<Guide> guidesIn(String categorySlug) =>
      guides.where((g) => g.category == categorySlug).toList(growable: false);
}

class VehicleInfo {
  const VehicleInfo({
    required this.brand,
    required this.model,
    required this.generation,
    required this.yearFrom,
    this.yearTo,
    required this.engine,
    required this.familyCode,
    this.bodyType = 'hatchback',
  });

  factory VehicleInfo.fromJson(Map<String, dynamic> j) {
    final e = req<Map<String, dynamic>>(j, 'engine');
    return VehicleInfo(
      brand: req(j, 'brand'),
      model: req(j, 'model'),
      generation: req(j, 'generation'),
      yearFrom: req(j, 'year_from'),
      yearTo: opt(j, 'year_to'),
      engine: EngineRef.fromJson(e),
      familyCode: req(e, 'family_code'),
      bodyType: opt<String>(j, 'body_type') ?? 'hatchback',
    );
  }

  final String brand;
  final String model;
  final String generation;
  final int yearFrom;
  final int? yearTo;
  final EngineRef engine;
  final String familyCode;

  /// Silüet için gövde tipi; bilinmiyorsa `hatchback`.
  final String bodyType;

  String get title => '$brand $generation · ${engine.displayName}';
}

class CategoryInfo {
  const CategoryInfo({
    required this.slug,
    required this.name,
    required this.icon,
    required this.sort,
    required this.section,
  });

  factory CategoryInfo.fromJson(Map<String, dynamic> j) => CategoryInfo(
    slug: req(j, 'slug'),
    name: req(j, 'name'),
    icon: req(j, 'icon'),
    sort: req(j, 'sort'),
    section: req(j, 'section'),
  );

  final String slug;
  final String name;
  final String icon;
  final int sort;

  /// `tamir` ya da `bakim`.
  final String section;
}

class SpecItem {
  const SpecItem({required this.key, required this.value, this.unit});

  factory SpecItem.fromJson(Map<String, dynamic> j) =>
      SpecItem(key: req(j, 'key'), value: req(j, 'value'), unit: opt(j, 'unit'));

  final String key;
  final String value;
  final String? unit;
}

class MediaRef {
  const MediaRef({required this.kind, required this.path, required this.altText});

  factory MediaRef.fromJson(Map<String, dynamic> j) =>
      MediaRef(kind: req(j, 'kind'), path: req(j, 'path'), altText: req(j, 'alt_text'));

  final String kind;
  final String path;
  final String altText;
}

MediaRef? _media(Map<String, dynamic> j) {
  final m = opt<Map<String, dynamic>>(j, 'media');
  return m == null ? null : MediaRef.fromJson(m);
}

class Guide {
  const Guide({
    required this.slug,
    required this.category,
    required this.title,
    required this.summary,
    required this.difficulty,
    required this.durationMin,
    required this.diyAllowed,
    this.safetyNotes,
    required this.version,
    required this.steps,
    required this.tools,
    required this.parts,
  });

  factory Guide.fromJson(Map<String, dynamic> j) => Guide(
    slug: req(j, 'slug'),
    category: req(j, 'category'),
    title: req(j, 'title'),
    summary: req(j, 'summary'),
    difficulty: req(j, 'difficulty'),
    durationMin: req(j, 'duration_min'),
    diyAllowed: req(j, 'diy_allowed'),
    safetyNotes: opt(j, 'safety_notes'),
    version: req(j, 'version'),
    steps: reqList(j, 'steps', GuideStep.fromJson),
    tools: reqList(j, 'tools', GuideTool.fromJson),
    parts: reqList(j, 'parts', GuidePart.fromJson),
  );

  final String slug;
  final String category;
  final String title;
  final String summary;

  /// 1 = Kolay, 2 = Orta, 3 = Ustaya bırak
  final int difficulty;
  final int durationMin;
  final bool diyAllowed;
  final String? safetyNotes;
  final int version;
  final List<GuideStep> steps;
  final List<GuideTool> tools;
  final List<GuidePart> parts;
}

class GuideStep {
  const GuideStep({
    required this.stepNo,
    required this.title,
    required this.bodyMd,
    this.warning,
    this.media,
  });

  factory GuideStep.fromJson(Map<String, dynamic> j) => GuideStep(
    stepNo: req(j, 'step_no'),
    title: req(j, 'title'),
    bodyMd: req(j, 'body_md'),
    warning: opt(j, 'warning'),
    media: _media(j),
  );

  final int stepNo;
  final String title;
  final String bodyMd;
  final String? warning;
  final MediaRef? media;
}

class GuideTool {
  const GuideTool({required this.name, this.icon, this.note});

  factory GuideTool.fromJson(Map<String, dynamic> j) =>
      GuideTool(name: req(j, 'name'), icon: opt(j, 'icon'), note: opt(j, 'note'));

  final String name;
  final String? icon;
  final String? note;
}

class GuidePart {
  const GuidePart({required this.partType, required this.spec, this.quantity});

  factory GuidePart.fromJson(Map<String, dynamic> j) =>
      GuidePart(partType: req(j, 'part_type'), spec: req(j, 'spec'), quantity: opt(j, 'quantity'));

  final String partType;
  final String spec;
  final String? quantity;
}

class WarningLight {
  const WarningLight({
    required this.isoCode,
    required this.name,
    required this.color,
    required this.severity,
    required this.meaning,
    required this.whatToDo,
    required this.canDrive,
    this.media,
    required this.notes,
  });

  factory WarningLight.fromJson(Map<String, dynamic> j) => WarningLight(
    isoCode: req(j, 'iso_code'),
    name: req(j, 'name'),
    color: req(j, 'color'),
    severity: req(j, 'severity'),
    meaning: req(j, 'meaning'),
    whatToDo: req(j, 'what_to_do'),
    canDrive: req(j, 'can_drive'),
    media: _media(j),
    notes: req<List<dynamic>>(j, 'notes').cast<String>(),
  );

  final String isoCode;
  final String name;

  /// kirmizi | sari | yesil | mavi
  final String color;

  /// 3 = hemen dur
  final int severity;
  final String meaning;
  final String whatToDo;
  final bool canDrive;
  final MediaRef? media;
  final List<String> notes;
}

class Symptom {
  const Symptom({
    required this.slug,
    required this.title,
    required this.category,
    required this.nodes,
    required this.handover,
  });

  factory Symptom.fromJson(Map<String, dynamic> j) => Symptom(
    slug: req(j, 'slug'),
    title: req(j, 'title'),
    category: req(j, 'category'),
    nodes: reqList(j, 'nodes', DiagNode.fromJson),
    handover: reqList(j, 'handover', HandoverItem.fromJson),
  );

  final String slug;
  final String title;
  final String category;
  final List<DiagNode> nodes;
  final List<HandoverItem> handover;
}

class DiagNode {
  const DiagNode({
    required this.id,
    this.parentId,
    required this.sort,
    this.question,
    this.answerLabel,
    this.checkText,
    this.resultGuide,
    required this.escalate,
  });

  factory DiagNode.fromJson(Map<String, dynamic> j) => DiagNode(
    id: req(j, 'id'),
    parentId: opt(j, 'parent_id'),
    sort: req(j, 'sort'),
    question: opt(j, 'question'),
    answerLabel: opt(j, 'answer_label'),
    checkText: opt(j, 'check_text'),
    resultGuide: opt(j, 'result_guide'),
    escalate: req(j, 'escalate'),
  );

  final int id;
  final int? parentId;
  final int sort;
  final String? question;
  final String? answerLabel;
  final String? checkText;
  final String? resultGuide;
  final bool escalate;
}

class HandoverItem {
  const HandoverItem({required this.label, this.hint});

  factory HandoverItem.fromJson(Map<String, dynamic> j) =>
      HandoverItem(label: req(j, 'label'), hint: opt(j, 'hint'));

  final String label;
  final String? hint;
}

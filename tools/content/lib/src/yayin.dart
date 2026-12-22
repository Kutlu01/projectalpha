import 'bulgu.dart';
import 'hedef.dart';
import 'kontrol.dart';
import 'model.dart';
import 'ozet.dart';
import 'projeksiyon.dart';
import 'sql.dart';

class YayinPlani {
  YayinPlani({
    required this.yazilacak,
    required this.eslesen,
    required this.silinecek,
    required this.onayBekleyen,
    required this.canlidaTaslak,
    required this.aracFazla,
    required this.aracGizli,
    required this.release,
    required this.sil,
    required this.ozetler,
  });

  /// Yazılacak öğe anahtarları (`tur/anahtar`).
  final List<String> yazilacak;

  /// Veritabanında zaten aynı duran, yalnız özeti kaydedilecek öğeler.
  final List<String> eslesen;

  /// Veritabanında olup dosyalarda hiç olmayan yayındaki öğeler (yalnız `sil` ile silinir).
  final List<String> silinecek;

  /// Dosyada onayı geçerli olmayan ama veritabanında bulunan öğeler: canlıdaki eski hâli kalır.
  final List<String> onayBekleyen;

  /// Veritabanında `draft`/`review` duran rehber slug'ları: dokunulmaz.
  final List<String> canlidaTaslak;

  /// Veritabanında olup dosyada olmayan araç düğümleri: silinmez, raporlanır.
  final List<String> aracFazla;

  /// Veritabanında bulunan ama dosyada `yayinda: false` olan araç düğümleri: gizlenmez, silinmez.
  final List<String> aracGizli;

  /// Planın dayandığı `content_release` değeri.
  final int release;
  final bool sil;

  /// Yazılacak ve eşleşen öğelerin projeksiyon özetleri.
  final Map<String, String> ozetler;

  bool get degisiklikVar => yazilacak.isNotEmpty || (sil && silinecek.isNotEmpty);
}

class YayinSonucu {
  YayinSonucu(this.plan, this.sql, this.dogrulama, {this.dogrulamaHatasi});
  final YayinPlani plan;
  final String sql;

  /// Yayın uygulandı ama doğrulama sorgusu okunamadıysa nedeni.
  final String? dogrulamaHatasi;

  /// `{release, motorlar: {slug: rehber sayısı}}`; kuru çalıştırmada null.
  final Map<String, Object?>? dogrulama;
}

YayinPlani planla(IcerikDeposu depo, Map<String, Object?> dbDurum, {bool sil = false}) {
  final dosya = dosyaProjeksiyonu(depo);
  final sync = (dbDurum['sync'] as Map? ?? const {}).cast<String, Object?>();
  final ogeler = (dbDurum['ogeler'] as Map? ?? const {}).cast<String, Object?>();
  final durumlar = (dbDurum['rehber_durumlari'] as Map? ?? const {}).cast<String, Object?>();
  final dbIsiklar = (dbDurum['isiklar'] as List? ?? const []).cast<String>().toSet();
  final dbBelirtiler = (dbDurum['belirtiler'] as List? ?? const []).cast<String>().toSet();

  final yazilacak = <String>[], eslesen = <String>[], ozetler = <String, String>{};
  for (final e in dosya.entries) {
    final ozet = projeksiyonOzeti(e.value);
    final kayit = sync[e.key];
    if (kayit != null) {
      if (kayit != ozet) {
        yazilacak.add(e.key);
        ozetler[e.key] = ozet;
      }
      continue;
    }
    final parca = e.key.split('/');
    final yayinda = parca[0] != 'rehber' || durumlar[parca[1]] == 'published';
    final esit = ogeler.containsKey(e.key) && kanonikJson(ogeler[e.key]) == kanonikJson(e.value);
    (yayinda && esit ? eslesen : yazilacak).add(e.key);
    ozetler[e.key] = ozet;
  }

  bool dbde(OnayliOge o) => switch (o) {
    Rehber r => durumlar[r.slug] == 'published',
    Isik i => dbIsiklar.contains(i.kod),
    Belirti b => dbBelirtiler.contains(b.slug),
    _ => false,
  };
  final onayBekleyen = [
    for (final o in depo.onayliOgeler)
      if (!o.onayli && dbde(o)) '${o.tur}/${o.anahtar}',
  ];

  final dosyaRehber = depo.rehberler.map((r) => r.slug).toSet();
  final dosyaIsik = depo.isiklar.map((i) => i.kod).toSet();
  final dosyaBelirti = depo.belirtiler.map((s) => s.slug).toSet();
  final silinecek = [
    for (final e in durumlar.entries)
      if (e.value == 'published' && !dosyaRehber.contains(e.key)) 'rehber/${e.key}',
    for (final k in dbIsiklar)
      if (!dosyaIsik.contains(k)) 'isik/$k',
    for (final k in dbBelirtiler)
      if (!dosyaBelirti.contains(k)) 'belirti/$k',
  ];
  final canlidaTaslak = [
    for (final e in durumlar.entries)
      if (e.value != 'published' && !yazilacak.contains('rehber/${e.key}')) e.key,
  ];

  return YayinPlani(
    yazilacak: yazilacak,
    eslesen: eslesen,
    silinecek: silinecek,
    onayBekleyen: onayBekleyen,
    canlidaTaslak: canlidaTaslak,
    aracFazla: (dbDurum['arac_fazla'] as List? ?? const []).cast<String>(),
    aracGizli: (dbDurum['arac_gizli'] as List? ?? const []).cast<String>(),
    release: (dbDurum['release'] as num).toInt(),
    sil: sil,
    ozetler: ozetler,
  );
}

/// Kapsamın veritabanı kimliğini veren SQL ifadesi (`hepsi` için null).
String kapsamIdSql(Kapsam k) {
  final p = k.ref?.split('/') ?? const <String>[];
  return switch (k.tur) {
    KapsamTuru.hepsi => 'null',
    KapsamTuru.marka => '(select id from brand where slug = ${sqlMetin(p[0])})',
    KapsamTuru.model =>
      '(select m.id from model m join brand b on b.id = m.brand_id '
          'where b.slug = ${sqlMetin(p[0])} and m.slug = ${sqlMetin(p[1])})',
    KapsamTuru.nesil =>
      '(select g.id from generation g join model m on m.id = g.model_id '
          'join brand b on b.id = m.brand_id where b.slug = ${sqlMetin(p[0])} and m.slug = ${sqlMetin(p[1])} '
          'and g.slug = ${sqlMetin(p[2])})',
    KapsamTuru.motorAilesi => '(select id from engine_family where code = ${sqlMetin(k.ref)})',
    KapsamTuru.motor => '(select id from engine where slug = ${sqlMetin(k.ref)})',
  };
}

/// Gövdede geçmeyen bir dolar tırnağı etiketi seçip `do` bloğu üretir.
String _do(String govde) {
  var etiket = r'$icerik$';
  var n = 0;
  while (govde.contains(etiket)) {
    etiket = '\$icerik${++n}\$';
  }
  return 'do $etiket\n$govde\n$etiket;';
}

String _medyaKorumasi(String? yol) => yol == null
    ? ''
    : '${_do("begin if not exists (select 1 from media where path = ${sqlMetin(yol)}) then "
      "raise exception '%', ${sqlMetin('medya bulunamadı: $yol')}; end if; end")}\n';

String _medyaId(String? yol) => yol == null ? 'null' : '(select id from media where path = ${sqlMetin(yol)})';

String _aracAgaciSql(Araclar a) {
  final s = StringBuffer(_aileSql(a));
  for (final b in a.markalar.where((x) => x.yayinda)) {
    s.write(_markaSql(b));
  }
  return s.toString();
}

String _aileSql(Araclar a) {
  final s = StringBuffer('-- araç ağacı\n');
  for (final f in a.aileler) {
    s.writeln(
      'insert into engine_family (code, name, fuel) values (${sqlMetin(f.kod)}, ${sqlMetin(f.ad)}, '
      '${sqlMetin(f.yakit)}) on conflict (code) do update set name = excluded.name, fuel = excluded.fuel;',
    );
  }
  return s.toString();
}

String _markaSql(Marka b) {
  final s = StringBuffer();
  s.writeln(
    'insert into brand (slug, name, sort) values (${sqlMetin(b.slug)}, ${sqlMetin(b.ad)}, ${b.sira}) '
    'on conflict (slug) do update set name = excluded.name, sort = excluded.sort;',
  );
  for (final m in b.modeller.where((x) => x.yayinda)) {
    s.writeln(
      'insert into model (brand_id, slug, name, sort) select id, ${sqlMetin(m.slug)}, ${sqlMetin(m.ad)}, '
      '${m.sira} from brand where slug = ${sqlMetin(b.slug)} '
      'on conflict (brand_id, slug) do update set name = excluded.name, sort = excluded.sort;',
    );
    final modelId = kapsamIdSql(Kapsam(KapsamTuru.model, '${b.slug}/${m.slug}', 0));
    for (final n in m.nesiller.where((x) => x.yayinda)) {
      s.writeln(
        'insert into generation (model_id, slug, name, year_from, year_to, body_types) values ($modelId, '
        '${sqlMetin(n.slug)}, ${sqlMetin(n.ad)}, ${n.yilBaslangic}, ${sqlSayi(n.yilBitis)}, ${sqlDizi(n.govde)}) '
        'on conflict (model_id, slug) do update set name = excluded.name, year_from = excluded.year_from, '
        'year_to = excluded.year_to, body_types = excluded.body_types;',
      );
      final nesilId = kapsamIdSql(Kapsam(KapsamTuru.nesil, '${b.slug}/${m.slug}/${n.slug}', 0));
      for (final e in n.motorlar.where((x) => x.yayinda)) {
        final aile = kapsamIdSql(Kapsam(KapsamTuru.motorAilesi, e.aile, 0));
        s.writeln(
          'insert into engine (generation_id, engine_family_id, slug, display_name, power_hp, transmission) '
          'values ($nesilId, $aile, ${sqlMetin(e.slug)}, ${sqlMetin(e.ad)}, ${sqlSayi(e.gucHp)}, '
          '${sqlMetin(e.sanziman)}) on conflict (slug) do update set generation_id = excluded.generation_id, '
          'engine_family_id = excluded.engine_family_id, display_name = excluded.display_name, '
          'power_hp = excluded.power_hp, transmission = excluded.transmission;',
        );
        final motorId = kapsamIdSql(Kapsam(KapsamTuru.motor, e.slug, 0));
        s.writeln('delete from spec where engine_id = $motorId;');
        for (final d in e.degerler) {
          s.writeln(
            'insert into spec (engine_id, key, value, unit, source_note) values ($motorId, '
            '${sqlMetin(d.anahtar)}, ${sqlMetin(d.deger)}, ${sqlMetin(d.birim)}, ${sqlMetin(d.kaynak)});',
          );
        }
      }
    }
  }
  return s.toString();
}

String _aletlerSql(List<Alet> aletler) => [
  '-- aletler',
  for (final t in aletler)
    'insert into tool (name, icon) values (${sqlMetin(t.ad)}, ${sqlMetin(t.simge)}) '
        'on conflict (name) do update set icon = excluded.icon;',
].join('\n');

String _rehberSql(Rehber r, Araclar a) {
  final slug = sqlMetin(r.slug);
  final id = '(select id from guide where slug = $slug)';
  final s = StringBuffer('-- rehber ${r.slug}\n');
  for (final x in r.adimlar) {
    s.write(_medyaKorumasi(x.medya));
  }
  s.writeln(
    'insert into guide (slug, category_id, title, summary, difficulty, duration_min, diy_allowed, '
    'safety_notes, status) select $slug, id, ${sqlMetin(r.baslik)}, ${sqlMetin(r.ozet)}, ${r.zorluk}, '
    '${r.sureDk}, ${sqlMantik(r.kendinYap)}, ${sqlMetin(r.guvenlik)}, \'published\' from category '
    'where slug = ${sqlMetin(r.kategori)} on conflict (slug) do update set category_id = excluded.category_id, '
    'title = excluded.title, summary = excluded.summary, difficulty = excluded.difficulty, '
    'duration_min = excluded.duration_min, diy_allowed = excluded.diy_allowed, '
    "safety_notes = excluded.safety_notes, status = 'published', version = guide.version + 1;",
  );
  for (final t in ['guide_step', 'guide_tool', 'guide_part', 'guide_applicability']) {
    s.writeln('delete from $t where guide_id = $id;');
  }
  var no = 0;
  for (final x in r.adimlar) {
    s.writeln(
      'insert into guide_step (guide_id, step_no, title, body_md, media_id, warning) values ($id, ${++no}, '
      '${sqlMetin(x.baslik)}, ${sqlMetin(x.metin)}, ${_medyaId(x.medya)}, ${sqlMetin(x.uyari)});',
    );
  }
  for (final t in r.aletler) {
    s.writeln(
      'insert into guide_tool (guide_id, tool_id, note) select $id, id, ${sqlMetin(t.not)} from tool '
      'where name = ${sqlMetin(t.ad)};',
    );
  }
  for (final p in r.parcalar) {
    s.writeln(
      'insert into guide_part (guide_id, part_type, spec, quantity) values ($id, ${sqlMetin(p.tur)}, '
      '${sqlMetin(p.ozellik ?? '')}, ${sqlMetin(p.miktar)});',
    );
  }
  for (final k in r.uygulanir.where((k) => aracDugumuYayinda(a, k))) {
    s.writeln(
      'insert into guide_applicability (guide_id, scope, scope_id) values ($id, ${sqlMetin(k.tur.dbAdi)}, '
      '${kapsamIdSql(k)});',
    );
  }
  return s.toString();
}

String _isikSql(Isik i, Araclar a) {
  final kod = sqlMetin(i.kod);
  final id = '(select id from warning_light where iso_code = $kod)';
  final s = StringBuffer('-- ışık ${i.kod}\n')..write(_medyaKorumasi(i.medya));
  s.writeln(
    'insert into warning_light (iso_code, name, color, severity, meaning, what_to_do, can_drive, svg_media_id) '
    'values ($kod, ${sqlMetin(i.ad)}, ${sqlMetin(i.renk)}, ${i.onem}, ${sqlMetin(i.anlami)}, '
    '${sqlMetin(i.neYapmali)}, ${sqlMantik(i.surulebilir)}, ${_medyaId(i.medya)}) on conflict (iso_code) do update '
    'set name = excluded.name, color = excluded.color, severity = excluded.severity, meaning = excluded.meaning, '
    'what_to_do = excluded.what_to_do, can_drive = excluded.can_drive, svg_media_id = excluded.svg_media_id;',
  );
  s.writeln('delete from warning_light_variant where warning_light_id = $id;');
  for (final n in i.notlar.where((n) => aracDugumuYayinda(a, n.kapsam))) {
    s.writeln(
      'insert into warning_light_variant (warning_light_id, scope, scope_id, note) values ($id, '
      '${sqlMetin(n.kapsam.tur.dbAdi)}, ${kapsamIdSql(n.kapsam)}, ${sqlMetin(n.metin)});',
    );
  }
  return s.toString();
}

String _belirtiSql(Belirti b) {
  final slug = sqlMetin(b.slug);
  final s = StringBuffer('-- belirti ${b.slug}\n');
  s.writeln(
    'insert into symptom (slug, title, category_id) select $slug, ${sqlMetin(b.baslik)}, id from category '
    'where slug = ${sqlMetin(b.kategori)} on conflict (slug) do update set title = excluded.title, '
    'category_id = excluded.category_id;',
  );
  s.writeln('delete from diag_node where symptom_id = (select id from symptom where slug = $slug);');
  s.writeln('delete from handover_item where symptom_id = (select id from symptom where slug = $slug);');
  var sayac = 0;
  final govde = StringBuffer();
  void dugum(Dugum d, String ebeveyn, int sira) {
    final ad = 'n${sayac++}';
    final rehber = d.rehber == null ? 'null' : '(select id from guide where slug = ${sqlMetin(d.rehber)})';
    govde.writeln(
      '  insert into diag_node (symptom_id, parent_id, sort, question, answer_label, check_text, '
      'result_guide_id, escalate) values (s, $ebeveyn, $sira, ${sqlMetin(d.soru)}, ${sqlMetin(d.etiket)}, '
      '${sqlMetin(d.kontrol)}, $rehber, ${sqlMantik(d.ustayaGit)}) returning id into $ad;',
    );
    for (var i = 0; i < d.cevaplar.length; i++) {
      dugum(d.cevaplar[i], ad, i);
    }
  }

  dugum(b.akis, 'null', 0);
  final degiskenler = [for (var i = 0; i < sayac; i++) 'n$i bigint;'].join(' ');
  s.writeln(
    _do(
      'declare s bigint; $degiskenler\nbegin\n  select id into s from symptom where slug = $slug;\n'
      '${govde}end',
    ),
  );
  for (var i = 0; i < b.ustayaSoyle.length; i++) {
    final u = b.ustayaSoyle[i];
    s.writeln(
      'insert into handover_item (symptom_id, label, hint, sort) select id, ${sqlMetin(u.etiket)}, '
      '${sqlMetin(u.ipucu)}, $i from symptom where slug = $slug;',
    );
  }
  return s.toString();
}

/// Plandaki değişiklikleri tek işlemde uygulayan SQL.
String yayinSql(IcerikDeposu depo, YayinPlani plan, {bool aracAgaciYazildi = false}) {
  final yaz = plan.yazilacak.toSet();
  final s = StringBuffer('begin;\n');
  s.writeln(_releaseKontrolu(plan));
  if (yaz.contains('arac_agaci/hepsi') && !aracAgaciYazildi) s.writeln(_aracAgaciSql(depo.araclar));
  if (yaz.contains('aletler/hepsi')) s.writeln(_aletlerSql(depo.aletler));
  for (final r in depo.rehberler) {
    if (yaz.contains('rehber/${r.slug}')) s.writeln(_rehberSql(r, depo.araclar));
  }
  for (final i in depo.isiklar) {
    if (yaz.contains('isik/${i.kod}')) s.writeln(_isikSql(i, depo.araclar));
  }
  for (final b in depo.belirtiler) {
    if (yaz.contains('belirti/${b.slug}')) s.writeln(_belirtiSql(b));
  }
  if (plan.sil) {
    for (final k in plan.silinecek) {
      final p = k.split('/');
      final (tablo, sutun) = switch (p[0]) {
        'rehber' => ('guide', 'slug'),
        'isik' => ('warning_light', 'iso_code'),
        _ => ('symptom', 'slug'),
      };
      s.writeln('-- sil $k');
      s.writeln('delete from $tablo where $sutun = ${sqlMetin(p[1])};');
      s.writeln('delete from content_sync where tur = ${sqlMetin(p[0])} and anahtar = ${sqlMetin(p[1])};');
    }
  }
  s.writeln('-- yayın kaydı');
  for (final e in plan.ozetler.entries) {
    final p = e.key.split('/');
    s.writeln(
      'insert into content_sync (tur, anahtar, ozet) values (${sqlMetin(p[0])}, ${sqlMetin(p[1])}, '
      '${sqlMetin(e.value)}) on conflict (tur, anahtar) do update set ozet = excluded.ozet, yayinlandi = now();',
    );
  }
  if (plan.degisiklikVar) {
    final silinen = plan.sil ? plan.silinecek.length : 0;
    s.writeln(
      'insert into content_release (note) values '
      '(${sqlMetin('İçerik yayını: ${plan.yazilacak.length} öğe yazıldı, $silinen öğe silindi')});',
    );
  }
  s.write('commit;\n');
  return s.toString();
}

String _releaseKontrolu(YayinPlani plan) => _do(
  "begin if get_content_release() <> ${plan.release} then "
  "raise exception 'yayın sırasında içerik değişti; yeniden deneyin'; end if; end",
);

/// Yayını sırayla uygulanacak işlemlere böler. Araç ağacı [partiSiniri] baytı aşarsa marka gruplarına
/// ayrılır: her grup kendi işleminde yazılır (upsert, yeniden çalıştırılabilir), son işlem geri kalan öğeleri,
/// yayın kaydını ve içerik sürümünü yazar. Sürüm yalnız sonda arttığı için istemciler yarım ağacı indirmez.
/// Küçük sunucuda tek dev işlem bağlantı zaman aşımına takıldığı için gereklidir.
List<String> yayinPartileri(IcerikDeposu depo, YayinPlani plan, {int partiSiniri = 300000}) {
  if (!plan.yazilacak.contains('arac_agaci/hepsi')) return [yayinSql(depo, plan)];
  final a = depo.araclar;
  final markalar = [for (final b in a.markalar.where((x) => x.yayinda)) _markaSql(b)];
  final aile = _aileSql(a);
  final toplam = aile.length + markalar.fold<int>(0, (t, m) => t + m.length);
  if (toplam <= partiSiniri) return [yayinSql(depo, plan)];
  final kontrol = _releaseKontrolu(plan);
  final partiler = <String>[];
  var buf = StringBuffer(aile);
  void kapat() {
    partiler.add('begin;\n$kontrol\n$buf\ncommit;\n');
    buf = StringBuffer();
  }

  for (final m in markalar) {
    if (buf.isNotEmpty && buf.length + m.length > partiSiniri) kapat();
    buf.write(m);
  }
  if (buf.isNotEmpty) kapat();
  return [...partiler, yayinSql(depo, plan, aracAgaciYazildi: true)];
}

/// Yayından sonra anon rolüyle sürümü ve her motor ailesinden bir motorun gördüğü rehber sayısını okur.
/// Bütün motorlara bakılmaz: 6.800 paket yerelde bir dakikayı aşar, küçük canlı sunucuyu kilitler.
/// Management API bu biçimde de son SELECT'in sonucunu döner ve rol `anon` olur (canlıda denendi).
const dogrulamaSql =
    "begin; set local role anon; select jsonb_build_object('release', get_content_release(), "
    "'motorlar', coalesce((select jsonb_object_agg(slug, jsonb_array_length(get_vehicle_bundle(slug)->'guides')) "
    "from (select distinct on (engine_family_id) slug from engine order by engine_family_id, id) e), "
    "'{}'::jsonb)); rollback;";

/// Yayına girecek dosyalardaki (araç ağacı, aletler, onayı geçerli öğeler) kontrol hataları.
List<Bulgu> _yayinDosyasiHatalari(IcerikDeposu depo) {
  final yayinDosyalari = {
    depo.araclar.dosya,
    'content/aletler.yaml',
    for (final o in depo.onayliOgeler)
      if (o.onayli) o.dosya,
  };
  return kontrolEt(depo).where((b) => b.seviye == Seviye.hata && yayinDosyalari.contains(b.dosya)).toList();
}

/// Veritabanına bakmadan bilinen yayın engelleri: okunamayan dosyalar ve yayına girecek dosyalardaki
/// kontrol hataları. (Onaysız rehbere bağ, rehberin canlıda olup olmamasına göre yayında ayrıca değerlendirilir.)
List<Bulgu> yayinEngelleri(IcerikDeposu depo, List<Bulgu> yuklemeBulgulari) => [
  ...yuklemeBulgulari.where((b) => b.seviye == Seviye.hata),
  ..._yayinDosyasiHatalari(depo),
];

/// Onaylı içeriği [hedef]'e yayınlar. Onaylı öğelerde, araç ağacında ya da aletlerde kontrol hatası varsa,
/// ya da [yuklemeBulgulari]'nda hata varsa hiçbir şey göndermeden [HedefHatasi] atar.
Future<YayinSonucu> yayinla(
  Hedef hedef,
  IcerikDeposu depo, {
  bool kuru = false,
  bool sil = false,
  List<Bulgu> yuklemeBulgulari = const [],
  String? dogrulama,
  int partiSiniri = 300000,
}) async {
  final yukleme = yuklemeBulgulari.where((b) => b.seviye == Seviye.hata).toList();
  if (yukleme.isNotEmpty) {
    throw HedefHatasi('okunamayan dosyalar var; yayın yapılmadı:\n${yukleme.join('\n')}');
  }
  final hatalar = _yayinDosyasiHatalari(depo);
  // Onaysız bir rehbere bağ: rehberin eski onaylı hâli canlıdaysa yayın sürer (spec 7.5), değilse durur.
  final kesin = hatalar.where((b) => b.rehber == null).toList();
  if (kesin.isNotEmpty) {
    throw HedefHatasi('yayınlanacak içerikte kontrol hatası var; yayın yapılmadı:\n${kesin.join('\n')}');
  }

  final ham = await hedef.jsonSorgu(dbDurumSql(depo));
  if (ham is! Map) throw HedefHatasi('veritabanı durumu okunamadı (${hedef.ad})');
  final dbDurum = dbProjeksiyonunuDuzenle(ham.cast<String, Object?>());
  final durumlar = (dbDurum['rehber_durumlari'] as Map? ?? const {});
  final baglar = hatalar.where((b) => b.rehber != null && durumlar[b.rehber] != 'published').toList();
  if (baglar.isNotEmpty) {
    throw HedefHatasi(
      'onaylı içerik, canlıda hiç yayınlanmamış onaysız rehbere bağlı; yayın yapılmadı:\n'
      '${baglar.join('\n')}',
    );
  }
  final plan = planla(depo, dbDurum, sil: sil);
  if (sil) {
    final rehberBaglari = (dbDurum['rehber_baglari'] as Map? ?? const {});
    final silinen = plan.silinecek.toSet();
    for (final k in plan.silinecek.where((k) => k.startsWith('rehber/'))) {
      final kalan = [
        for (final s in (rehberBaglari[k.substring(7)] as List? ?? const []))
          if (!silinen.contains('belirti/$s')) s,
      ];
      if (kalan.isNotEmpty) {
        throw HedefHatasi(
          '$k silinemez: canlıdaki şu arıza akışları bu rehbere bağlı: ${kalan.join(', ')}. '
          'Önce o akışları düzeltip yayınlayın.',
        );
      }
    }
  }
  final partiler = yayinPartileri(depo, plan, partiSiniri: partiSiniri);
  final sql = partiler.join('\n');
  if (kuru) return YayinSonucu(plan, sql, null);
  if (plan.degisiklikVar || plan.eslesen.isNotEmpty || plan.ozetler.isNotEmpty) {
    for (var i = 0; i < partiler.length; i++) {
      try {
        await hedef.uygula(partiler[i]);
      } on HedefHatasi catch (e) {
        // Önceki partiler araç ağacını kısmen yazmış olabilir; sürüm artmadığı için istemciler etkilenmez
        // ve aynı yayın yeniden çalıştırılınca kaldığı yerden tamamlanır.
        final kismi = i > 0
            ? ' Araç ağacının ${partiler.length - 1} partisinden $i tanesi yazıldı; '
                  'sürüm artmadı, yayını yeniden çalıştırın.'
            : '';
        if (!e.belirsiz) throw HedefHatasi('${e.mesaj}$kismi');
        throw HedefHatasi(
          'yayının sonucu bilinmiyor (${e.mesaj}); uygulanmış olabilir.$kismi '
          'Durumu görmek için --kuru ile yeniden çalıştırın.',
          belirsiz: true,
        );
      }
    }
  }
  try {
    final d = await hedef.jsonSorgu(dogrulama ?? dogrulamaSql);
    if (d is! Map) throw HedefHatasi('doğrulama sonucu boş');
    return YayinSonucu(plan, sql, d.cast<String, Object?>());
  } on HedefHatasi catch (e) {
    return YayinSonucu(plan, sql, null, dogrulamaHatasi: e.mesaj);
  }
}

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'kontrol.dart';
import 'model.dart';
import 'ozet.dart';
import 'sql.dart';

/// Projeksiyon özeti: kanonik JSON'un tam sha256 hex'i.
String projeksiyonOzeti(Object? json) => sha256.convert(utf8.encode(kanonikJson(json))).toString();

int _cmp(Object? a, Object? b) => (a?.toString() ?? '').compareTo(b?.toString() ?? '');

List<Object?> _sirali(Object? l, int Function(Map, Map) karsilastir) =>
    ([...(l as List? ?? const [])]..sort((a, b) => karsilastir(a as Map, b as Map)));

/// Anahtara göre sıralanan listeleri (DB ve dosya tarafında aynı karşılaştırıcıyla) sıralar.
/// Sırası anlamlı listelere (adımlar, parçalar, notlar, cevaplar) dokunmaz.
Object? siraya(String tur, Object? j) {
  if (j is! Map) return j;
  final m = Map<String, Object?>.from(j);
  switch (tur) {
    case 'arac_agaci':
      m['aileler'] = _sirali(m['aileler'], (a, b) => _cmp(a['kod'], b['kod']));
      m['markalar'] = [
        for (final b in _sirali(m['markalar'], (a, b) => _cmp(a['slug'], b['slug'])))
          {
            ...(b as Map),
            'modeller': [
              for (final mo in _sirali(b['modeller'], (a, b) => _cmp(a['slug'], b['slug'])))
                {
                  ...(mo as Map),
                  'nesiller': [
                    for (final n in _sirali(mo['nesiller'], (a, b) => _cmp(a['slug'], b['slug'])))
                      {
                        ...(n as Map),
                        'motorlar': [
                          for (final e in _sirali(n['motorlar'], (a, b) => _cmp(a['slug'], b['slug'])))
                            {
                              ...(e as Map),
                              'degerler': _sirali(e['degerler'], (a, b) => _cmp(a['anahtar'], b['anahtar'])),
                            },
                        ],
                      },
                  ],
                },
            ],
          },
      ];
    case 'rehber':
      m['aletler'] = _sirali(m['aletler'], (a, b) => _cmp(a['ad'], b['ad']));
      m['uygulanir'] = _sirali(m['uygulanir'], (a, b) {
        final c = _cmp(a['kapsam'], b['kapsam']);
        return c != 0 ? c : _cmp(a['ref'], b['ref']);
      });
  }
  return m;
}

Map<String, Object?> _kapsam(Kapsam k) => {'kapsam': k.tur.dbAdi, 'ref': k.ref};

Map<String, Object?> _dugum(Dugum d) => {
  'etiket': d.etiket,
  'soru': d.soru,
  'kontrol': d.kontrol,
  'rehber': d.rehber,
  'ustaya_git': d.ustayaGit,
  'cevaplar': [for (final c in d.cevaplar) _dugum(c)],
};

/// Dosyalardan, veritabanına yazılacak hâlin öğe başına JSON'u. Anahtar `tur/anahtar`.
/// Yalnızca onayı geçerli rehber, ışık ve belirtiler girer; araç ağacı ve aletler her zaman vardır.
Map<String, Object?> dosyaProjeksiyonu(IcerikDeposu depo) {
  final a = depo.araclar;
  bool yayinda(Kapsam k) => aracDugumuYayinda(a, k);
  final p = <String, Object?>{
    'arac_agaci/hepsi': {
      'aileler': [
        for (final f in a.aileler) {'kod': f.kod, 'ad': f.ad, 'yakit': f.yakit},
      ],
      'markalar': [
        for (final b in a.markalar.where((x) => x.yayinda))
          {
            'slug': b.slug,
            'ad': b.ad,
            'sira': b.sira,
            'modeller': [
              for (final m in b.modeller.where((x) => x.yayinda))
                {
                  'slug': m.slug,
                  'ad': m.ad,
                  'sira': m.sira,
                  'nesiller': [
                    for (final n in m.nesiller.where((x) => x.yayinda))
                      {
                        'slug': n.slug,
                        'ad': n.ad,
                        'yil_baslangic': n.yilBaslangic,
                        'yil_bitis': n.yilBitis,
                        'govde': n.govde,
                        'motorlar': [
                          for (final e in n.motorlar.where((x) => x.yayinda))
                            {
                              'slug': e.slug,
                              'ad': e.ad,
                              'aile': e.aile,
                              'guc_hp': e.gucHp,
                              'sanziman': e.sanziman,
                              'degerler': [
                                for (final d in e.degerler)
                                  {
                                    'anahtar': d.anahtar,
                                    'deger': d.deger,
                                    'birim': d.birim,
                                    'kaynak': d.kaynak,
                                  },
                              ],
                            },
                        ],
                      },
                  ],
                },
            ],
          },
      ],
    },
    'aletler/hepsi': [
      for (final t in depo.aletler) {'ad': t.ad, 'simge': t.simge},
    ],
  };
  for (final r in depo.rehberler.where((x) => x.onayli)) {
    var no = 0;
    p['rehber/${r.slug}'] = {
      'kategori': r.kategori,
      'baslik': r.baslik,
      'ozet': r.ozet,
      'zorluk': r.zorluk,
      'sure_dk': r.sureDk,
      'kendin_yap': r.kendinYap,
      'guvenlik': r.guvenlik,
      'adimlar': [
        for (final s in r.adimlar)
          {'no': ++no, 'baslik': s.baslik, 'metin': s.metin, 'uyari': s.uyari, 'medya': s.medya},
      ],
      'aletler': [
        for (final t in r.aletler) {'ad': t.ad, 'not': t.not},
      ],
      'parcalar': [
        for (final x in r.parcalar) {'tur': x.tur, 'ozellik': x.ozellik, 'miktar': x.miktar},
      ],
      'uygulanir': [for (final k in r.uygulanir.where(yayinda)) _kapsam(k)],
    };
  }
  for (final i in depo.isiklar.where((x) => x.onayli)) {
    p['isik/${i.kod}'] = {
      'ad': i.ad,
      'renk': i.renk,
      'onem': i.onem,
      'anlami': i.anlami,
      'ne_yapmali': i.neYapmali,
      'surulebilir': i.surulebilir,
      'medya': i.medya,
      'notlar': [
        for (final n in i.notlar.where((n) => yayinda(n.kapsam))) {..._kapsam(n.kapsam), 'metin': n.metin},
      ],
    };
  }
  for (final s in depo.belirtiler.where((x) => x.onayli)) {
    p['belirti/${s.slug}'] = {
      'baslik': s.baslik,
      'kategori': s.kategori,
      'akis': _dugum(s.akis),
      'ustaya_soyle': [
        for (final u in s.ustayaSoyle) {'etiket': u.etiket, 'ipucu': u.ipucu},
      ],
    };
  }
  return {for (final e in p.entries) e.key: siraya(e.key.split('/').first, e.value)};
}

/// `scope`/`scope_id` sütunlarından dosyadaki kapsam yolunu (`ref`) üreten SQL ifadesi.
String refSql(String scope, String scopeId) =>
    '''case $scope
  when 'all' then null
  when 'brand' then (select slug from brand where id = $scopeId)
  when 'model' then (select b.slug || '/' || m.slug from model m join brand b on b.id = m.brand_id where m.id = $scopeId)
  when 'generation' then (select b.slug || '/' || m.slug || '/' || g.slug from generation g
    join model m on m.id = g.model_id join brand b on b.id = m.brand_id where g.id = $scopeId)
  when 'engine_family' then (select code from engine_family where id = $scopeId)
  when 'engine' then (select slug from engine where id = $scopeId)
end''';

/// Veritabanının durumunu tek bir jsonb olarak okuyan SELECT. Bkz. plan "Projeksiyon".
/// `ogeler` içindeki belirtiler düz düğüm listesi (`dugumler`) taşır; [dbProjeksiyonunuDuzenle]
/// bunu ağaca çevirir.
String dbDurumSql(IcerikDeposu depo) {
  final a = depo.araclar;
  final markalar = <String>[], modeller = <String>[], nesiller = <String>[], motorlar = <String>[];
  final tumMarka = <String>[], tumModel = <String>[], tumNesil = <String>[], tumMotor = <String>[];
  for (final b in a.markalar) {
    tumMarka.add(b.slug);
    if (b.yayinda) markalar.add(b.slug);
    for (final m in b.modeller) {
      final mYol = '${b.slug}/${m.slug}';
      tumModel.add(mYol);
      final mYayinda = b.yayinda && m.yayinda;
      if (mYayinda) modeller.add(mYol);
      for (final n in m.nesiller) {
        final nYol = '$mYol/${n.slug}';
        tumNesil.add(nYol);
        if (mYayinda && n.yayinda) nesiller.add(nYol);
        for (final e in n.motorlar) {
          tumMotor.add(e.slug);
          if (mYayinda && n.yayinda && e.yayinda) motorlar.add(e.slug);
        }
      }
    }
  }
  final aileler = a.aileler.map((f) => f.kod);
  final rehberler = depo.rehberler.map((r) => r.slug);
  final isiklar = depo.isiklar.map((i) => i.kod);
  final belirtiler = depo.belirtiler.map((s) => s.slug);

  const medya = '(select path from media where id = %s)';
  return '''
select jsonb_build_object(
  'release', get_content_release(),
  'rehber_durumlari', coalesce((select jsonb_object_agg(slug, status) from guide), '{}'::jsonb),
  'isiklar', coalesce((select jsonb_agg(iso_code) from warning_light), '[]'::jsonb),
  'belirtiler', coalesce((select jsonb_agg(slug) from symptom), '[]'::jsonb),
  'sync', coalesce((select jsonb_object_agg(tur || '/' || anahtar, ozet) from content_sync), '{}'::jsonb),
  'rehber_baglari', coalesce((select jsonb_object_agg(gslug, slist) from (
      select g.slug as gslug, jsonb_agg(distinct s.slug) as slist from diag_node n
      join guide g on g.id = n.result_guide_id join symptom s on s.id = n.symptom_id group by g.slug) x), '{}'::jsonb),
  'arac_gizli', coalesce((select jsonb_agg(x) from (
      select 'marka:' || slug as x from brand where slug = any(${sqlDizi(tumMarka)}) and slug <> all(${sqlDizi(markalar)})
      union all select 'model:' || b.slug || '/' || m.slug from model m join brand b on b.id = m.brand_id
        where b.slug || '/' || m.slug = any(${sqlDizi(tumModel)}) and b.slug || '/' || m.slug <> all(${sqlDizi(modeller)})
      union all select 'nesil:' || b.slug || '/' || m.slug || '/' || g.slug from generation g
        join model m on m.id = g.model_id join brand b on b.id = m.brand_id
        where b.slug || '/' || m.slug || '/' || g.slug = any(${sqlDizi(tumNesil)})
          and b.slug || '/' || m.slug || '/' || g.slug <> all(${sqlDizi(nesiller)})
      union all select 'motor:' || slug from engine where slug = any(${sqlDizi(tumMotor)}) and slug <> all(${sqlDizi(motorlar)})
    ) f), '[]'::jsonb),
  'arac_fazla', coalesce((select jsonb_agg(x) from (
      select 'aile:' || code as x from engine_family where code <> all(${sqlDizi(aileler)})
      union all select 'marka:' || slug from brand where slug <> all(${sqlDizi(tumMarka)})
      union all select 'model:' || b.slug || '/' || m.slug from model m join brand b on b.id = m.brand_id
        where b.slug || '/' || m.slug <> all(${sqlDizi(tumModel)}) and b.slug = any(${sqlDizi(tumMarka)})
      union all select 'nesil:' || b.slug || '/' || m.slug || '/' || g.slug from generation g
        join model m on m.id = g.model_id join brand b on b.id = m.brand_id
        where b.slug || '/' || m.slug || '/' || g.slug <> all(${sqlDizi(tumNesil)})
          and b.slug || '/' || m.slug = any(${sqlDizi(tumModel)})
      union all select 'motor:' || e.slug from engine e join generation g on g.id = e.generation_id
        join model m on m.id = g.model_id join brand b on b.id = m.brand_id
        where e.slug <> all(${sqlDizi(tumMotor)}) and b.slug || '/' || m.slug || '/' || g.slug = any(${sqlDizi(tumNesil)})
    ) f), '[]'::jsonb),
  'ogeler', jsonb_build_object(
    'arac_agaci/hepsi', jsonb_build_object(
      'aileler', coalesce((select jsonb_agg(jsonb_build_object('kod', code, 'ad', name, 'yakit', fuel))
        from engine_family where code = any(${sqlDizi(aileler)})), '[]'::jsonb),
      'markalar', coalesce((select jsonb_agg(jsonb_build_object('slug', b.slug, 'ad', b.name, 'sira', b.sort,
        'modeller', coalesce((select jsonb_agg(jsonb_build_object('slug', m.slug, 'ad', m.name, 'sira', m.sort,
          'nesiller', coalesce((select jsonb_agg(jsonb_build_object('slug', g.slug, 'ad', g.name,
            'yil_baslangic', g.year_from, 'yil_bitis', g.year_to, 'govde', to_jsonb(g.body_types),
            'motorlar', coalesce((select jsonb_agg(jsonb_build_object('slug', e.slug, 'ad', e.display_name,
              'aile', f.code, 'guc_hp', e.power_hp, 'sanziman', e.transmission,
              'degerler', coalesce((select jsonb_agg(jsonb_build_object('anahtar', s.key, 'deger', s.value,
                'birim', s.unit, 'kaynak', s.source_note)) from spec s where s.engine_id = e.id), '[]'::jsonb)))
              from engine e join engine_family f on f.id = e.engine_family_id
              where e.generation_id = g.id and e.slug = any(${sqlDizi(motorlar)})), '[]'::jsonb)))
            from generation g where g.model_id = m.id
              and b.slug || '/' || m.slug || '/' || g.slug = any(${sqlDizi(nesiller)})), '[]'::jsonb)))
          from model m where m.brand_id = b.id and b.slug || '/' || m.slug = any(${sqlDizi(modeller)})), '[]'::jsonb)))
        from brand b where b.slug = any(${sqlDizi(markalar)})), '[]'::jsonb)),
    'aletler/hepsi', coalesce((select jsonb_agg(jsonb_build_object('ad', name, 'simge', icon))
      from tool where name = any(${sqlDizi(depo.aletler.map((t) => t.ad))})), '[]'::jsonb)
  )
  || coalesce((select jsonb_object_agg('rehber/' || g.slug, jsonb_build_object(
      'kategori', c.slug, 'baslik', g.title, 'ozet', g.summary, 'zorluk', g.difficulty,
      'sure_dk', g.duration_min, 'kendin_yap', g.diy_allowed, 'guvenlik', g.safety_notes,
      'adimlar', coalesce((select jsonb_agg(jsonb_build_object('no', st.step_no, 'baslik', st.title,
        'metin', st.body_md, 'uyari', st.warning, 'medya', ${medya.replaceFirst('%s', 'st.media_id')})
        order by st.step_no) from guide_step st where st.guide_id = g.id), '[]'::jsonb),
      'aletler', coalesce((select jsonb_agg(jsonb_build_object('ad', t.name, 'not', gt.note))
        from guide_tool gt join tool t on t.id = gt.tool_id where gt.guide_id = g.id), '[]'::jsonb),
      'parcalar', coalesce((select jsonb_agg(jsonb_build_object('tur', p.part_type, 'ozellik', nullif(p.spec, ''),
        'miktar', p.quantity) order by p.id) from guide_part p where p.guide_id = g.id), '[]'::jsonb),
      'uygulanir', coalesce((select jsonb_agg(jsonb_build_object('kapsam', ga.scope,
        'ref', ${refSql('ga.scope', 'ga.scope_id')})) from guide_applicability ga where ga.guide_id = g.id), '[]'::jsonb)))
    from guide g join category c on c.id = g.category_id where g.slug = any(${sqlDizi(rehberler)})), '{}'::jsonb)
  || coalesce((select jsonb_object_agg('isik/' || w.iso_code, jsonb_build_object(
      'ad', w.name, 'renk', w.color, 'onem', w.severity, 'anlami', w.meaning, 'ne_yapmali', w.what_to_do,
      'surulebilir', w.can_drive, 'medya', ${medya.replaceFirst('%s', 'w.svg_media_id')},
      'notlar', coalesce((select jsonb_agg(jsonb_build_object('kapsam', v.scope,
        'ref', ${refSql('v.scope', 'v.scope_id')}, 'metin', v.note) order by v.id)
        from warning_light_variant v where v.warning_light_id = w.id), '[]'::jsonb)))
    from warning_light w where w.iso_code = any(${sqlDizi(isiklar)})), '{}'::jsonb)
  || coalesce((select jsonb_object_agg('belirti/' || s.slug, jsonb_build_object(
      'baslik', s.title, 'kategori', c.slug,
      'dugumler', coalesce((select jsonb_agg(jsonb_build_object('id', n.id, 'parent_id', n.parent_id,
        'sort', n.sort, 'question', n.question, 'answer_label', n.answer_label, 'check_text', n.check_text,
        'result_guide', (select slug from guide where id = n.result_guide_id), 'escalate', n.escalate)
        order by n.sort, n.id) from diag_node n where n.symptom_id = s.id), '[]'::jsonb),
      'ustaya_soyle', coalesce((select jsonb_agg(jsonb_build_object('etiket', h.label, 'ipucu', h.hint)
        order by h.sort, h.id) from handover_item h where h.symptom_id = s.id), '[]'::jsonb)))
    from symptom s join category c on c.id = s.category_id where s.slug = any(${sqlDizi(belirtiler)})), '{}'::jsonb)
)''';
}

/// [dbDurumSql] sonucunu düzenler: belirti düğümlerini ağaca çevirir ve listeleri dosya tarafıyla
/// aynı karşılaştırıcıyla sıralar. Diğer alanlar aynen kalır.
Map<String, Object?> dbProjeksiyonunuDuzenle(Map<String, Object?> dbDurum) {
  final ogeler = <String, Object?>{};
  for (final e in (dbDurum['ogeler'] as Map).entries) {
    final anahtar = e.key as String;
    final tur = anahtar.split('/').first;
    var deger = e.value;
    if (tur == 'belirti' && deger is Map) {
      final m = Map<String, Object?>.from(deger);
      m['akis'] = _agac(m.remove('dugumler') as List);
      deger = {
        'baslik': m['baslik'],
        'kategori': m['kategori'],
        'akis': m['akis'],
        'ustaya_soyle': m['ustaya_soyle'],
      };
    }
    ogeler[anahtar] = siraya(tur, deger);
  }
  return {...dbDurum, 'ogeler': ogeler};
}

/// Düz `diag_node` listesini (sort, id sıralı) ağaca çevirir. Tam bir kök yoksa geçersiz bir işaret döner,
/// böylece dosyayla eşleşmez ve yeniden yazılır.
Object? _agac(List dugumler) {
  final cocuklar = <Object?, List<Map>>{};
  for (final n in dugumler.cast<Map>()) {
    (cocuklar[n['parent_id']] ??= []).add(n);
  }
  final kokler = cocuklar[null] ?? const [];
  if (kokler.length != 1) return {'gecersiz_agac': kokler.length};
  Map<String, Object?> donustur(Map n) => {
    'etiket': n['answer_label'],
    'soru': n['question'],
    'kontrol': n['check_text'],
    'rehber': n['result_guide'],
    'ustaya_git': n['escalate'],
    'cevaplar': [for (final c in cocuklar[n['id']] ?? const <Map>[]) donustur(c)],
  };
  return donustur(kokler.single);
}

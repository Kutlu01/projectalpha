import 'package:yaml/yaml.dart';

import 'bulgu.dart';
import 'model.dart';
import 'ozet.dart';

/// Migration 20261209000006'daki kategori slug'ları.
const kategoriler = {
  'tamir-motor',
  'tamir-yuruyen',
  'tamir-dis-aksam',
  'tamir-ic-aksam',
  'tamir-kozmetik',
  'tamir-uyari-isiklari',
  'tamir-ariza-tespiti',
  'bakim-motor',
  'bakim-yag',
  'bakim-ic-aksam',
  'bakim-dis-aksam',
};

const _riskliKelimeler = ['fren', 'airbag', 'hava yastığı', 'yakıt hattı', 'yüksek voltaj', 'kriko'];
final _sayiBirim = RegExp(r'\d+([.,]\d+)?\s*(Nm|bar|psi|litre)\b');

const yenidenOnayMesaji =
    'onaylı ama içerik onaydan sonra değişmiş (ya da onay özeti yok); yeniden onay gerekiyor';

String turkceKucuk(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

/// Kapsamın işaret ettiği araç düğümü dosyada var mı (`hepsi` her zaman vardır).
bool aracDugumuVar(Araclar a, Kapsam k) => _yol(a, k) != null;

/// Kapsamın işaret ettiği düğüm ve bütün üstleri yayında mı.
bool aracDugumuYayinda(Araclar a, Kapsam k) => _yol(a, k)?.every((y) => y) ?? false;

/// Düğüme giden yoldaki `yayinda` bayrakları; düğüm yoksa null.
List<bool>? _yol(Araclar a, Kapsam k) {
  final p = k.ref?.split('/') ?? const <String>[];
  switch (k.tur) {
    case KapsamTuru.hepsi:
      return const [];
    case KapsamTuru.motorAilesi:
      return a.aileler.any((f) => f.kod == k.ref) ? const [] : null;
    case KapsamTuru.motor:
      for (final b in a.markalar) {
        for (final m in b.modeller) {
          for (final n in m.nesiller) {
            for (final e in n.motorlar) {
              if (e.slug == k.ref) return [b.yayinda, m.yayinda, n.yayinda, e.yayinda];
            }
          }
        }
      }
      return null;
    case KapsamTuru.marka:
    case KapsamTuru.model:
    case KapsamTuru.nesil:
      final b = a.markalar.where((x) => x.slug == p[0]).firstOrNull;
      if (b == null) return null;
      if (p.length == 1) return [b.yayinda];
      final m = b.modeller.where((x) => x.slug == p[1]).firstOrNull;
      if (m == null) return null;
      if (p.length == 2) return [b.yayinda, m.yayinda];
      final n = m.nesiller.where((x) => x.slug == p[2]).firstOrNull;
      if (n == null) return null;
      return [b.yayinda, m.yayinda, n.yayinda];
  }
}

int _satir(YamlMap m, String alan) => (m.nodes[alan] ?? m).span.start.line + 1;

List<Bulgu> kontrolEt(IcerikDeposu depo) {
  final b = <Bulgu>[];
  void hata(String dosya, int? satir, String mesaj) => b.add(Bulgu(Seviye.hata, dosya, satir, mesaj));
  void uyari(String dosya, int? satir, String mesaj) => b.add(Bulgu(Seviye.uyari, dosya, satir, mesaj));

  void tekrar<T>(
    Iterable<T> ogeler,
    String Function(T) anahtar,
    String tur,
    String Function(T) dosya,
    int Function(T) satir,
  ) {
    final gorulen = <String>{};
    for (final o in ogeler) {
      if (!gorulen.add(anahtar(o))) hata(dosya(o), satir(o), 'tekrarlanan $tur: ${anahtar(o)}');
    }
  }

  // Araç ağacı
  final a = depo.araclar;
  final ad = a.dosya;
  tekrar(a.aileler, (f) => f.kod, 'kod', (_) => ad, (f) => f.satir);
  tekrar(a.markalar, (m) => m.slug, 'slug', (_) => ad, (m) => m.satir);
  final motorlar = <Motor>[];
  for (final marka in a.markalar) {
    tekrar(marka.modeller, (m) => m.slug, 'slug', (_) => ad, (m) => m.satir);
    for (final model in marka.modeller) {
      tekrar(model.nesiller, (n) => n.slug, 'slug', (_) => ad, (n) => n.satir);
      for (final n in model.nesiller) {
        motorlar.addAll(n.motorlar);
      }
    }
  }
  tekrar(motorlar, (e) => e.slug, 'slug', (_) => ad, (e) => e.satir);
  final aileKodlari = a.aileler.map((f) => f.kod).toSet();
  for (final e in motorlar) {
    if (!aileKodlari.contains(e.aile)) hata(ad, e.satir, 'bilinmeyen aile: ${e.aile}');
    tekrar(e.degerler, (d) => d.anahtar, 'değer anahtarı', (_) => ad, (d) => d.satir);
    for (final d in e.degerler) {
      if (d.kaynak == null || d.kaynak!.trim().isEmpty) {
        hata(ad, d.satir, 'teknik değerin kaynağı yok: ${d.anahtar}');
      }
    }
  }

  // Aletler
  tekrar(depo.aletler, (x) => x.ad, 'ad', (_) => 'content/aletler.yaml', (x) => x.satir);
  final aletAdlari = depo.aletler.map((x) => x.ad).toSet();

  // Tekrarlar (dosya adı kuralı bunları çoğunlukla engeller; yine de denetlenir)
  tekrar(depo.rehberler, (r) => r.slug, 'slug', (r) => r.dosya, (_) => 1);
  tekrar(depo.isiklar, (r) => r.kod, 'kod', (r) => r.dosya, (_) => 1);
  tekrar(depo.belirtiler, (r) => r.slug, 'slug', (r) => r.dosya, (_) => 1);

  void kapsamDenetle(String dosya, Kapsam k) {
    if (!aracDugumuVar(a, k)) hata(dosya, k.satir, 'bilinmeyen araç: ${k.ref}');
  }

  final rehberler = {for (final r in depo.rehberler) r.slug: r};

  for (final r in depo.rehberler) {
    final d = r.dosya;
    if (!kategoriler.contains(r.kategori)) {
      hata(d, _satir(r.dugum, 'kategori'), 'bilinmeyen kategori: ${r.kategori}');
    }
    final gorulenAlet = <String>{};
    for (final al in r.aletler) {
      if (!aletAdlari.contains(al.ad)) hata(d, al.satir, 'bilinmeyen alet: ${al.ad}');
      if (!gorulenAlet.add(al.ad)) hata(d, al.satir, 'aynı alet iki kez yazılmış: ${al.ad}');
    }
    final gorulenKapsam = <String>{};
    for (final k in r.uygulanir) {
      final ad = '${k.tur.dosyaAdi} ${k.ref ?? 'true'}';
      if (!gorulenKapsam.add(ad)) hata(d, k.satir, 'aynı kapsam iki kez yazılmış: $ad');
    }
    if (r.uygulanir.isEmpty) {
      hata(d, _satir(r.dugum, 'uygulanir'), 'uygulanir boş: rehber hiçbir araca bağlı değil');
    }
    for (final k in r.uygulanir) {
      kapsamDenetle(d, k);
    }
    if (r.adimlar.isEmpty) hata(d, _satir(r.dugum, 'adimlar'), 'rehberin adımı yok');
    if (r.zorluk == 3 && r.kendinYap) {
      hata(d, _satir(r.dugum, 'kendin_yap'), 'zorluk 3 olan rehber kendin_yap: true olamaz');
    }

    final metinler = <(String, int)>[
      (r.baslik, _satir(r.dugum, 'baslik')),
      if (r.guvenlik != null) (r.guvenlik!, _satir(r.dugum, 'guvenlik')),
      for (final s in r.adimlar) ...[
        (s.baslik, s.satir),
        (s.metin, s.satir),
        if (s.uyari != null) (s.uyari!, s.satir),
      ],
    ];
    if (r.zorluk <= 2) {
      for (final (metin, satir) in metinler) {
        final kelime = _riskliKelime(metin);
        if (kelime != null) {
          uyari(
            d,
            satir,
            'riskli konu ("$kelime") zorluğu ${r.zorluk} olan rehberde; ustaya bırakılmalı mı?',
          );
        }
      }
    }
    if (r.kaynaklar.isEmpty) {
      for (final (metin, satir) in metinler) {
        final m = _sayiBirim.firstMatch(metin);
        if (m != null) uyari(d, satir, 'kaynaksız sayı: "${m.group(0)}" için kaynaklar boş');
      }
    }
    for (final s in r.adimlar) {
      if (s.medya != null) uyari(d, s.satir, 'medya henüz yayınlanamaz: ${s.medya}');
    }
  }

  for (final i in depo.isiklar) {
    for (final n in i.notlar) {
      if (n.kapsam.tur == KapsamTuru.hepsi) {
        hata(
          i.dosya,
          n.kapsam.satir,
          'ışık notunda hepsi kapsamı kullanılamaz; genel bilgi "anlami" alanına yazılır',
        );
      } else {
        kapsamDenetle(i.dosya, n.kapsam);
      }
    }
    if (i.renk == 'kirmizi' && i.surulebilir) {
      uyari(i.dosya, _satir(i.dugum, 'surulebilir'), 'kırmızı ışık için surulebilir: true');
    }
    if (i.medya != null) uyari(i.dosya, _satir(i.dugum, 'medya'), 'medya henüz yayınlanamaz: ${i.medya}');
  }

  for (final o in depo.onayliOgeler) {
    if (o.durum == Durum.onaylandi && !o.onayli) {
      hata(o.dosya, _satir(o.dugum, 'durum'), yenidenOnayMesaji);
    }
  }

  for (final s in depo.belirtiler) {
    final d = s.dosya;
    if (!kategoriler.contains(s.kategori)) {
      hata(d, _satir(s.dugum, 'kategori'), 'bilinmeyen kategori: ${s.kategori}');
    }
    void dugum(Dugum n, bool kok) {
      if (!kok && (n.etiket == null || n.etiket!.trim().isEmpty)) {
        hata(d, n.satir, 'kök dışındaki düğümde etiket zorunlu (cevabın yazısı)');
      }
      if (n.soru != null && n.cevaplar.isEmpty) hata(d, n.satir, 'soru var ama cevap yok');
      if (n.soru == null && n.cevaplar.isNotEmpty) hata(d, n.satir, 'cevap var ama soru yok');
      if (n.soru != null && n.kontrol != null) hata(d, n.satir, 'düğüm hem soru hem kontrol içeriyor');
      if (n.cevaplar.isEmpty && n.soru == null) {
        if (n.kontrol == null) {
          hata(d, n.satir, 'yaprakta kontrol metni yok');
        } else if (!n.ustayaGit && !turkceKucuk(n.kontrol!).contains('ustaya')) {
          hata(
            d,
            n.satir,
            'yaprak ustaya yönlendirmiyor: ustaya_git: true yazın ya da metinde ustaya yönlendirin',
          );
        }
        if (n.rehber != null) {
          final hedef = rehberler[n.rehber];
          if (hedef == null) {
            hata(d, n.satir, 'bilinmeyen rehber: ${n.rehber}');
          } else if (s.durum == Durum.onaylandi && !hedef.onayli) {
            b.add(
              Bulgu(
                Seviye.hata,
                d,
                n.satir,
                'onaylı içerik onaysız rehbere başvuruyor: ${n.rehber}',
                rehber: n.rehber,
              ),
            );
          }
        }
      }
      for (final c in n.cevaplar) {
        dugum(c, false);
      }
    }

    dugum(s.akis, true);
  }

  return b;
}

String? _riskliKelime(String metin) {
  final k = turkceKucuk(metin);
  for (final w in _riskliKelimeler) {
    var i = k.indexOf(w);
    while (i >= 0) {
      final elFreni = w == 'fren' && i >= 3 && k.substring(i - 3, i) == 'el ';
      if (!elFreni) return w;
      i = k.indexOf(w, i + 1);
    }
  }
  return null;
}

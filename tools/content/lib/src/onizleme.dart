import 'bulgu.dart';
import 'model.dart';
import 'ozet.dart';

const _risk = {1: ('#16A34A', 'Risksiz'), 2: ('#EAB308', 'Dikkat'), 3: ('#DC2626', 'Riskli · Ustaya bırak')};
const _isikRenk = {'kirmizi': '#DC2626', 'sari': '#EAB308', 'yesil': '#16A34A', 'mavi': '#2563EB'};
const _isikAd = {'kirmizi': 'Kırmızı', 'sari': 'Sarı', 'yesil': 'Yeşil', 'mavi': 'Mavi'};

String _e(String? s) => (s ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

/// Kaçışlı metin; `**x**` kalın, boş satır paragraf, tek satır sonu `<br>` olur.
String _md(String? s) {
  if (s == null || s.trim().isEmpty) return '';
  return s.trim().split(RegExp(r'\n\s*\n')).map((p) {
    final k = _e(p.trim()).replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => '<strong>${m[1]}</strong>');
    return '<p>${k.replaceAll('\n', '<br>')}</p>';
  }).join();
}

String _motorAdi(Marka b, AracModeli m, Nesil n, Motor e) =>
    '${b.ad} ${m.ad} ${n.ad.replaceFirst('${m.ad} ', '')} · ${e.ad}';

/// Bundan uzun araç listeleri önizlemede sayıyla özetlenir; yoksa sayfa telefonda okunmaz.
const _uzunListe = 6;

/// Kapsamın okunur adı, ör. "Renault Clio 5 · 1.5 dCi 100 hp (K9K)".
String kapsamEtiketi(Kapsam k, Araclar a) {
  final p = k.ref?.split('/') ?? const <String>[];
  Marka? marka(String s) => a.markalar.where((x) => x.slug == s).firstOrNull;
  switch (k.tur) {
    case KapsamTuru.hepsi:
      return 'Tüm araçlar';
    case KapsamTuru.marka:
      return '${marka(p[0])?.ad ?? p[0]} (tüm modeller)';
    case KapsamTuru.model:
      final b = marka(p[0]);
      final m = b?.modeller.where((x) => x.slug == p[1]).firstOrNull;
      return '${b?.ad ?? p[0]} ${m?.ad ?? p[1]} (tüm nesiller)';
    case KapsamTuru.nesil:
      final b = marka(p[0]);
      final m = b?.modeller.where((x) => x.slug == p[1]).firstOrNull;
      final n = m?.nesiller.where((x) => x.slug == p[2]).firstOrNull;
      if (b == null || m == null || n == null) return k.ref!;
      return '${b.ad} ${n.ad.startsWith(m.ad) ? n.ad : '${m.ad} ${n.ad}'}';
    case KapsamTuru.motorAilesi:
      final f = a.aileler.where((x) => x.kod == k.ref).firstOrNull;
      final motorlar = [
        for (final b in a.markalar)
          for (final m in b.modeller)
            for (final n in m.nesiller)
              for (final e in n.motorlar)
                if (e.aile == k.ref) _motorAdi(b, m, n, e),
      ];
      final ad = f == null ? k.ref! : '${f.ad} (${f.kod})';
      final liste = motorlar.length > _uzunListe ? '${motorlar.length} motor' : motorlar.join(', ');
      return '$ad motorlu araçlar${motorlar.isEmpty ? '' : ': $liste'}';
    case KapsamTuru.motor:
      for (final b in a.markalar) {
        for (final m in b.modeller) {
          for (final n in m.nesiller) {
            for (final e in n.motorlar) {
              if (e.slug == k.ref) return '${_motorAdi(b, m, n, e)} (${e.aile})';
            }
          }
        }
      }
      return k.ref!;
  }
}

String _rozet(OnayliOge o) {
  if (o.onayli) return '<span class="rozet onayli">Onaylı</span>';
  if (o.durum == Durum.onaylandi) return '<span class="rozet bozuk">Yeniden onay gerekiyor</span>';
  return '<span class="rozet taslak">Taslak</span>';
}

String _ust(OnayliOge o, String tur, String baslik, List<Bulgu> bulgular, Araclar a, List<Kapsam> kapsamlar) {
  final s = StringBuffer('<section class="kart" id="${_e('${o.tur}-${o.anahtar}')}">');
  s.write('<div class="tur">${_e(tur)} · <code>${_e(o.anahtar)}</code></div>');
  s.write('<h2>${_e(baslik)} ${_rozet(o)}</h2>');
  final kendi = bulgular.where((b) => b.dosya == o.dosya).toList();
  if (kendi.isNotEmpty) {
    s.write('<ul class="bulgular">');
    for (final b in kendi) {
      final hata = b.seviye == Seviye.hata;
      s.write(
        '<li class="${hata ? 'hata' : 'uyari'}"><b>${hata ? 'Hata' : 'Uyarı'}</b>'
        '${b.satir == null ? '' : ' (satır ${b.satir})'}: ${_e(b.mesaj)}</li>',
      );
    }
    s.write('</ul>');
  }
  if (o.incelemeNotu != null) s.write('<div class="not"><b>İnceleme notu:</b> ${_md(o.incelemeNotu)}</div>');
  if (o.kaynaklar.isNotEmpty) {
    s.write(
      '<div class="kaynak"><b>Kaynaklar:</b><ul>${o.kaynaklar.map((k) => '<li>${_e(k)}</li>').join()}</ul></div>',
    );
  }
  if (kapsamlar.isNotEmpty) {
    final liste = kapsamlar.map((k) => _e(kapsamEtiketi(k, a))).join(' · ');
    s.write(
      '<div class="kapsam"><b>Uygulandığı araçlar:</b> '
      '${kapsamlar.length > _uzunListe ? '<details><summary>${kapsamlar.length} motor grubu</summary>$liste</details>' : liste}</div>',
    );
  }
  return s.toString();
}

String _rehber(Rehber r, List<Bulgu> bulgular, Araclar a) {
  final (renk, etiket) = _risk[r.zorluk]!;
  final s = StringBuffer(_ust(r, 'Rehber', r.baslik, bulgular, a, r.uygulanir));
  s.write('<p class="ozet">${_e(r.ozet)}</p>');
  s.write(
    '<div class="satir"><span class="risk" style="background:$renk">${_e(etiket)}</span>'
    '<span class="bilgi">${r.sureDk} dk</span>'
    '<span class="bilgi">${r.kendinYap ? 'Kendin yapabilirsin' : 'Ustaya bırak'}</span>'
    '<span class="bilgi">Kategori: ${_e(r.kategori)}</span></div>',
  );
  if (r.guvenlik != null) s.write('<div class="guvenlik"><b>Güvenlik</b>${_md(r.guvenlik)}</div>');
  if (r.aletler.isNotEmpty) {
    s.write(
      '<h3>Aletler</h3><ul>${r.aletler.map((t) => '<li>${_e(t.ad)}'
          '${t.not == null ? '' : ' <i>(${_e(t.not)})</i>'}</li>').join()}</ul>',
    );
  }
  if (r.parcalar.isNotEmpty) {
    s.write(
      '<h3>Parçalar</h3><ul>${r.parcalar.map((p) => '<li>${_e(p.tur)}'
          '${p.ozellik == null ? '' : ' — ${_e(p.ozellik)}'}${p.miktar == null ? '' : ' (${_e(p.miktar)})'}</li>').join()}</ul>',
    );
  }
  var no = 0;
  for (final x in r.adimlar) {
    s.write(
      '<div class="adim"><div class="no">${++no}</div><div><h4>${_e(x.baslik)}</h4>${_md(x.metin)}'
      '${x.uyari == null ? '' : '<div class="adim-uyari">${_md(x.uyari)}</div>'}'
      '${x.medya == null ? '' : '<div class="medya">Medya: ${_e(x.medya)}</div>'}</div></div>',
    );
  }
  return '$s</section>';
}

String _isik(Isik i, List<Bulgu> bulgular, Araclar a) {
  final renk = _isikRenk[i.renk]!;
  final s = StringBuffer(_ust(i, 'Uyarı ışığı', i.ad, bulgular, a, const []));
  s.write(
    '<div class="serit" style="border-color:$renk"><span class="nokta" style="background:$renk"></span>'
    '${_e(_isikAd[i.renk])} · önem ${i.onem}/3 · '
    '${i.surulebilir ? 'Dikkatle sürülebilir' : '<b>Sürmeyin</b>'}</div>',
  );
  s.write('<h3>Anlamı</h3>${_md(i.anlami)}<h3>Ne yapmalı</h3>${_md(i.neYapmali)}');
  if (i.notlar.isNotEmpty) {
    s.write(
      '<h3>Araca özel notlar</h3><ul>${i.notlar.map((n) => '<li><b>${_e(kapsamEtiketi(n.kapsam, a))}:</b> '
          '${_e(n.metin)}</li>').join()}</ul>',
    );
  }
  return '$s</section>';
}

String _dugum(Dugum d, Map<String, Rehber> rehberler) {
  final s = StringBuffer('<li>');
  if (d.etiket != null) s.write('<span class="cevap">${_e(d.etiket)}</span> ');
  if (d.soru != null) s.write('<span class="soru">${_e(d.soru)}</span>');
  if (d.kontrol != null) s.write('<div class="kontrol">${_md(d.kontrol)}</div>');
  if (d.rehber != null) {
    s.write('<div class="bag">Rehber: ${_e(rehberler[d.rehber]?.baslik ?? d.rehber)}</div>');
  }
  if (d.ustayaGit) s.write('<span class="rozet usta">Ustaya git</span>');
  if (d.cevaplar.isNotEmpty) {
    s.write('<ul class="agac">${d.cevaplar.map((c) => _dugum(c, rehberler)).join()}</ul>');
  }
  return '$s</li>';
}

String _belirti(Belirti b, List<Bulgu> bulgular, Araclar a, Map<String, Rehber> rehberler) {
  final s = StringBuffer(_ust(b, 'Arıza akışı', b.baslik, bulgular, a, const []));
  s.write('<ul class="agac kok">${_dugum(b.akis, rehberler)}</ul>');
  if (b.ustayaSoyle.isNotEmpty) {
    s.write(
      '<h3>Ustaya söyleyin</h3><ul>${b.ustayaSoyle.map((u) => '<li><b>${_e(u.etiket)}</b>'
          '${u.ipucu == null ? '' : ' — ${_e(u.ipucu)}'}</li>').join()}</ul>',
    );
  }
  return '$s</section>';
}

const _css = '''
*{box-sizing:border-box}body{margin:0;overflow-wrap:anywhere;background:#F6F8FB;color:#0F172A;font:16px/1.55 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
main{max-width:720px;margin:0 auto;padding:16px}header h1{font-size:22px;margin:8px 0}header p{color:#475569;margin:4px 0}
.icindekiler{background:#fff;border-radius:14px;padding:12px 16px;margin:12px 0}.icindekiler a{color:#2563EB;text-decoration:none}
.kart{background:#fff;border-radius:16px;padding:18px;margin:16px 0;box-shadow:0 1px 3px rgba(15,23,42,.08)}
.tur{font-size:13px;color:#64748B}.tur code{font-size:12px}h2{font-size:20px;margin:6px 0 10px}h3{font-size:16px;margin:16px 0 6px}h4{margin:0 0 4px;font-size:16px}
.rozet{display:inline-block;font-size:12px;font-weight:600;padding:2px 8px;border-radius:999px;vertical-align:middle;margin-left:6px}
.rozet.onayli{background:#DCFCE7;color:#166534}.rozet.taslak{background:#E2E8F0;color:#334155}.rozet.bozuk{background:#FEE2E2;color:#991B1B}.rozet.usta{background:#2563EB;color:#fff;margin:4px 0 0}
.bulgular{list-style:none;padding:0;margin:8px 0}.bulgular li{padding:8px 10px;border-radius:10px;margin:4px 0;font-size:14px}
.bulgular .hata{background:#FEE2E2;color:#7F1D1D}.bulgular .uyari{background:#FEF9C3;color:#713F12}
.not{background:#FEF3C7;border-left:4px solid #F59E0B;padding:8px 12px;border-radius:8px;margin:8px 0}.not p{display:inline;margin:0}
.kaynak,.kapsam{font-size:14px;color:#334155;margin:8px 0}.kaynak ul{margin:4px 0}
.ozet{color:#334155}.satir{display:flex;flex-wrap:wrap;gap:6px;margin:8px 0}.risk{color:#fff;font-weight:600;font-size:13px;padding:3px 10px;border-radius:999px}
.bilgi{background:#EFF6FF;color:#1E3A8A;font-size:13px;padding:3px 10px;border-radius:999px}
.guvenlik{background:#FFF7ED;border:1px solid #FDBA74;border-radius:12px;padding:10px 12px;margin:12px 0}.guvenlik p{margin:4px 0}
.adim{display:flex;gap:12px;border:1px solid #E2E8F0;border-radius:12px;padding:12px;margin:10px 0}.adim p{margin:4px 0}
.no{flex:none;width:28px;height:28px;border-radius:50%;background:#2563EB;color:#fff;display:flex;align-items:center;justify-content:center;font-weight:700}
.adim-uyari{border-left:4px solid #DC2626;background:#FEF2F2;padding:6px 10px;border-radius:6px;margin-top:6px}.adim-uyari p{margin:0}
.medya{font-size:13px;color:#64748B}.serit{border-left:6px solid;padding:8px 12px;background:#F8FAFC;border-radius:8px}
.nokta{display:inline-block;width:12px;height:12px;border-radius:50%;margin-right:8px;vertical-align:middle}
.agac{list-style:none;padding-left:18px;border-left:2px solid #CBD5E1;margin:6px 0}.agac.kok{border:0;padding-left:0}.agac li{margin:8px 0}
.soru{font-weight:600}.cevap{display:inline-block;background:#E0E7FF;color:#3730A3;font-size:13px;font-weight:600;padding:2px 8px;border-radius:8px}
.kontrol p{margin:4px 0}.bag{font-size:14px;color:#2563EB}
''';

/// Seçilen öğelerin tek dosyalık önizleme sayfası. Varsayılan seçim: onayı geçerli olmayan öğeler.
/// [secili] slug ya da ışık kodları içerir; [hepsi] bütün öğeleri gösterir.
String onizlemeHtml(IcerikDeposu depo, List<Bulgu> bulgular, {Set<String>? secili, bool hepsi = false}) {
  bool sec(OnayliOge o) => hepsi || (secili != null ? secili.contains(o.anahtar) : !o.onayli);
  final rehberler = {for (final r in depo.rehberler) r.slug: r};
  final ogeler = depo.onayliOgeler.where(sec).toList();
  final b = StringBuffer(
    '<!DOCTYPE html><html lang="tr"><head><meta charset="utf-8">'
    '<meta name="viewport" content="width=device-width,initial-scale=1"><title>İçerik önizleme</title>'
    '<meta name="claude:search" content="Araç bakım rehberi içeriklerinin onay öncesi önizlemesi. Rehber adımları, uyarı ışıkları ve arıza akışları telefonda okunacak kartlar halinde gösterilir; kontrol bulguları ve inceleme notları her kartın başındadır.">'
    '<style>$_css</style></head><body><main><header><h1>İçerik önizleme</h1>',
  );
  final hata = bulgular.where((x) => x.seviye == Seviye.hata).length;
  final uyari = bulgular.length - hata;
  b.write('<p>${ogeler.length} öğe · $hata hata, $uyari uyarı (bütün içerik)</p>');
  b.write('<p>Okuyup sohbette "onaylandı" ya da düzeltme notu yazın.</p></header>');
  final ogeDosyalari = depo.onayliOgeler.map((o) => o.dosya).toSet();
  final genel = bulgular.where((x) => !ogeDosyalari.contains(x.dosya)).toList();
  if (genel.isNotEmpty) {
    b.write('<section class="kart"><h2>Genel bulgular</h2><ul class="bulgular">');
    for (final x in genel) {
      b.write('<li class="${x.seviye == Seviye.hata ? 'hata' : 'uyari'}">${_e(x.toString())}</li>');
    }
    b.write('</ul></section>');
  }
  if (ogeler.isEmpty) {
    b.write('<section class="kart"><p>Onay bekleyen öğe yok.</p></section>');
  } else {
    b.write('<nav class="icindekiler"><b>İçindekiler</b><ol>');
    for (final o in ogeler) {
      final baslik = switch (o) {
        Rehber r => r.baslik,
        Isik i => i.ad,
        Belirti s => s.baslik,
        _ => o.anahtar,
      };
      b.write('<li><a href="#${_e('${o.tur}-${o.anahtar}')}">${_e(baslik)}</a></li>');
    }
    b.write('</ol></nav>');
  }
  for (final o in ogeler) {
    b.write(switch (o) {
      Rehber r => _rehber(r, bulgular, depo.araclar),
      Isik i => _isik(i, bulgular, depo.araclar),
      Belirti s => _belirti(s, bulgular, depo.araclar, rehberler),
      _ => '',
    });
  }
  b.write('</main></body></html>');
  return b.toString();
}

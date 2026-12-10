import 'dart:convert';
import 'dart:io';

import 'package:yaml_edit/yaml_edit.dart';

import 'bulgu.dart';
import 'kontrol.dart';
import 'model.dart';
import 'ozet.dart';
import 'yukle.dart';

/// [anahtarlar]'daki öğeleri (slug ya da ışık kodu) onaylar: `durum`, `onay.tarih`, isteğe bağlı
/// `onay.not` ve `onay.ozet_hash` yazılır. Değişen dosya yollarını döner. Bir öğe bilinmiyorsa ya da
/// kontrol hatası varsa hiçbir dosya yazılmaz.
List<String> onayla(String repoKoku, List<String> anahtarlar, {required String tarih, String? not}) {
  final r = yukle(repoKoku);
  final ogeler = {for (final o in r.depo.onayliOgeler) o.anahtar: o};
  final secilen = <OnayliOge>[];
  for (final a in anahtarlar) {
    final o = ogeler[a];
    if (o == null) {
      final yuklemeHatasi = r.bulgular.any((b) => b.seviye == Seviye.hata && b.dosya.endsWith('/$a.yaml'));
      throw ArgumentError(yuklemeHatasi ? '$a: önce dosyadaki hataları düzeltin' : 'bilinmeyen öğe: $a');
    }
    secilen.add(o);
  }

  final anahtarSet = anahtarlar.toSet();
  // Aynı komutta onaylanan rehbere bağ hata sayılmaz; onaysız bağlar aşağıda ayrıca reddedilir.
  final hatalar = kontrolEt(r.depo).where(
    (b) =>
        b.seviye == Seviye.hata &&
        b.mesaj != yenidenOnayMesaji &&
        !(b.rehber != null && anahtarSet.contains(b.rehber)),
  );
  for (final o in secilen) {
    final kendi = hatalar.where((b) => b.dosya == o.dosya);
    if (kendi.isNotEmpty) {
      throw StateError('${o.anahtar}: önce kontrol hatalarını düzeltin\n${kendi.join('\n')}');
    }
    if (o is Belirti) {
      for (final slug in _rehberSluglari(o.akis)) {
        final hedef = ogeler[slug];
        if (hedef != null && !hedef.onayli && !anahtarSet.contains(slug)) {
          throw StateError('${o.anahtar}: önce bağlı rehberi onaylayın (ya da birlikte onaylayın): $slug');
        }
      }
    }
  }

  final yazilan = <String>[];
  for (final o in secilen) {
    final dosya = File('$repoKoku/${o.dosya}');
    // Dart'ın UTF-8 okuyucusu baştaki BOM'u sessizce atar; varlığı ham bayttan anlaşılır.
    final bayt = dosya.readAsBytesSync();
    final bom = bayt.length >= 3 && bayt[0] == 0xEF && bayt[1] == 0xBB && bayt[2] == 0xBF;
    final ham = utf8.decode(bayt);
    final crlf = ham.contains('\r\n');
    var metin = ham.replaceAll('\r\n', '\n');
    if (metin.startsWith('\uFEFF')) metin = metin.substring(1);
    final e = YamlEditor(metin);
    e.update(['durum'], 'onaylandi');
    e.update(['onay'], {'tarih': tarih, 'not': ?not, 'ozet_hash': icerikOzeti(o.dugum)});
    // Dosyanın satır sonu biçimi (Windows CRLF) ve BOM'u korunur; git farkı yalnız değişen satırları gösterir.
    var yeni = e.toString();
    if (crlf) yeni = yeni.replaceAll('\n', '\r\n');
    dosya.writeAsStringSync('${bom ? '\uFEFF' : ''}$yeni');
    yazilan.add(o.dosya);
  }
  return yazilan;
}

Iterable<String> _rehberSluglari(Dugum d) sync* {
  if (d.rehber != null) yield d.rehber!;
  for (final c in d.cevaplar) {
    yield* _rehberSluglari(c);
  }
}

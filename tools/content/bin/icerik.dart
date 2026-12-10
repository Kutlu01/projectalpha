import 'dart:io';

import 'package:args/args.dart';
import 'package:icerik/src/bulgu.dart';
import 'package:icerik/src/kok.dart';
import 'package:icerik/src/kontrol.dart';
import 'package:icerik/src/hedef.dart';
import 'package:icerik/src/onayla.dart';
import 'package:icerik/src/onizleme.dart';
import 'package:icerik/src/yayin.dart';
import 'package:icerik/src/yukle.dart';

const _kullanim = '''Kullanım: dart run bin/icerik.dart <komut>
Komutlar:
  kontrol [--yayin]                         içerik dosyalarını denetler
                                            (--yayin: yalnız yayını engelleyen hatalarda 1; CI için)
  onizleme [--hepsi | <slug|kod>...]        önizleme sayfası üretir (tools/content/.cikti/onizleme.html)
  onayla <slug|kod>... [--not "metin"]      öğeleri onaylar (durum, tarih, içerik özeti)
  yayinla --hedef yerel|canli [--kuru] [--sil] [--db ad]
                                            onaylı içeriği tek işlemde yayınlar''';

Future<void> main(List<String> argumanlar) async {
  final p = ArgParser()
    ..addCommand(
      'kontrol',
      ArgParser()..addFlag('yayin', negatable: false, help: 'yalnız yayını engelleyen hatalar'),
    );
  p.addCommand('onizleme', ArgParser()..addFlag('hepsi', negatable: false));
  p.addCommand('onayla', ArgParser()..addOption('not', help: 'onay notu'));
  p.addCommand(
    'yayinla',
    ArgParser()
      ..addOption('hedef', allowed: ['yerel', 'canli'], mandatory: true)
      ..addFlag('kuru', negatable: false, help: 'yalnız SQL üretir, yazmaz')
      ..addFlag('sil', negatable: false, help: 'dosyada olmayan öğeleri siler')
      ..addOption('db', defaultsTo: 'projectalpha_test', help: 'yerel veritabanı adı'),
  );
  ArgResults a;
  try {
    a = p.parse(argumanlar);
  } on FormatException catch (e) {
    stderr.writeln('${e.message}\n$_kullanim');
    exit(2);
  }
  final komut = a.command;
  if (komut == null) {
    stderr.writeln(_kullanim);
    exit(2);
  }
  final kok = repoKoku();
  switch (komut.name) {
    case 'kontrol':
      exit(komut.flag('yayin') ? _kontrolYayin(kok) : _kontrol(kok));
    case 'onizleme':
      exit(_onizleme(kok, komut));
    case 'onayla':
      exit(_onayla(kok, komut));
    case 'yayinla':
      exit(await _yayinla(kok, komut));
  }
}

int _kontrol(String kok) {
  final r = yukle(kok);
  final bulgular = [...r.bulgular, ...kontrolEt(r.depo)];
  for (final b in bulgular) {
    stdout.writeln(b);
  }
  stdout.writeln('${hataSayisi(bulgular)} hata, ${uyariSayisi(bulgular)} uyarı');
  return hataSayisi(bulgular) > 0 ? 1 : 0;
}

/// CI kapısı: taslaktaki eksikler geçer; onaylı içerikte ya da ortak dosyalarda yayını bozacak hata varsa 1.
int _kontrolYayin(String kok) {
  final r = yukle(kok);
  final engeller = yayinEngelleri(r.depo, r.bulgular);
  for (final b in engeller) {
    stdout.writeln(b);
  }
  stdout.writeln('yayını engelleyen ${engeller.length} hata');
  return engeller.isEmpty ? 0 : 1;
}

int _onayla(String kok, ArgResults a) {
  if (a.rest.isEmpty) {
    stderr.writeln('onaylanacak slug ya da kod verin.\n$_kullanim');
    return 2;
  }
  final bugun = DateTime.now().toIso8601String().substring(0, 10);
  try {
    for (final y in onayla(kok, a.rest, tarih: bugun, not: a.option('not'))) {
      stdout.writeln('onaylandı: $y');
    }
    return 0;
  } on ArgumentError catch (e) {
    stderr.writeln(e.message);
    return 1;
  } on StateError catch (e) {
    stderr.writeln(e.message);
    return 1;
  }
}

Hedef _hedef(ArgResults a) => switch (a.option('hedef')) {
  'yerel' => YerelHedef(db: a.option('db')!),
  _ => CanliHedef(),
};

Future<int> _yayinla(String kok, ArgResults a) async {
  final r = yukle(kok);
  try {
    final hedef = _hedef(a);
    stdout.writeln('Hedef: ${hedef.ad}${a.flag('kuru') ? ' (kuru çalıştırma)' : ''}');
    final s = await yayinla(
      hedef,
      r.depo,
      kuru: a.flag('kuru'),
      sil: a.flag('sil'),
      yuklemeBulgulari: r.bulgular,
    );
    yayinRaporu(s, stdout);
    if (a.flag('kuru')) stdout.write('\n${s.sql}');
    return 0;
  } on HedefHatasi catch (e) {
    stderr.writeln('${e.belirsiz ? 'YAYIN SONUCU BİLİNMİYOR' : 'YAYIN YAPILMADI'}: ${e.mesaj}');
    return 3;
  }
}

void yayinRaporu(YayinSonucu s, IOSink o) {
  final p = s.plan;
  void liste(String baslik, List<String> l) {
    if (l.isEmpty) return;
    o.writeln('$baslik:');
    for (final x in l) {
      o.writeln('  - $x');
    }
  }

  liste('Yazılacak', p.yazilacak);
  liste('Zaten aynı (yalnız özet kaydedildi)', p.eslesen);
  liste('Onay bekleyen değişiklik (canlıdaki eski hâli duruyor)', p.onayBekleyen);
  liste('Canlıda taslak (dokunulmadı)', p.canlidaTaslak);
  liste(p.sil ? 'Silindi' : 'Silinecek (--sil ile silinir)', p.silinecek);
  liste('Araç ağacında dosyada olmayan (silinmez)', p.aracFazla);
  liste('Canlıda ama dosyada yayinda: false (gizlenmez, silinmez)', p.aracGizli);
  if (p.yazilacak.isEmpty && p.eslesen.isEmpty && !(p.sil && p.silinecek.isNotEmpty)) {
    o.writeln('Değişiklik yok.');
  }
  final d = s.dogrulama;
  if (s.dogrulamaHatasi != null) {
    o.writeln('Yayın uygulandı, ancak doğrulama okunamadı: ${s.dogrulamaHatasi}');
    return;
  }
  if (d == null) {
    o.writeln(
      'release: ${p.release} → ${p.release + (p.degisiklikVar ? 1 : 0)} (kuru çalıştırma, yazılmadı)',
    );
    return;
  }
  o.writeln('release: ${p.release} → ${d['release']}');
  final motorlar = (d['motorlar'] as Map? ?? const {});
  for (final e in motorlar.entries) {
    o.writeln('${e.key}: ${e.value} rehber');
  }
}

int _onizleme(String kok, ArgResults a) {
  final r = yukle(kok);
  final bulgular = [...r.bulgular, ...kontrolEt(r.depo)];
  final html = onizlemeHtml(
    r.depo,
    bulgular,
    hepsi: a.flag('hepsi'),
    secili: a.rest.isEmpty ? null : a.rest.toSet(),
  );
  final f = File('$kok/tools/content/.cikti/onizleme.html')..createSync(recursive: true);
  f.writeAsStringSync(html);
  stdout.writeln('yazıldı: ${f.path}');
  return 0;
}

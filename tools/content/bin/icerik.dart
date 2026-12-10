import 'dart:io';

import 'package:args/args.dart';
import 'package:icerik/src/bulgu.dart';
import 'package:icerik/src/kok.dart';
import 'package:icerik/src/kontrol.dart';
import 'package:icerik/src/onayla.dart';
import 'package:icerik/src/yukle.dart';

const _kullanim = '''Kullanım: dart run bin/icerik.dart <komut>
Komutlar:
  kontrol                                   içerik dosyalarını denetler
  onayla <slug|kod>... [--not "metin"]      öğeleri onaylar (durum, tarih, içerik özeti)''';

Future<void> main(List<String> argumanlar) async {
  final p = ArgParser()..addCommand('kontrol');
  p.addCommand('onayla', ArgParser()..addOption('not', help: 'onay notu'));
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
      exit(_kontrol(kok));
    case 'onayla':
      exit(_onayla(kok, komut));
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

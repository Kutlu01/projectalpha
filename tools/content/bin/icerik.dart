import 'dart:io';

import 'package:args/args.dart';
import 'package:icerik/src/bulgu.dart';
import 'package:icerik/src/kok.dart';
import 'package:icerik/src/kontrol.dart';
import 'package:icerik/src/yukle.dart';

const _kullanim = '''Kullanım: dart run bin/icerik.dart <komut>
Komutlar:
  kontrol                                   içerik dosyalarını denetler''';

Future<void> main(List<String> argumanlar) async {
  final p = ArgParser()..addCommand('kontrol');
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

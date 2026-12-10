import 'dart:io';

import 'package:icerik/src/kontrol.dart';
import 'package:icerik/src/kok.dart';
import 'package:icerik/src/onayla.dart';
import 'package:icerik/src/yayin.dart';
import 'package:icerik/src/yukle.dart';
import 'package:test/test.dart';

import 'yardimci/repo.dart';

void main() {
  test('tirnaksiz sayilar yazildigi gibi okunur', () {
    final araclar = ornekOku('araclar.yaml').replaceFirst('deger: "4.5"', 'deger: 4.50');
    final r = yukle(geciciRepo({'content/araclar.yaml': araclar}));
    expect(r.bulgular, isEmpty);
    final d = r.depo.araclar.markalar.single.modeller.single.nesiller.single.motorlar.single.degerler.single;
    expect(d.deger, '4.50');
    final aletler = '${ornekOku('aletler.yaml')}  - ad: 012\n';
    expect(yukle(geciciRepo({'content/aletler.yaml': aletler})).depo.aletler.last.ad, '012');
  });

  group('yaml hatalari turkce', () {
    test('ayni alan iki kez', () {
      final metin = ornekOku('rehberler/ornek-rehber.yaml').replaceFirst('zorluk: 1', 'zorluk: 1\nzorluk: 2');
      final b = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': metin})).bulgular.single;
      expect(b.mesaj, contains('aynı alan iki kez yazılmış'));
      expect(b.mesaj, isNot(contains('Duplicate')));
    });
    test('sekme karakteri', () {
      final metin = ornekOku('rehberler/ornek-rehber.yaml')
          .replaceFirst('  - motor_ailesi: K9K', '\t- motor_ailesi: K9K');
      final b = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': metin})).bulgular.single;
      expect(b.mesaj, contains('sekme'));
    });
  });

  group('rehber ici tekrar', () {
    test('ayni alet iki kez', () {
      final metin = ornekOku('rehberler/ornek-rehber.yaml')
          .replaceFirst('  - Temiz bez\n', '  - Temiz bez\n  - Temiz bez\n');
      final b = kontrolEt(yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': metin})).depo);
      expect(b.map((x) => x.mesaj), contains('aynı alet iki kez yazılmış: Temiz bez'));
    });
    test('ayni kapsam iki kez', () {
      final metin = ornekOku('rehberler/ornek-rehber.yaml')
          .replaceFirst('  - motor_ailesi: K9K\n', '  - motor_ailesi: K9K\n  - motor_ailesi: K9K\n');
      final b = kontrolEt(yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': metin})).depo);
      expect(b.map((x) => x.mesaj), contains('aynı kapsam iki kez yazılmış: motor_ailesi K9K'));
    });
  });

  test('onayla satir sonlarini ve bomu korur', () {
    final crlf = '﻿${ornekOku('isiklar/ornek-isik.yaml').replaceAll('\n', '\r\n')}';
    final kok = geciciRepo({'content/isiklar/ornek-isik.yaml': crlf});
    onayla(kok, ['ornek-isik'], tarih: '2026-12-10');
    final yeni = File('$kok/content/isiklar/ornek-isik.yaml').readAsStringSync();
    // readAsStringSync BOM'u atar; ham bayta bakılır.
    expect(File('$kok/content/isiklar/ornek-isik.yaml').readAsBytesSync().take(3), [0xEF, 0xBB, 0xBF]);
    expect(yeni.replaceAll('\r\n', ''), isNot(contains('\n')));
    expect(yeni, contains('durum: onaylandi\r\n'));
    expect(yukle(kok).depo.isiklar.single.durum.name, 'onaylandi');
  });

  group('yalniz yayini engelleyen hatalar', () {
    test('gercek icerikte yok (taslak hatasi sayilmaz)', () {
      final r = yukle(repoKoku());
      expect(yayinEngelleri(r.depo, r.bulgular), isEmpty);
    });
    test('onayli ogedeki hata sayilir', () {
      final kok = gercekIcerikKopyasi(repoKoku());
      degistir(kok, 'content/aletler.yaml', '  - ad: Temiz bez\n    simge: cloth\n', '');
      final r = yukle(kok);
      expect(yayinEngelleri(r.depo, r.bulgular).map((b) => b.mesaj), contains(contains('bilinmeyen alet')));
    });
  });

  test('kontrol --yayin yalniz yayini engelleyen hatalarda 1 doner', () {
    final r = Process.runSync('dart', ['run', 'bin/icerik.dart', 'kontrol', '--yayin']);
    expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
    expect(r.stdout as String, contains('yayını engelleyen 0 hata'));
  });
}

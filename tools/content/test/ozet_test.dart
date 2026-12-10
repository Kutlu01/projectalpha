import 'package:icerik/src/kontrol.dart';
import 'package:icerik/src/ozet.dart';
import 'package:icerik/src/yukle.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import 'yardimci/repo.dart';

String oz(String yaml) => icerikOzeti(loadYamlNode(yaml) as YamlMap);

void main() {
  test('ozet yorumdan ve sira farkindan etkilenmez', () {
    expect(oz('a: 1\nb:\n  - x: 2\n    y: 3\n'), oz('# yorum\nb:\n  - y: 3  # satır sonu\n    x: 2\na: 1\n'));
  });

  test('ozet haric alanlardan etkilenmez', () {
    const temel = 'slug: s\nbaslik: B\n';
    expect(
      oz(temel),
      oz(
        '${temel}durum: onaylandi\nonay:\n  tarih: "2026-12-10"\n  ozet_hash: abc\n'
        'kaynaklar: [k]\ninceleme_notu: bak\n',
      ),
    );
  });

  test('icerik degisince ozet degisir', () {
    expect(oz('adimlar:\n  - metin: Yağ\n'), isNot(oz('adimlar:\n  - metin: Yağı\n')));
  });

  test('ozet 16 hex karakterdir', () {
    expect(oz('a: 1'), matches(RegExp(r'^[0-9a-f]{16}$')));
  });

  test('kanonik json anahtarlari siralar', () {
    expect(
      kanonikJson({
        'b': 1,
        'a': [
          {'d': 1, 'c': null},
        ],
      }),
      '{"a":[{"c":null,"d":1}],"b":1}',
    );
  });

  test('crlf ve bom ozeti degistirmez', () {
    final lf = ornekOku('rehberler/ornek-rehber.yaml')
        .replaceFirst('guvenlik: Dikkatli olun.', 'guvenlik: |\n  Birinci satır.\n  İkinci satır.');
    final crlf = '﻿${lf.replaceAll('\n', '\r\n')}';
    final a = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': lf}));
    final b = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': crlf}));
    expect(b.bulgular, isEmpty);
    expect(icerikOzeti(b.depo.rehberler.single.dugum), icerikOzeti(a.depo.rehberler.single.dugum));
    expect(b.depo.rehberler.single.guvenlik, 'Birinci satır.\nİkinci satır.\n');
  });

  test('ozet tutmayan onay hatadir', () {
    final r0 = yukle(geciciRepo());
    final ozet = icerikOzeti(r0.depo.rehberler.single.dugum);
    final onayli = ornekOku('rehberler/ornek-rehber.yaml')
        .replaceFirst('durum: taslak', 'durum: onaylandi\nonay:\n  tarih: "2026-12-10"\n  ozet_hash: $ozet');
    final r1 = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': onayli}));
    expect(r1.depo.rehberler.single.onayli, isTrue);
    expect(kontrolEt(r1.depo), isEmpty);

    final degisti = onayli.replaceFirst('Çubuğu çıkarın.', 'Çubuğu yavaşça çıkarın.');
    final r2 = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': degisti}));
    expect(r2.depo.rehberler.single.onayli, isFalse);
    expect(kontrolEt(r2.depo).map((b) => b.mesaj), contains(contains('yeniden onay gerekiyor')));
  });

  test('ozetsiz onaylandi da onaysizdir', () {
    final metin = ornekOku('rehberler/ornek-rehber.yaml').replaceFirst('durum: taslak', 'durum: onaylandi');
    final r = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': metin}));
    expect(r.depo.rehberler.single.onayli, isFalse);
    expect(kontrolEt(r.depo).map((b) => b.mesaj), contains(contains('yeniden onay gerekiyor')));
  });
}

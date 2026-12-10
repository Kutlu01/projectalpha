import 'package:icerik/src/bulgu.dart';
import 'package:icerik/src/kontrol.dart';
import 'package:icerik/src/yukle.dart';
import 'package:test/test.dart';

import 'yardimci/repo.dart';

const _r = 'content/rehberler/ornek-rehber.yaml';
const _i = 'content/isiklar/ornek-isik.yaml';
const _b = 'content/belirtiler/ornek-belirti.yaml';
const _a = 'content/araclar.yaml';
const _al = 'content/aletler.yaml';

List<Bulgu> kontrolle([Map<String, String?> d = const {}]) {
  final r = yukle(geciciRepo(d));
  expect(r.bulgular, isEmpty, reason: 'yükleme hatasız olmalı: ${r.bulgular}');
  return kontrolEt(r.depo);
}

String rehber(String eski, String yeni) {
  final s = ornekOku('rehberler/ornek-rehber.yaml');
  expect(s, contains(eski));
  return s.replaceFirst(eski, yeni);
}

String ornek(String dosya, String eski, String yeni) {
  final s = ornekOku(dosya);
  expect(s, contains(eski));
  return s.replaceFirst(eski, yeni);
}

Matcher bulgu(Seviye s, String parca) =>
    contains(predicate<Bulgu>((b) => b.seviye == s && b.mesaj.contains(parca), '$s "$parca"'));
Matcher hata(String parca) => bulgu(Seviye.hata, parca);
Matcher uyari(String parca) => bulgu(Seviye.uyari, parca);

void main() {
  test('gecerli ornek bulgusuz', () => expect(kontrolle(), isEmpty));

  group('tekrarlanan', () {
    test('slug', () {
      // Rehber/ışık/belirti için dosya adı kuralı tekrarı zaten engeller; ağaçta tekrar mümkündür.
      final b = kontrolle({_a: '${ornekOku('araclar.yaml')}  - slug: renault\n    ad: Renault 2\n'});
      expect(b, hata('tekrarlanan slug: renault'));
    });
    test('kod', () {
      final b = kontrolle({
        _a: ornek(
          'araclar.yaml',
          'motor_aileleri:\n',
          'motor_aileleri:\n  - kod: K9K\n    ad: X\n    yakit: dizel\n',
        ),
      });
      expect(b, hata('tekrarlanan kod: K9K'));
    });
    test('alet', () {
      final b = kontrolle({_al: '${ornekOku('aletler.yaml')}  - ad: Temiz bez\n'});
      expect(b, hata('tekrarlanan ad: Temiz bez'));
    });
    test('motor slug', () {
      final s = ornekOku('araclar.yaml');
      final motor = s.substring(s.indexOf('              - slug: renault-clio-5-15dci-100'));
      final b = kontrolle({_a: '$s$motor'});
      expect(b, hata('tekrarlanan slug: renault-clio-5-15dci-100'));
    });
  });

  test('bilinmeyen kategori', () {
    expect(
      kontrolle({_r: rehber('kategori: bakim-yag', 'kategori: bakim-yok')}),
      hata('bilinmeyen kategori: bakim-yok'),
    );
  });

  test('bilinmeyen alet', () {
    expect(
      kontrolle({_r: rehber('  - Temiz bez', '  - Tork anahtarı')}),
      hata('bilinmeyen alet: Tork anahtarı'),
    );
  });

  group('bilinmeyen arac', () {
    test('uygulanir model', () {
      expect(
        kontrolle({_r: rehber('motor_ailesi: K9K', 'model: renault/megane')}),
        hata('bilinmeyen araç: renault/megane'),
      );
    });
    test('isik notu', () {
      expect(
        kontrolle({
          _i: ornek('isiklar/ornek-isik.yaml', 'model: renault/clio', 'nesil: renault/clio/clio-4'),
        }),
        hata('bilinmeyen araç: renault/clio/clio-4'),
      );
    });
    test('aile', () {
      expect(kontrolle({_r: rehber('motor_ailesi: K9K', 'motor_ailesi: H5H')}), hata('bilinmeyen araç: H5H'));
    });
    test('motor', () {
      expect(
        kontrolle({_r: rehber('motor_ailesi: K9K', 'motor: yok-motor')}),
        hata('bilinmeyen araç: yok-motor'),
      );
    });
  });

  test('motorun ailesi tanimsiz', () {
    expect(kontrolle({_a: ornek('araclar.yaml', 'aile: K9K', 'aile: H5H')}), hata('bilinmeyen aile: H5H'));
  });

  test('rehberin adimi yok', () {
    final s = ornekOku('rehberler/ornek-rehber.yaml');
    final b = kontrolle({_r: s.substring(0, s.indexOf('adimlar:'))});
    expect(b, hata('rehberin adımı yok'));
  });

  test('uygulanir bos', () {
    expect(kontrolle({_r: rehber('uygulanir:\n  - motor_ailesi: K9K\n', '')}), hata('uygulanir boş'));
  });

  test('zorluk 3 kendin yap olamaz', () {
    expect(
      kontrolle({_r: rehber('zorluk: 1', 'zorluk: 3')}),
      hata('zorluk 3 olan rehber kendin_yap: true olamaz'),
    );
  });

  group('ariza agaci', () {
    test('soru var cevap yok', () {
      const metin =
          'slug: ornek-belirti\ndurum: taslak\nbaslik: B\nkategori: tamir-ariza-tespiti\n'
          'akis:\n  soru: S?\n';
      expect(kontrolle({_b: metin}), hata('soru var ama cevap yok'));
    });
    test('cevap var soru yok', () {
      expect(
        kontrolle({_b: ornek('belirtiler/ornek-belirti.yaml', '  soru: Işık kırmızı mı?\n', '')}),
        hata('cevap var ama soru yok'),
      );
    });
    test('hem soru hem kontrol', () {
      expect(
        kontrolle({
          _b: ornek(
            'belirtiler/ornek-belirti.yaml',
            '      kontrol: Hemen durun.\n',
            '      kontrol: Hemen durun.\n      soru: Ne?\n',
          ),
        }),
        hata('düğüm hem soru hem kontrol içeriyor'),
      );
    });
    test('yaprakta kontrol yok', () {
      expect(
        kontrolle({_b: ornek('belirtiler/ornek-belirti.yaml', '      kontrol: Hemen durun.\n', '')}),
        hata('yaprakta kontrol metni yok'),
      );
    });
    test('yaprak ustaya yonlendirmiyor', () {
      final b = kontrolle({
        _b: ornek('belirtiler/ornek-belirti.yaml', 'düşükse ustaya gösterin.', 'düşükse yağ ekleyin.'),
      });
      expect(b, hata('yaprak ustaya yönlendirmiyor'));
    });
    test('Ustaya buyuk harfle de sayilir', () {
      expect(
        kontrolle({
          _b: ornek('belirtiler/ornek-belirti.yaml', 'düşükse ustaya gösterin.', 'düşükse. Ustaya gösterin.'),
        }),
        isEmpty,
      );
    });
    test('kok disinda etiket zorunlu', () {
      expect(
        kontrolle({
          _b: ornek('belirtiler/ornek-belirti.yaml', '    - etiket: Evet\n      kontrol', '    - kontrol'),
        }),
        hata('kök dışındaki düğümde etiket zorunlu'),
      );
    });
    test('bilinmeyen rehber', () {
      expect(
        kontrolle({_b: ornek('belirtiler/ornek-belirti.yaml', 'rehber: ornek-rehber', 'rehber: x')}),
        hata('bilinmeyen rehber: x'),
      );
    });
  });

  test('onayli icerik taslak rehbere basvurmaz', () {
    final b = kontrolle({_b: ornek('belirtiler/ornek-belirti.yaml', 'durum: taslak', 'durum: onaylandi')});
    expect(b, hata('onaylı içerik onaysız rehbere başvuruyor: ornek-rehber'));
  });

  test('teknik degerin kaynagi yok', () {
    expect(
      kontrolle({_a: ornek('araclar.yaml', '                    kaynak: Örnek kaynak\n', '')}),
      hata('teknik değerin kaynağı yok'),
    );
  });

  test('isik notunda hepsi olmaz', () {
    expect(
      kontrolle({_i: ornek('isiklar/ornek-isik.yaml', 'model: renault/clio', 'hepsi: true')}),
      hata('ışık notunda hepsi kapsamı kullanılamaz'),
    );
  });

  group('riskli konu', () {
    test('fren balatasi uyari verir', () {
      expect(
        kontrolle({
          _r: rehber('zorluk: 1', 'zorluk: 2').replaceFirst('Çubuğu çıkarın.', 'Fren balatasını sökün.'),
        }),
        uyari('riskli konu'),
      );
    });
    test('el freni uyari vermez', () {
      expect(kontrolle({_r: rehber('park edin.', 'park edin, el frenini çekin.')}), isEmpty);
    });
    test('buyuk I ile KRİKO', () {
      expect(kontrolle({_r: rehber('Çubuğu çıkarın.', 'KRİKO ile kaldırın.')}), uyari('riskli konu'));
    });
    test('zorluk 3 rehberde uyari yok', () {
      final s = rehber('zorluk: 1', 'zorluk: 3')
          .replaceFirst('kendin_yap: true', 'kendin_yap: false')
          .replaceFirst('Çubuğu çıkarın.', 'Fren balatasını sökün.');
      expect(kontrolle({_r: s}), isEmpty);
    });
  });

  group('kaynaksiz sayi', () {
    test('25 Nm uyari verir', () {
      expect(
        kontrolle({_r: rehber('Çubuğu çıkarın.', 'Cıvatayı 25 Nm ile sıkın.')}),
        uyari('kaynaksız sayı'),
      );
    });
    test('kaynak eklenince vermez', () {
      final s = "${rehber('Çubuğu çıkarın.', 'Cıvatayı 25 Nm ile sıkın.')}kaynaklar:\n  - Servis kılavuzu\n";
      expect(kontrolle({_r: s}), isEmpty);
    });
  });

  test('kirmizi isik surulebilir uyarisi', () {
    expect(
      kontrolle({_i: ornek('isiklar/ornek-isik.yaml', 'renk: sari', 'renk: kirmizi')}),
      uyari('kırmızı ışık için surulebilir: true'),
    );
  });

  test('medya henuz yayinlanamaz', () {
    expect(
      kontrolle({_r: rehber('    uyari: Sıcak', '    medya: a.svg\n    uyari: Sıcak')}),
      uyari('medya henüz yayınlanamaz'),
    );
  });

  test('bulgu satiri alanin satiridir', () {
    final b = kontrolle({_r: rehber('kategori: bakim-yag', 'kategori: bakim-yok')}).single;
    expect(b.satir, 3);
    expect(b.dosya, _r);
  });
}

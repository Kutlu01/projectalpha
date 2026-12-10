import 'package:icerik/src/bulgu.dart';
import 'package:icerik/src/model.dart';
import 'package:icerik/src/yukle.dart';
import 'package:test/test.dart';

import 'yardimci/repo.dart';

void main() {
  test('gecerli ornek hatasiz yuklenir', () {
    final r = yukle(geciciRepo());
    expect(r.bulgular, isEmpty);
    expect(r.depo.rehberler.single.adimlar.length, 2);
    expect(r.depo.belirtiler.single.akis.cevaplar.length, 2);
    expect(r.depo.rehberler.single.uygulanir.single.tur, KapsamTuru.motorAilesi);
    expect(r.depo.isiklar.single.notlar.single.kapsam.ref, 'renault/clio');
    expect(
      r.depo.araclar.markalar.single.modeller.single.nesiller.single.motorlar.single.degerler.single.kaynak,
      'Örnek kaynak',
    );
    expect(r.depo.aletler.map((a) => a.ad), ['Temiz bez', 'İş eldiveni']);
  });

  test('bozuk yaml satirli hata verir', () {
    final r = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': 'slug: x\nbaslik: [kapanmamis\n'}));
    final b = r.bulgular.single;
    expect(b.seviye, Seviye.hata);
    expect(b.satir, isNotNull);
    expect(b.mesaj, contains('YAML okunamadı'));
    expect(b.dosya, 'content/rehberler/ornek-rehber.yaml');
    expect(r.depo.rehberler, isEmpty);
    expect(r.depo.isiklar, hasLength(1), reason: 'diğer dosyalar yüklenmeye devam eder');
  });

  group('yanlis tur satirli hata verir', () {
    test('zorluk', () {
      final metin = ornekOku('rehberler/ornek-rehber.yaml').replaceFirst('zorluk: 1', 'zorluk: iki');
      final b = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': metin})).bulgular.single;
      expect(b.mesaj, allOf(contains('zorluk'), contains('1, 2 ya da 3')));
      expect(b.satir, 6);
    });
    test('durum', () {
      final metin = ornekOku('rehberler/ornek-rehber.yaml').replaceFirst('durum: taslak', 'durum: onaylı');
      final b = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': metin})).bulgular.single;
      expect(b.mesaj, contains('taslak ya da onaylandi'));
      expect(b.satir, 2);
    });
    test('bos dosya', () {
      final b = yukle(geciciRepo({'content/isiklar/ornek-isik.yaml': ''})).bulgular.single;
      expect(b.mesaj, contains('dosya boş'));
    });
    test('liste yerine metin', () {
      final metin = ornekOku('rehberler/ornek-rehber.yaml')
          .replaceFirst(RegExp(r'adimlar:[\s\S]*'), 'adimlar: hepsi bir arada\n');
      final b = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': metin})).bulgular.single;
      expect(b.mesaj, contains('adimlar'));
      expect(b.mesaj, contains('liste'));
    });
  });

  test('eksik zorunlu alan', () {
    final metin = ornekOku('rehberler/ornek-rehber.yaml').replaceFirst('baslik: Örnek rehber\n', '');
    final b = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': metin})).bulgular.single;
    expect(b.mesaj, contains('zorunlu alan eksik: baslik'));
  });

  test('dosya adi slug ile ayni olmali', () {
    final r = yukle(
      geciciRepo({
        'content/rehberler/ornek-rehber.yaml': null,
        'content/rehberler/a.yaml': ornekOku('rehberler/ornek-rehber.yaml'),
        'content/belirtiler/ornek-belirti.yaml': null,
      }),
    );
    expect(r.bulgular.single.mesaj, contains('dosya adı'));
  });

  test('bilinmeyen alan hata verir', () {
    final metin = ornekOku('rehberler/ornek-rehber.yaml').replaceFirst('baslik:', 'basilk:');
    final bulgular = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': metin})).bulgular;
    expect(bulgular.map((b) => b.mesaj), contains(contains('bilinmeyen alan: basilk')));
  });

  group('kapsam ayristirilir', () {
    String ile(String kapsam) =>
        ornekOku('rehberler/ornek-rehber.yaml').replaceFirst('  - motor_ailesi: K9K', kapsam);
    test('model', () {
      final k = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': ile('  - model: renault/clio')}))
          .depo
          .rehberler
          .single
          .uygulanir
          .single;
      expect(k.tur, KapsamTuru.model);
      expect(k.ref, 'renault/clio');
      expect(k.tur.dbAdi, 'model');
    });
    test('hepsi', () {
      final k = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': ile('  - hepsi: true')}))
          .depo
          .rehberler
          .single
          .uygulanir
          .single;
      expect(k.tur, KapsamTuru.hepsi);
      expect(k.ref, isNull);
      expect(k.tur.dbAdi, 'all');
    });
    test('bilinmeyen', () {
      final b = yukle(geciciRepo({'content/rehberler/ornek-rehber.yaml': ile('  - renk: x')}))
          .bulgular
          .single;
      expect(b.mesaj, contains('bilinmeyen kapsam'));
    });
  });

  test('bulgu bicimi', () {
    expect(Bulgu(Seviye.hata, 'content/a.yaml', 12, 'm').toString(), 'content/a.yaml:12: HATA: m');
    expect(Bulgu(Seviye.uyari, 'content/a.yaml', null, 'm').toString(), 'content/a.yaml: UYARI: m');
  });
}

import 'package:icerik/src/hedef.dart';
import 'package:icerik/src/kok.dart';
import 'package:icerik/src/onayla.dart';
import 'package:icerik/src/ozet.dart';
import 'package:icerik/src/projeksiyon.dart';
import 'package:icerik/src/yukle.dart';
import 'package:test/test.dart';

import 'yardimci/db.dart';
import 'yardimci/repo.dart';

void main() {
  final gercek = yukle(repoKoku()).depo;

  test('dosya projeksiyonu yalniz onaylilari icerir', () {
    expect(dosyaProjeksiyonu(gercek).keys.toSet(), {
      'arac_agaci/hepsi',
      'aletler/hepsi',
      'rehber/motor-yagi-seviye-kontrolu',
      'isik/yag-basinci',
      'isik/motor-ariza',
      'isik/lastik-basinci',
      'belirti/yag-uyari-isigi-yandi',
    });
  });

  test('rehber projeksiyonu bicimi', () {
    final p = dosyaProjeksiyonu(gercek)['rehber/motor-yagi-seviye-kontrolu'] as Map;
    expect(p['kategori'], 'bakim-yag');
    expect((p['adimlar'] as List).first, {
      'no': 1,
      'baslik': 'Aracı hazırlayın',
      'metin': 'Aracı **düz bir zemine** park edin, el frenini çekin ve motoru kapatın.',
      'uyari': null,
      'medya': null,
    });
    expect(p['uygulanir'], [
      {'kapsam': 'engine_family', 'ref': 'K9K'},
    ]);
    expect(p['aletler'], [
      {'ad': 'Temiz bez', 'not': null},
      {'ad': 'İş eldiveni', 'not': null},
    ]);
  });

  test('yayinda olmayan arac projeksiyona girmez', () {
    final araclar = ornekOku('araclar.yaml').replaceFirst('            motorlar:', '''            motorlar: []
          - slug: clio-6
            ad: Clio 6
            yil_baslangic: 2026
            yayinda: false
            motorlar:''');
    final rehber = ornekOku('rehberler/ornek-rehber.yaml')
        .replaceFirst('  - motor_ailesi: K9K', '  - motor_ailesi: K9K\n  - nesil: renault/clio/clio-6');
    final kok = geciciRepo({'content/araclar.yaml': araclar, 'content/rehberler/ornek-rehber.yaml': rehber});
    onayla(kok, ['ornek-rehber'], tarih: '2026-12-10');
    final p = dosyaProjeksiyonu(yukle(kok).depo);
    final nesiller =
        (((p['arac_agaci/hepsi'] as Map)['markalar'] as List).single['modeller'] as List).single['nesiller']
            as List;
    expect(nesiller.map((n) => n['slug']), ['clio-5']);
    expect((p['rehber/ornek-rehber'] as Map)['uygulanir'], [
      {'kapsam': 'engine_family', 'ref': 'K9K'},
    ]);
  });

  test('projeksiyon ozeti tam sha256', () {
    expect(projeksiyonOzeti({'a': 1}), matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(projeksiyonOzeti({'a': 1, 'b': 2}), projeksiyonOzeti({'b': 2, 'a': 1}));
  });

  group('veritabani', tags: ['db'], () {
    late YerelHedef db;
    setUpAll(() async => db = await testDb('icerik_projeksiyon'));

    test('seedli veritabani dosyalarla ayni', () async {
      final durum = dbProjeksiyonunuDuzenle(await db.jsonSorgu(dbDurumSql(gercek)) as Map<String, Object?>);
      final dosya = dosyaProjeksiyonu(gercek);
      final ogeler = durum['ogeler'] as Map;
      for (final k in dosya.keys) {
        expect(kanonikJson(ogeler[k]), kanonikJson(dosya[k]), reason: k);
      }
    });

    test('dbDurum taslak rehberi ve sync bilgisini verir', () async {
      final durum = await db.jsonSorgu(dbDurumSql(gercek)) as Map;
      expect((durum['rehber_durumlari'] as Map)['motor-yagi-degisimi'], 'draft');
      expect(durum['sync'], isEmpty);
      expect(durum['release'], 1);
      expect(durum['arac_fazla'], isEmpty);
      expect(durum['isiklar'], unorderedEquals(['yag-basinci', 'motor-ariza', 'lastik-basinci']));
    });

    test('dosyada olmayan arac dugumu raporlanir', () async {
      await db.uygula("insert into brand (slug, name) values ('fiat', 'Fiat');");
      final durum = await db.jsonSorgu(dbDurumSql(gercek)) as Map;
      expect(durum['arac_fazla'], ['marka:fiat']);
      await db.uygula("delete from brand where slug = 'fiat';");
    });

    test('yerel hedef sql hatasini HedefHatasi olarak atar', () async {
      expect(
        db.jsonSorgu('select 1/0'),
        throwsA(isA<HedefHatasi>().having((e) => e.mesaj, 'mesaj', contains('division by zero'))),
      );
    });

    test('turkce metin bozulmadan doner', () async {
      expect(await db.jsonSorgu("select to_jsonb('İş eldiveni ğüşöç'::text)"), 'İş eldiveni ğüşöç');
    });
  });
}

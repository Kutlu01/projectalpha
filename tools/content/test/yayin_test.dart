import 'dart:convert';
import 'dart:io';

import 'package:icerik/src/hedef.dart';
import 'package:icerik/src/kok.dart';
import 'package:icerik/src/onayla.dart';
import 'package:icerik/src/projeksiyon.dart';
import 'package:icerik/src/yayin.dart';
import 'package:icerik/src/yukle.dart';
import 'package:test/test.dart';

import 'yardimci/db.dart';
import 'yardimci/repo.dart';

const _rehber = 'content/rehberler/motor-yagi-seviye-kontrolu.yaml';
const _motor = 'renault-clio-5-15dci-100';

Map<String, Object?> bosDurum({
  Map<String, Object?> ogeler = const {},
  Map<String, String> rehberDurumlari = const {},
  List<String> isiklar = const [],
  List<String> belirtiler = const [],
  Map<String, String> sync = const {},
}) => {
  'release': 1,
  'rehber_durumlari': rehberDurumlari,
  'isiklar': isiklar,
  'belirtiler': belirtiler,
  'sync': sync,
  'arac_fazla': <String>[],
  'ogeler': ogeler,
};

class SayacHedef implements Hedef {
  int cagri = 0;
  @override
  String get ad => 'sahte';
  @override
  Future<Object?> jsonSorgu(String sql) async {
    cagri++;
    return null;
  }

  @override
  Future<void> uygula(String sql) async => cagri++;
}

Future<Object?> anon(Hedef h, String sorgu) =>
    h.jsonSorgu('begin; set local role anon; select $sorgu; rollback;');

/// Belirti düğümlerinin id/parent_id alanlarını, sort yollarıyla değiştirir (kimlikler karşılaştırılmaz).
Object? kimliksiz(Object? bundle) {
  final b = jsonDecode(jsonEncode(bundle)) as Map;
  for (final s in (b['symptoms'] as List).cast<Map>()) {
    final nodes = (s['nodes'] as List).cast<Map>();
    final byId = {for (final n in nodes) n['id']: n};
    String yol(Map n) =>
        n['parent_id'] == null ? '${n['sort']}' : '${yol(byId[n['parent_id']]!)}.${n['sort']}';
    final yollar = {for (final n in nodes) n['id']: yol(n)};
    for (final n in nodes) {
      n['parent_id'] = n['parent_id'] == null ? null : yollar[n['parent_id']];
      n['id'] = yollar[n['id']];
    }
  }
  return b;
}

Object? fixture(String ad) => jsonDecode(File('${repoKoku()}/app/test/fixtures/$ad').readAsStringSync());

void main() {
  final gercekKok = seedKoku();
  final gercek = yukle(gercekKok).depo;
  final dosya = dosyaProjeksiyonu(gercek);

  group('planla', () {
    test('sync esitse atlanir', () {
      final p = planla(
        gercek,
        bosDurum(sync: {for (final e in dosya.entries) e.key: projeksiyonOzeti(e.value)}),
      );
      expect(p.yazilacak, isEmpty);
      expect(p.eslesen, isEmpty);
      expect(p.degisiklikVar, isFalse);
    });

    test('sync farkliysa yazilir', () {
      final p = planla(gercek, bosDurum(sync: {for (final k in dosya.keys) k: 'eski'}));
      expect(p.yazilacak, unorderedEquals(dosya.keys));
    });

    test('sync yoksa ve db esitse eslesen', () {
      final p = planla(
        gercek,
        bosDurum(
          ogeler: dosya,
          rehberDurumlari: {'motor-yagi-seviye-kontrolu': 'published', 'motor-yagi-degisimi': 'draft'},
        ),
      );
      expect(p.yazilacak, isEmpty);
      expect(p.eslesen, hasLength(7));
      expect(p.canlidaTaslak, ['motor-yagi-degisimi']);
    });

    test('db esit ama rehber taslaksa yazilir', () {
      final p = planla(
        gercek,
        bosDurum(ogeler: dosya, rehberDurumlari: {'motor-yagi-seviye-kontrolu': 'draft'}),
      );
      expect(p.yazilacak, ['rehber/motor-yagi-seviye-kontrolu']);
    });

    test('onayi bozulan rehber onayBekleyen olur ve yazilmaz', () {
      final kok = gercekIcerikKopyasi(gercekKok);
      degistir(kok, _rehber, 'tekrar çıkarın.', 'yeniden çıkarın.');
      final depo = yukle(kok).depo;
      final p = planla(
        depo,
        bosDurum(ogeler: dosya, rehberDurumlari: {'motor-yagi-seviye-kontrolu': 'published'}),
      );
      expect(p.onayBekleyen, ['rehber/motor-yagi-seviye-kontrolu']);
      expect(p.yazilacak, isEmpty);
      expect(p.silinecek, isEmpty);
    });

    test('dosyada olmayan yayindaki rehber silinecek, --sil olmadan degisiklik sayilmaz', () {
      final durum = bosDurum(
        ogeler: dosya,
        rehberDurumlari: {'motor-yagi-seviye-kontrolu': 'published', 'eski-rehber': 'published'},
        isiklar: ['yag-basinci', 'motor-ariza', 'lastik-basinci', 'eski-isik'],
        belirtiler: ['yag-uyari-isigi-yandi', 'eski-belirti'],
        sync: {for (final e in dosya.entries) e.key: projeksiyonOzeti(e.value)},
      );
      final p = planla(gercek, durum);
      expect(p.silinecek, ['rehber/eski-rehber', 'isik/eski-isik', 'belirti/eski-belirti']);
      expect(p.degisiklikVar, isFalse);
      expect(planla(gercek, durum, sil: true).degisiklikVar, isTrue);
    });

    test('bu yayinda yayinlanan taslak canlidaTaslak listesinde gorunmez', () {
      final p = planla(
        gercek,
        bosDurum(ogeler: dosya, rehberDurumlari: {'motor-yagi-seviye-kontrolu': 'draft'}),
      );
      expect(p.yazilacak, ['rehber/motor-yagi-seviye-kontrolu']);
      expect(p.canlidaTaslak, isEmpty);
    });

    test('canlidaki taslak dokunulmaz ve silinmez', () {
      final p = planla(gercek, bosDurum(rehberDurumlari: {'baska-taslak': 'review'}), sil: true);
      expect(p.canlidaTaslak, ['baska-taslak']);
      expect(p.silinecek, isEmpty);
    });
  });

  test('onayli ogede hata varsa yayin baslamaz', () async {
    final kok = gercekIcerikKopyasi(gercekKok);
    degistir(kok, 'content/aletler.yaml', '  - ad: Temiz bez\n    simge: cloth\n', '');
    final h = SayacHedef();
    await expectLater(
      yayinla(h, yukle(kok).depo),
      throwsA(isA<HedefHatasi>().having((e) => e.mesaj, 'mesaj', contains('bilinmeyen alet'))),
    );
    expect(h.cagri, 0);
  });

  test('yukleme hatasi varsa yayin baslamaz', () async {
    final kok = gercekIcerikKopyasi(gercekKok);
    File('$kok/content/isiklar/motor-ariza.yaml').writeAsStringSync('kod: [bozuk\n');
    final r = yukle(kok);
    final h = SayacHedef();
    await expectLater(yayinla(h, r.depo, yuklemeBulgulari: r.bulgular), throwsA(isA<HedefHatasi>()));
    expect(h.cagri, 0);
  });

  group('veritabani', tags: ['db'], () {
    group('bos veritabani', () {
      late YerelHedef db;
      late YayinSonucu ilk;
      setUpAll(() async {
        db = await testDb('icerik_yayin_bos', seed: false);
        ilk = await yayinla(db, gercek);
      });

      test('uygulama paketini uretir', () async {
        expect(
          kimliksiz(await anon(db, "get_vehicle_bundle('$_motor')")),
          kimliksiz(fixture('bundle_clio5_15dci.json')),
        );
        expect(await anon(db, 'get_catalog()'), fixture('catalog.json'));
        expect(ilk.plan.yazilacak, hasLength(7));
      });

      test('taslak icerik veritabanina girmez', () async {
        expect(await db.jsonSorgu("select count(*) from guide where slug = 'motor-yagi-degisimi'"), 0);
      });

      test('dogrulama anon ile rehber sayisini verir', () {
        expect((ilk.dogrulama!['motorlar'] as Map)[_motor], 1);
        expect(ilk.dogrulama!['release'], 1);
      });

      test('ikinci yayin hicbir sey yazmaz', () async {
        final ikinci = await yayinla(db, gercek);
        expect(ikinci.plan.yazilacak, isEmpty);
        expect(ikinci.plan.eslesen, isEmpty);
        expect(await db.jsonSorgu('select get_content_release()'), 1);
      });
    });

    test('seedli veritabanina ilk yayin hicbir sey yazmaz', () async {
      final db = await testDb('icerik_yayin_seed');
      final s = await yayinla(db, gercek);
      expect(s.plan.yazilacak, isEmpty);
      expect(s.plan.eslesen, hasLength(7));
      expect(s.plan.canlidaTaslak, ['motor-yagi-degisimi']);
      expect(await db.jsonSorgu('select get_content_release()'), 1);
      expect(await db.jsonSorgu('select count(*) from content_sync'), 7);
      expect(await db.jsonSorgu("select version from guide where slug = 'motor-yagi-seviye-kontrolu'"), 1);
      expect(
        await db.jsonSorgu("select to_jsonb(status) from guide where slug = 'motor-yagi-degisimi'"),
        'draft',
      );
    });

    test('degisen rehber yalniz kendini yazar', () async {
      final db = await testDb('icerik_yayin_degisen');
      await yayinla(db, gercek);
      const dugumSql =
          "select jsonb_agg(n.id order by n.id) from diag_node n join symptom s on s.id = n.symptom_id";
      final dugumler = await db.jsonSorgu(dugumSql);
      final kok = gercekIcerikKopyasi(gercekKok);
      degistir(kok, _rehber, 'tekrar çıkarın.', 'yeniden çıkarın.');
      onayla(kok, ['motor-yagi-seviye-kontrolu'], tarih: '2026-12-10');
      final s = await yayinla(db, yukle(kok).depo);
      expect(s.plan.yazilacak, ['rehber/motor-yagi-seviye-kontrolu']);
      expect(await db.jsonSorgu("select version from guide where slug = 'motor-yagi-seviye-kontrolu'"), 2);
      expect(await db.jsonSorgu('select get_content_release()'), 2);
      expect(await db.jsonSorgu(dugumSql), dugumler);
      expect(s.dogrulama!['release'], 2);
    });

    test('ozel karakterler aynen yayinlanir', () async {
      final db = await testDb('icerik_yayin_ozel', seed: false);
      final kok = gercekIcerikKopyasi(gercekKok);
      const metin = 'Yağ\'ı "MIN" çizgisine \$\$ \\ kadar — İıŞşĞğ \$icerik\$';
      degistir(
        kok,
        _rehber,
        '"Aracı **düz bir zemine** park edin, el frenini çekin ve motoru kapatın."',
        jsonEncode(metin),
      );
      onayla(kok, ['motor-yagi-seviye-kontrolu'], tarih: '2026-12-10');
      await yayinla(db, yukle(kok).depo);
      final b = await anon(db, "get_vehicle_bundle('$_motor')") as Map;
      expect((((b['guides'] as List).single as Map)['steps'] as List).first['body_md'], metin);
    });

    test('belirti akisinda ozel karakterler aynen yayinlanir', () async {
      final db = await testDb('icerik_yayin_ozel_belirti', seed: false);
      final kok = gercekIcerikKopyasi(gercekKok);
      const yol = 'content/belirtiler/yag-uyari-isigi-yandi.yaml';
      const kontrol = 'Yağ\'ı \$icerik\$ \$icerik1\$ \$\$ \\ kontrol edin; end \$\$;';
      const ipucu = 'O\'nun "ipucu"su: \$\$ \\n \$icerik\$';
      degistir(
        kok,
        yol,
        '"Aracı güvenli bir yerde hemen durdurun ve motoru kapatın. Motoru tekrar çalıştırmayın."',
        jsonEncode(kontrol),
      );
      degistir(kok, yol, '"Tarih ve kaç km önce yapıldığı"', jsonEncode(ipucu));
      onayla(kok, ['yag-uyari-isigi-yandi'], tarih: '2026-12-10');
      await yayinla(db, yukle(kok).depo);
      final b = await anon(db, "get_vehicle_bundle('$_motor')") as Map;
      final belirti = (b['symptoms'] as List).single as Map;
      expect((belirti['nodes'] as List).map((n) => (n as Map)['check_text']), contains(kontrol));
      expect((belirti['handover'] as List).map((h) => (h as Map)['hint']), contains(ipucu));
    });

    test('zengin ornek yayinlanip okununca dosyayla ayni', () async {
      final db = await testDb('icerik_yayin_ornek', seed: false);
      final kok = geciciRepo();
      onayla(kok, ['ornek-rehber', 'ornek-isik', 'ornek-belirti'], tarih: '2026-12-10');
      final depo = yukle(kok).depo;
      final ilk = await yayinla(db, depo);
      expect(ilk.plan.yazilacak, isNotEmpty);
      await db.uygula('delete from content_sync');
      final ham = await db.jsonSorgu(dbDurumSql(depo)) as Map;
      final p = planla(depo, dbProjeksiyonunuDuzenle(ham.cast<String, Object?>()));
      expect(p.yazilacak, isEmpty);
      expect(p.eslesen, unorderedEquals(ilk.plan.yazilacak));
    });

    test('sil secenegi', () async {
      final db = await testDb('icerik_yayin_sil');
      await yayinla(db, gercek);
      final kok = gercekIcerikKopyasi(gercekKok);
      File('$kok/content/isiklar/motor-ariza.yaml').deleteSync();
      final depo = yukle(kok).depo;
      final s1 = await yayinla(db, depo);
      expect(s1.plan.silinecek, ['isik/motor-ariza']);
      expect(await db.jsonSorgu("select count(*) from warning_light where iso_code = 'motor-ariza'"), 1);
      expect(await db.jsonSorgu('select get_content_release()'), 1);
      final s2 = await yayinla(db, depo, sil: true);
      expect(s2.plan.silinecek, ['isik/motor-ariza']);
      expect(await db.jsonSorgu("select count(*) from warning_light where iso_code = 'motor-ariza'"), 0);
      expect(await db.jsonSorgu("select count(*) from content_sync where anahtar = 'motor-ariza'"), 0);
      expect(await db.jsonSorgu('select get_content_release()'), 2);
    });

    test('hata olursa hicbir sey yazilmaz', () async {
      final db = await testDb('icerik_yayin_hata');
      await yayinla(db, gercek);
      final kok = gercekIcerikKopyasi(gercekKok);
      degistir(kok, _rehber, '    uyari: "Fazla yağ', '    medya: yok/olan.svg\n    uyari: "Fazla yağ');
      degistir(kok, 'content/isiklar/motor-ariza.yaml', 'bir arıza kaydetti.', 'bir arıza kaydetmiş.');
      onayla(kok, ['motor-yagi-seviye-kontrolu', 'motor-ariza'], tarih: '2026-12-10');
      await expectLater(
        yayinla(db, yukle(kok).depo),
        throwsA(isA<HedefHatasi>().having((e) => e.mesaj, 'mesaj', contains('medya bulunamadı'))),
      );
      expect(
        await db.jsonSorgu("select to_jsonb(meaning) from warning_light where iso_code = 'motor-ariza'"),
        'Motor yönetim sistemi bir arıza kaydetti.',
      );
      expect(await db.jsonSorgu('select get_content_release()'), 1);
      expect(await db.jsonSorgu("select version from guide where slug = 'motor-yagi-seviye-kontrolu'"), 1);
    });

    test('buyuk arac agaci marka partileri halinde ayri islemlerle yazilir', () async {
      final tek = await testDb('icerik_yayin_tek', seed: false);
      final parcali = await testDb('icerik_yayin_parti', seed: false);
      final a = await yayinla(tek, gercek);
      final b = await yayinla(parcali, gercek, partiSiniri: 1);
      expect('begin;'.allMatches(a.sql).length, 1);
      // Sınır 1 bayt: motor aileleri, her marka ve son işlem ayrı partide.
      final partiler = 'begin;'.allMatches(b.sql).length;
      expect(partiler, gercek.araclar.markalar.where((m) => m.yayinda).length + 2);
      const ozet =
          "select jsonb_build_object('release', get_content_release(), 'motor', (select count(*) from engine), "
          "'spec', (select count(*) from spec), 'sync', (select count(*) from content_sync), "
          "'katalog', md5(get_catalog()::text))";
      expect(await parcali.jsonSorgu(ozet), await tek.jsonSorgu(ozet));
      expect(await parcali.jsonSorgu('select get_content_release()'), 1);
    });

    test('partili yayinda sonradan release degisirse surum artmaz', () async {
      final db = await testDb('icerik_yayin_parti_yaris', seed: false);
      var n = 0;
      final araya = _ArayaGiren(db, () async {
        if (++n == 2) await db.uygula("insert into content_release (note) values ('başka yayın');");
      });
      await expectLater(
        yayinla(araya, gercek, partiSiniri: 1),
        throwsA(
          isA<HedefHatasi>().having((e) => e.mesaj, 'mesaj', contains('yayın sırasında içerik değişti')),
        ),
      );
      expect(await db.jsonSorgu('select get_content_release()'), 1);
      expect(await db.jsonSorgu('select count(*) from content_sync'), 0);
    });

    test('kuru calistirma veritabanini degistirmez', () async {
      final db = await testDb('icerik_yayin_kuru', seed: false);
      final s = await yayinla(db, gercek, kuru: true);
      expect(s.sql.trim(), startsWith('begin;'));
      expect(s.sql.trim(), endsWith('commit;'));
      expect(s.dogrulama, isNull);
      expect(await db.jsonSorgu('select get_content_release()'), 0);
      expect(await db.jsonSorgu('select count(*) from content_sync'), 0);
    });

    test('yayin sirasinda release degistiyse durur', () async {
      final db = await testDb('icerik_yayin_yaris', seed: false);
      final durum = dbProjeksiyonunuDuzenle(await db.jsonSorgu(dbDurumSql(gercek)) as Map<String, Object?>);
      final plan = planla(gercek, durum);
      await db.uygula("insert into content_release (note) values ('başka yayın');");
      await expectLater(
        db.uygula(yayinSql(gercek, plan)),
        throwsA(
          isA<HedefHatasi>().having((e) => e.mesaj, 'mesaj', contains('yayın sırasında içerik değişti')),
        ),
      );
      expect(await db.jsonSorgu('select count(*) from guide'), 0);
    });

    test('onaysiz hale gelen bagli rehber diger yayinlari durdurmaz', () async {
      final db = await testDb('icerik_yayin_bagli');
      await yayinla(db, gercek);
      final kok = gercekIcerikKopyasi(gercekKok);
      degistir(kok, _rehber, 'tekrar çıkarın.', 'yeniden çıkarın.');
      degistir(kok, 'content/isiklar/motor-ariza.yaml', 'bir arıza kaydetti.', 'bir arıza kaydetmiş.');
      onayla(kok, ['motor-ariza'], tarih: '2026-12-10');
      final s = await yayinla(db, yukle(kok).depo);
      expect(s.plan.yazilacak, ['isik/motor-ariza']);
      expect(s.plan.onayBekleyen, contains('rehber/motor-yagi-seviye-kontrolu'));
    });

    test('hic yayinlanmamis onaysiz rehbere bag yayini durdurur', () async {
      final db = await testDb('icerik_yayin_bagli_yeni', seed: false);
      final kok = gercekIcerikKopyasi(gercekKok);
      degistir(kok, _rehber, 'tekrar çıkarın.', 'yeniden çıkarın.');
      await expectLater(
        yayinla(db, yukle(kok).depo),
        throwsA(isA<HedefHatasi>().having((e) => e.mesaj, 'mesaj', contains('onaysız rehbere'))),
      );
      expect(await db.jsonSorgu('select count(*) from symptom'), 0);
    });

    test('dogrulama her motor ailesinden bir motora bakar', () async {
      // Bütün motorların paketini üretmek küçük canlı sunucuda dakikalar sürer ve veritabanını kilitler.
      final db = await testDb('icerik_yayin_ornekleme', seed: false);
      final ilk = ((await yayinla(db, gercek)).dogrulama!['motorlar'] as Map).keys.toSet();
      await db.uygula(
        'insert into engine (generation_id, engine_family_id, slug, display_name, transmission) '
        "select generation_id, engine_family_id, slug || '-ikinci', display_name || ' ikinci', transmission "
        'from engine;',
      );
      final d = await db.jsonSorgu(dogrulamaSql) as Map;
      final aileler = await db.jsonSorgu('select count(distinct engine_family_id) from engine');
      expect((d['motorlar'] as Map).keys.toSet(), ilk);
      expect(ilk, hasLength(aileler as int));
    });

    test('dogrulama okunamazsa yayin uygulandi diye raporlanir', () async {
      final db = await testDb('icerik_yayin_dogrulama', seed: false);
      final s = await yayinla(db, gercek, dogrulama: 'select 1/0');
      expect(s.dogrulama, isNull);
      expect(s.dogrulamaHatasi, contains('division by zero'));
      expect(await db.jsonSorgu('select get_content_release()'), 1);
    });

    test('canlida olan motor yayinda false olunca raporlanir', () async {
      final db = await testDb('icerik_yayin_gizli');
      await yayinla(db, gercek);
      final kok = gercekIcerikKopyasi(gercekKok);
      degistir(
        kok,
        'content/araclar.yaml',
        '                sanziman: manuel\n',
        '                sanziman: manuel\n                yayinda: false\n',
      );
      final s = await yayinla(db, yukle(kok).depo, kuru: true);
      expect(s.plan.aracGizli, ['motor:$_motor']);
    });

    test('bagli rehber silinirken canli akis kopmaz', () async {
      final db = await testDb('icerik_yayin_sil_bag');
      await yayinla(db, gercek);
      final kok = gercekIcerikKopyasi(gercekKok);
      degistir(kok, 'content/belirtiler/yag-uyari-isigi-yandi.yaml', 'durum: onaylandi', 'durum: taslak');
      File('$kok/$_rehber').deleteSync();
      await expectLater(
        yayinla(db, yukle(kok).depo, sil: true),
        throwsA(isA<HedefHatasi>().having((e) => e.mesaj, 'mesaj', contains('yag-uyari-isigi-yandi'))),
      );
      expect(await db.jsonSorgu("select count(*) from guide where slug = 'motor-yagi-seviye-kontrolu'"), 1);
    });
  });
}

/// Her `uygula` çağrısından önce [once]'ı çalıştıran hedef (yarış durumunu taklit eder).
class _ArayaGiren implements Hedef {
  _ArayaGiren(this.ic, this.once);
  final Hedef ic;
  final Future<void> Function() once;
  @override
  String get ad => ic.ad;
  @override
  Future<Object?> jsonSorgu(String sql) => ic.jsonSorgu(sql);
  @override
  Future<void> uygula(String sql) async {
    await once();
    await ic.uygula(sql);
  }
}

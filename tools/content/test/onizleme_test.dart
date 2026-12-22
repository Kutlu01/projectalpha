import 'package:icerik/src/kok.dart';
import 'package:icerik/src/kontrol.dart';
import 'package:icerik/src/model.dart';
import 'package:icerik/src/onizleme.dart';
import 'package:icerik/src/yukle.dart';
import 'package:test/test.dart';

import 'yardimci/repo.dart';

void main() {
  final r = yukle(seedKoku());
  final depo = r.depo;
  final bulgular = [...r.bulgular, ...kontrolEt(depo)];

  test('kapsam etiketleri', () {
    final a = depo.araclar;
    expect(kapsamEtiketi(Kapsam(KapsamTuru.hepsi, null, 0), a), 'Tüm araçlar');
    expect(kapsamEtiketi(Kapsam(KapsamTuru.marka, 'renault', 0), a), 'Renault (tüm modeller)');
    expect(kapsamEtiketi(Kapsam(KapsamTuru.model, 'renault/clio', 0), a), 'Renault Clio (tüm nesiller)');
    expect(kapsamEtiketi(Kapsam(KapsamTuru.nesil, 'renault/clio/clio-5', 0), a), 'Renault Clio 5');
    expect(
      kapsamEtiketi(Kapsam(KapsamTuru.motorAilesi, 'K9K', 0), a),
      '1.5 dCi (K9K) motorlu araçlar: Renault Clio 5 · 1.5 dCi 100 hp',
    );
    expect(
      kapsamEtiketi(Kapsam(KapsamTuru.motor, 'renault-clio-5-15dci-100', 0), a),
      'Renault Clio 5 · 1.5 dCi 100 hp (K9K)',
    );
  });

  test('varsayilan secim onaysizlardir', () {
    final h = onizlemeHtml(depo, bulgular);
    expect(h, contains('Motor yağı değişimi'));
    expect(h, isNot(contains('Motor yağı seviye kontrolü')));
    final hepsi = onizlemeHtml(depo, bulgular, hepsi: true);
    expect(hepsi, contains('Motor yağı değişimi'));
    expect(hepsi, contains('Motor yağı seviye kontrolü'));
    expect(hepsi, contains('Yağ basıncı uyarısı'));
  });

  test('secili anahtarlar', () {
    final h = onizlemeHtml(depo, bulgular, secili: {'yag-basinci'});
    expect(h, contains('Yağ basıncı uyarısı'));
    expect(h, isNot(contains('Motor arıza lambası')));
    expect(h, isNot(contains('Motor yağı değişimi')));
  });

  test('html kacislanir', () {
    final kok = geciciRepo({
      'content/rehberler/ornek-rehber.yaml': ornekOku('rehberler/ornek-rehber.yaml')
          .replaceFirst('baslik: Örnek rehber', 'baslik: "<script>x</script> & y"'),
    });
    final d = yukle(kok).depo;
    final h = onizlemeHtml(d, kontrolEt(d));
    expect(h, contains('&lt;script&gt;x&lt;/script&gt; &amp; y'));
    expect(h, isNot(contains('<script')));
  });

  test('kalin yazi', () {
    final h = onizlemeHtml(depo, bulgular, hepsi: true);
    expect(h, contains('<strong>düz bir zemine</strong>'));
    expect(h, isNot(contains('**')));
  });

  test('bulgu ve inceleme notu basta', () {
    final h = onizlemeHtml(depo, bulgular);
    final bolum = h.substring(h.indexOf('Motor yağı değişimi'));
    expect(bolum, contains('rehberin adımı yok'));
    expect(bolum, contains('Adımlar henüz yazılmadı.'));
    expect(h, contains('Taslak'));
  });

  test('bulgular adim kartlarindan once gelir', () {
    final kok = geciciRepo();
    final d = yukle(kok).depo;
    final metin = onizlemeHtml(d, [...kontrolEt(d)]);
    expect(metin.indexOf('Örnek rehber'), lessThan(metin.indexOf('Hazırlık')));
  });

  test('agac tum dallari acik', () {
    final h = onizlemeHtml(depo, bulgular, hepsi: true);
    expect(h, contains('Evet'));
    expect(h, contains('Hayır, kısa süre yanıp söndü'));
    expect('Ustaya git'.allMatches(h).length, 1);
    expect(h, contains('Işık ne zaman yandı?'));
  });

  test('uygulandigi araclar gorunur', () {
    final h = onizlemeHtml(depo, bulgular, hepsi: true);
    expect(h, contains('1.5 dCi (K9K) motorlu araçlar: Renault Clio 5 · 1.5 dCi 100 hp'));
  });

  test('uzun arac listesi sayiyla ozetlenir', () {
    final gercek = yukle(repoKoku()).depo;
    final aile = kapsamEtiketi(Kapsam(KapsamTuru.motorAilesi, 'K9K', 0), gercek.araclar);
    expect(aile, matches(r'^1\.5 dCi.*\(K9K\) motorlu araçlar: \d+ motor$'));

    final r = gercek.rehberler.firstWhere((x) => x.uygulanir.length > 6);
    final h = onizlemeHtml(gercek, const [], secili: {r.slug});
    expect(h, contains('<details><summary>${r.uygulanir.length} motor grubu</summary>'));
  });

  test('uzun baglantilar telefonda tasmaz', () {
    expect(onizlemeHtml(depo, bulgular), contains('overflow-wrap:anywhere'));
  });

  test('yeniden onay gerekiyor rozeti', () {
    final kok = gercekIcerikKopyasi(seedKoku());
    degistir(kok, 'content/isiklar/motor-ariza.yaml', 'bir arıza kaydetti.', 'bir arıza kaydetmiş.');
    final d = yukle(kok).depo;
    final h = onizlemeHtml(d, kontrolEt(d));
    expect(h, contains('Yeniden onay gerekiyor'));
    expect(h, contains('Motor arıza lambası'));
  });
}

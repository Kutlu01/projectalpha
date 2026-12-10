import 'dart:io';

import 'package:icerik/src/kontrol.dart';
import 'package:icerik/src/onayla.dart';
import 'package:icerik/src/ozet.dart';
import 'package:icerik/src/yukle.dart';
import 'package:test/test.dart';

import 'yardimci/repo.dart';

void main() {
  test('onayla yorumlari korur', () {
    final yorumlu = '# Başlık yorumu\n${ornekOku('rehberler/ornek-rehber.yaml')}'.replaceFirst(
      'zorluk: 1',
      'zorluk: 1 # risksiz',
    );
    final kok = geciciRepo({'content/rehberler/ornek-rehber.yaml': yorumlu});
    final yollar = onayla(kok, ['ornek-rehber'], tarih: '2026-12-10', not: 'ilk onay');
    expect(yollar, ['content/rehberler/ornek-rehber.yaml']);
    final yeni = File('$kok/content/rehberler/ornek-rehber.yaml').readAsStringSync();
    expect(yeni, contains('# Başlık yorumu'));
    expect(yeni, contains('zorluk: 1 # risksiz'));
    expect(yeni, contains('durum: onaylandi'));
    expect(yeni, isNot(contains('\r')));
    final r = yukle(kok);
    final rehber = r.depo.rehberler.single;
    expect(rehber.onay!.tarih, '2026-12-10');
    expect(rehber.onay!.not, 'ilk onay');
    expect(rehber.onay!.ozetHash, icerikOzeti(rehber.dugum));
    expect(rehber.onayli, isTrue);
  });

  test('isik koduyla onaylanir', () {
    final kok = geciciRepo();
    onayla(kok, ['ornek-isik'], tarih: '2026-12-10');
    expect(yukle(kok).depo.isiklar.single.onayli, isTrue);
  });

  test('bozulan onay yeniden onaylanir', () {
    final kok = geciciRepo();
    onayla(kok, ['ornek-rehber'], tarih: '2026-12-09');
    final f = File('$kok/content/rehberler/ornek-rehber.yaml');
    f.writeAsStringSync(f.readAsStringSync().replaceFirst('Çubuğu çıkarın.', 'Çubuğu yavaşça çıkarın.'));
    expect(yukle(kok).depo.rehberler.single.onayli, isFalse);
    onayla(kok, ['ornek-rehber'], tarih: '2026-12-10');
    final r = yukle(kok);
    expect(r.depo.rehberler.single.onayli, isTrue);
    expect(r.depo.rehberler.single.onay!.tarih, '2026-12-10');
  });

  test('hatali oge onaylanmaz', () {
    final s = ornekOku('rehberler/ornek-rehber.yaml');
    final adimsiz = s.substring(0, s.indexOf('adimlar:'));
    final kok = geciciRepo({'content/rehberler/ornek-rehber.yaml': adimsiz});
    final once = File('$kok/content/rehberler/ornek-rehber.yaml').readAsBytesSync();
    expect(
      () => onayla(kok, ['ornek-rehber'], tarih: '2026-12-10'),
      throwsA(
        isA<StateError>().having((e) => e.message, 'mesaj', contains('önce kontrol hatalarını düzeltin')),
      ),
    );
    expect(File('$kok/content/rehberler/ornek-rehber.yaml').readAsBytesSync(), once);
  });

  test('bagli rehber onaysizsa belirti tek basina onaylanmaz, birlikte onaylanir', () {
    final kok = geciciRepo();
    expect(
      () => onayla(kok, ['ornek-belirti'], tarih: '2026-12-10'),
      throwsA(isA<StateError>().having((e) => e.message, 'mesaj', contains('ornek-rehber'))),
    );
    onayla(kok, ['ornek-belirti', 'ornek-rehber'], tarih: '2026-12-10');
    final r = yukle(kok);
    expect(kontrolEt(r.depo), isEmpty);
    expect(r.depo.belirtiler.single.onayli, isTrue);
  });

  test('onayli belirti, birlikte onaylanan yeni rehbere baglanabilir', () {
    final kok = geciciRepo();
    onayla(kok, ['ornek-belirti', 'ornek-rehber'], tarih: '2026-12-10');
    degistir(kok, 'content/rehberler/ornek-rehber.yaml', 'durum: onaylandi', 'durum: taslak');
    degistir(
      kok,
      'content/belirtiler/ornek-belirti.yaml',
      'Hemen durun.',
      'Hemen durun ve ustaya haber verin.',
    );
    expect(
      () => onayla(kok, ['ornek-belirti'], tarih: '2026-12-10'),
      throwsA(isA<StateError>().having((e) => e.message, 'mesaj', contains('ornek-rehber'))),
    );
    onayla(kok, ['ornek-belirti', 'ornek-rehber'], tarih: '2026-12-10');
    final r = yukle(kok);
    expect(kontrolEt(r.depo), isEmpty);
    expect(r.depo.belirtiler.single.onayli, isTrue);
  });

  test('bilinmeyen anahtar', () {
    final kok = geciciRepo();
    expect(() => onayla(kok, ['yok'], tarih: '2026-12-10'), throwsArgumentError);
  });

  test('biri bilinmiyorsa hicbiri yazilmaz', () {
    final kok = geciciRepo();
    expect(() => onayla(kok, ['ornek-isik', 'yok'], tarih: '2026-12-10'), throwsArgumentError);
    expect(yukle(kok).depo.isiklar.single.durum.name, 'taslak');
  });
}

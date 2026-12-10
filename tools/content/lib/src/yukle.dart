import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

import 'bulgu.dart';
import 'model.dart';

const _yamlHatalari = {
  'Duplicate mapping key.': 'aynı alan iki kez yazılmış',
  'Tab characters are not allowed as indentation.': 'girintide sekme (Tab) kullanılamaz; boşluk kullanın',
  'Expected a key while parsing a block mapping.': 'beklenmeyen girinti; alan adı bekleniyordu',
  'Mapping values are not allowed here.': 'bu satırda ":" kullanılamaz; metni tırnak içine alın',
  "Expected ':'.": '":" bekleniyordu',
  'Unexpected end of file.': 'dosya beklenmedik şekilde bitti (kapanmamış tırnak ya da parantez?)',
  'Expected a space but found a tab.': 'boşluk yerine sekme (Tab) bulundu',
};

/// Sık YAML ayrıştırıcı mesajlarının Türkçesi; bilinmeyen mesaj olduğu gibi kalır.
String yamlHatasiTurkce(String m) {
  for (final e in _yamlHatalari.entries) {
    if (m.startsWith(e.key)) return e.value;
  }
  return m;
}

const _ortakAlanlar = {'durum', 'onay', 'kaynaklar', 'inceleme_notu'};

/// `<repoKoku>/content` altındaki bütün içerik dosyalarını okur. Şema hatası olan öğe depoya
/// eklenmez; hatası [bulgular]'a yazılır, diğer dosyalar okunmaya devam eder.
({IcerikDeposu depo, List<Bulgu> bulgular}) yukle(String repoKoku) {
  final bulgular = <Bulgu>[];
  final icerik = '$repoKoku/content';

  Araclar araclar = Araclar(const [], const []);
  final aracDosya = File('$icerik/araclar.yaml');
  if (aracDosya.existsSync()) {
    final o = _Okuyucu('content/araclar.yaml', bulgular);
    final kok = o.oku(aracDosya);
    if (kok != null) araclar = _araclar(o, kok);
  }

  final aletler = <Alet>[];
  final aletDosya = File('$icerik/aletler.yaml');
  if (aletDosya.existsSync()) {
    final o = _Okuyucu('content/aletler.yaml', bulgular);
    final kok = o.oku(aletDosya);
    if (kok != null) {
      o.alanlar(kok, {'aletler'});
      for (final n in o.esleListesi(kok, 'aletler')) {
        final once = o.hataSayisi;
        o.alanlar(n, {'ad', 'simge'});
        final ad = o.metin(n, 'ad');
        final simge = o.metin(n, 'simge', zorunlu: false);
        if (o.hataSayisi == once) aletler.add(Alet(ad!, simge, o.satir(n)));
      }
    }
  }

  List<T> klasor<T>(String ad, T? Function(_Okuyucu, YamlMap, String) cozumle) {
    final d = Directory('$icerik/$ad');
    if (!d.existsSync()) return [];
    final dosyalar = d.listSync().whereType<File>().where((f) => f.path.endsWith('.yaml')).toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final sonuc = <T>[];
    for (final f in dosyalar) {
      final dosyaAdi = f.uri.pathSegments.last;
      final o = _Okuyucu('content/$ad/$dosyaAdi', bulgular);
      final kok = o.oku(f);
      if (kok == null) continue;
      final oge = cozumle(o, kok, dosyaAdi.substring(0, dosyaAdi.length - 5));
      if (oge != null && o.hataSayisi == 0) sonuc.add(oge);
    }
    return sonuc;
  }

  final rehberler = klasor('rehberler', _rehber);
  final isiklar = klasor('isiklar', _isik);
  final belirtiler = klasor('belirtiler', _belirti);
  return (depo: IcerikDeposu(repoKoku, araclar, aletler, rehberler, isiklar, belirtiler), bulgular: bulgular);
}

class _Okuyucu {
  _Okuyucu(this.dosya, this.bulgular);
  final String dosya;
  final List<Bulgu> bulgular;
  int hataSayisi = 0;

  void hata(int? satir, String mesaj) {
    bulgular.add(Bulgu(Seviye.hata, dosya, satir, mesaj));
    hataSayisi++;
  }

  int satir(YamlNode n) => n.span.start.line + 1;

  YamlMap? oku(File f) {
    String metin;
    try {
      metin = utf8.decode(f.readAsBytesSync());
    } on FormatException {
      hata(null, 'dosya UTF-8 değil');
      return null;
    }
    if (metin.startsWith('﻿')) metin = metin.substring(1);
    YamlNode kok;
    try {
      kok = loadYamlNode(metin, sourceUrl: Uri.parse(dosya));
    } on YamlException catch (e) {
      hata(e.span == null ? null : e.span!.start.line + 1, 'YAML okunamadı: ${yamlHatasiTurkce(e.message)}');
      return null;
    }
    if (kok is YamlScalar && kok.value == null) {
      hata(1, 'dosya boş');
      return null;
    }
    if (kok is! YamlMap) {
      hata(satir(kok), 'dosya "alan: değer" satırlarından oluşmalı');
      return null;
    }
    return kok;
  }

  void alanlar(YamlMap m, Set<String> izinli) {
    for (final k in m.nodes.keys) {
      final ad = (k as YamlNode).value;
      if (!izinli.contains(ad)) hata(satir(k), 'bilinmeyen alan: $ad');
    }
  }

  YamlNode? _deger(YamlMap m, String alan) {
    final n = m.nodes[alan];
    if (n == null || (n is YamlScalar && n.value == null)) return null;
    return n;
  }

  int alanSatiri(YamlMap m, String alan) {
    final n = m.nodes[alan];
    return n == null ? satir(m) : satir(n);
  }

  String? metin(YamlMap m, String alan, {bool zorunlu = true}) {
    final n = _deger(m, alan);
    if (n == null) {
      if (zorunlu) hata(satir(m), 'zorunlu alan eksik: $alan');
      return null;
    }
    final v = n.value;
    if (v is String) {
      if (v.trim().isEmpty && zorunlu) {
        hata(satir(n), 'zorunlu alan boş: $alan');
        return null;
      }
      return v;
    }
    // Tırnaksız sayı: yazıldığı gibi alınır ("4.50" → "4.50", "012" → "012").
    if (v is num) return n.span.text;
    hata(satir(n), '$alan metin olmalı');
    return null;
  }

  String? secim(YamlMap m, String alan, Set<String> izinli, String aciklama, {bool zorunlu = true}) {
    final v = metin(m, alan, zorunlu: zorunlu);
    if (v == null) return null;
    if (!izinli.contains(v)) {
      hata(alanSatiri(m, alan), '$alan $aciklama olmalı');
      return null;
    }
    return v;
  }

  int? tamsayi(YamlMap m, String alan, {bool zorunlu = true, int? enAz, int? enCok, String? aciklama}) {
    final n = _deger(m, alan);
    if (n == null) {
      if (zorunlu) hata(satir(m), 'zorunlu alan eksik: $alan');
      return null;
    }
    final v = n.value;
    if (v is! int || (enAz != null && v < enAz) || (enCok != null && v > enCok)) {
      hata(satir(n), '$alan ${aciklama ?? 'tam sayı olmalı'}');
      return null;
    }
    return v;
  }

  bool? mantik(YamlMap m, String alan, {bool zorunlu = true}) {
    final n = _deger(m, alan);
    if (n == null) {
      if (zorunlu) hata(satir(m), 'zorunlu alan eksik: $alan');
      return null;
    }
    if (n.value is! bool) {
      hata(satir(n), '$alan true ya da false olmalı');
      return null;
    }
    return n.value as bool;
  }

  YamlList? liste(YamlMap m, String alan, {bool zorunlu = false}) {
    final n = _deger(m, alan);
    if (n == null) {
      if (zorunlu) hata(satir(m), 'zorunlu alan eksik: $alan');
      return null;
    }
    if (n is! YamlList) {
      hata(satir(n), '$alan bir liste olmalı (her öğe "- " ile başlar)');
      return null;
    }
    return n;
  }

  /// Her öğesi eşlem olan liste; eşlem olmayan öğeler hata verip atlanır.
  List<YamlMap> esleListesi(YamlMap m, String alan, {bool zorunlu = false}) {
    final l = liste(m, alan, zorunlu: zorunlu);
    if (l == null) return const [];
    final sonuc = <YamlMap>[];
    for (final n in l.nodes) {
      if (n is YamlMap) {
        sonuc.add(n);
      } else {
        hata(satir(n), '$alan öğeleri "alan: değer" biçiminde olmalı');
      }
    }
    return sonuc;
  }

  List<String> metinListesi(YamlMap m, String alan) {
    final l = liste(m, alan);
    if (l == null) return const [];
    final sonuc = <String>[];
    for (final n in l.nodes) {
      if (n.value is String) {
        sonuc.add(n.value as String);
      } else if (n.value is num) {
        sonuc.add(n.span.text);
      } else {
        hata(satir(n), '$alan öğeleri metin olmalı');
      }
    }
    return sonuc;
  }

  void dosyaAdi(YamlMap m, String alan, String beklenen, String? deger) {
    if (deger != null && deger != beklenen) {
      hata(alanSatiri(m, alan), 'dosya adı $alan ile aynı olmalı: $beklenen.yaml ≠ $deger');
    }
  }

  ({Durum durum, Onay? onay, List<String> kaynaklar, String? incelemeNotu})? ortak(YamlMap m) {
    final d = secim(m, 'durum', {'taslak', 'onaylandi'}, 'taslak ya da onaylandi');
    Onay? onay;
    final on = _deger(m, 'onay');
    if (on != null) {
      if (on is! YamlMap) {
        hata(satir(on), 'onay "tarih, not, ozet_hash" alanlarından oluşmalı');
      } else {
        alanlar(on, {'tarih', 'not', 'ozet_hash'});
        final tarih = metin(on, 'tarih');
        if (tarih != null) {
          onay = Onay(tarih, metin(on, 'not', zorunlu: false), metin(on, 'ozet_hash', zorunlu: false));
        }
      }
    }
    final kaynaklar = metinListesi(m, 'kaynaklar');
    final not = metin(m, 'inceleme_notu', zorunlu: false);
    if (d == null) return null;
    return (durum: Durum.values.byName(d), onay: onay, kaynaklar: kaynaklar, incelemeNotu: not);
  }

  Kapsam? kapsam(YamlMap m, {bool hepsiOlur = true}) {
    final anahtarlar = m.nodes.keys.map((k) => (k as YamlNode).value).toList();
    final adaylar = anahtarlar.where((k) => KapsamTuru.values.any((t) => t.dosyaAdi == k)).toList();
    if (adaylar.length != 1) {
      hata(
        satir(m),
        'bilinmeyen kapsam: her öğede marka, model, nesil, motor_ailesi, motor'
        '${hepsiOlur ? ' ya da hepsi' : ''} anahtarlarından tam biri olmalı',
      );
      return null;
    }
    final tur = KapsamTuru.values.firstWhere((t) => t.dosyaAdi == adaylar.single);
    final n = m.nodes[tur.dosyaAdi]!;
    if (tur == KapsamTuru.hepsi) {
      if (n.value != true) {
        hata(satir(n), 'hepsi kapsamı "hepsi: true" olarak yazılır');
        return null;
      }
      return Kapsam(tur, null, satir(n));
    }
    final ref = metin(m, tur.dosyaAdi);
    if (ref == null) return null;
    final parca = switch (tur) {
      KapsamTuru.model => 2,
      KapsamTuru.nesil => 3,
      _ => 1,
    };
    if (ref.split('/').length != parca || ref.split('/').any((p) => p.isEmpty)) {
      final bicim = switch (tur) {
        KapsamTuru.model => 'marka/model',
        KapsamTuru.nesil => 'marka/model/nesil',
        _ => 'tek bir slug ya da kod',
      };
      hata(satir(n), '${tur.dosyaAdi} kapsamı $bicim biçiminde olmalı');
      return null;
    }
    return Kapsam(tur, ref, satir(n));
  }
}

Rehber? _rehber(_Okuyucu o, YamlMap m, String dosyaAdi) {
  o.alanlar(m, {
    ..._ortakAlanlar,
    'slug',
    'kategori',
    'baslik',
    'ozet',
    'zorluk',
    'sure_dk',
    'kendin_yap',
    'guvenlik',
    'uygulanir',
    'aletler',
    'parcalar',
    'adimlar',
  });
  final slug = o.metin(m, 'slug');
  o.dosyaAdi(m, 'slug', dosyaAdi, slug);
  final ortak = o.ortak(m);
  final kategori = o.metin(m, 'kategori');
  final baslik = o.metin(m, 'baslik');
  final ozet = o.metin(m, 'ozet');
  final zorluk = o.tamsayi(m, 'zorluk', enAz: 1, enCok: 3, aciklama: '1, 2 ya da 3 olmalı');
  final sure = o.tamsayi(m, 'sure_dk', enAz: 1, aciklama: '0\'dan büyük bir tam sayı olmalı');
  final kendin = o.mantik(m, 'kendin_yap');
  final guvenlik = o.metin(m, 'guvenlik', zorunlu: false);
  final uygulanir = <Kapsam>[];
  for (final n in o.esleListesi(m, 'uygulanir')) {
    final k = o.kapsam(n);
    if (k != null) uygulanir.add(k);
  }
  final aletler = <AletRef>[];
  for (final n in o.liste(m, 'aletler')?.nodes ?? const <YamlNode>[]) {
    if (n is YamlMap) {
      o.alanlar(n, {'ad', 'not'});
      final ad = o.metin(n, 'ad');
      if (ad != null) aletler.add(AletRef(ad, o.metin(n, 'not', zorunlu: false), o.satir(n)));
    } else if (n.value is String) {
      aletler.add(AletRef(n.value as String, null, o.satir(n)));
    } else {
      o.hata(o.satir(n), 'aletler öğesi bir ad ya da "ad, not" olmalı');
    }
  }
  final parcalar = <Parca>[];
  for (final n in o.esleListesi(m, 'parcalar')) {
    o.alanlar(n, {'tur', 'ozellik', 'miktar'});
    final tur = o.metin(n, 'tur');
    if (tur != null) {
      parcalar.add(Parca(tur, o.metin(n, 'ozellik', zorunlu: false), o.metin(n, 'miktar', zorunlu: false)));
    }
  }
  final adimlar = <Adim>[];
  for (final n in o.esleListesi(m, 'adimlar')) {
    o.alanlar(n, {'baslik', 'metin', 'uyari', 'medya'});
    final b = o.metin(n, 'baslik');
    final t = o.metin(n, 'metin');
    if (b != null && t != null) {
      adimlar.add(
        Adim(b, t, o.metin(n, 'uyari', zorunlu: false), o.metin(n, 'medya', zorunlu: false), o.satir(n)),
      );
    }
  }
  if (o.hataSayisi > 0) return null;
  return Rehber(
    dosya: o.dosya,
    dugum: m,
    slug: slug!,
    durum: ortak!.durum,
    onay: ortak.onay,
    kaynaklar: ortak.kaynaklar,
    incelemeNotu: ortak.incelemeNotu,
    kategori: kategori!,
    baslik: baslik!,
    ozet: ozet!,
    zorluk: zorluk!,
    sureDk: sure!,
    kendinYap: kendin!,
    guvenlik: guvenlik,
    uygulanir: uygulanir,
    aletler: aletler,
    parcalar: parcalar,
    adimlar: adimlar,
  );
}

Isik? _isik(_Okuyucu o, YamlMap m, String dosyaAdi) {
  o.alanlar(m, {
    ..._ortakAlanlar,
    'kod',
    'ad',
    'renk',
    'onem',
    'anlami',
    'ne_yapmali',
    'surulebilir',
    'medya',
    'notlar',
  });
  final kod = o.metin(m, 'kod');
  o.dosyaAdi(m, 'kod', dosyaAdi, kod);
  final ortak = o.ortak(m);
  final ad = o.metin(m, 'ad');
  final renk = o.secim(m, 'renk', {'kirmizi', 'sari', 'yesil', 'mavi'}, 'kirmizi, sari, yesil ya da mavi');
  final onem = o.tamsayi(m, 'onem', enAz: 1, enCok: 3, aciklama: '1, 2 ya da 3 olmalı');
  final anlami = o.metin(m, 'anlami');
  final ne = o.metin(m, 'ne_yapmali');
  final surulebilir = o.mantik(m, 'surulebilir');
  final medya = o.metin(m, 'medya', zorunlu: false);
  final notlar = <IsikNotu>[];
  for (final n in o.esleListesi(m, 'notlar')) {
    o.alanlar(n, {'metin', for (final t in KapsamTuru.values) t.dosyaAdi});
    final metin = o.metin(n, 'metin');
    final k = o.kapsam(n);
    if (k != null && metin != null) notlar.add(IsikNotu(k, metin));
  }
  if (o.hataSayisi > 0) return null;
  return Isik(
    dosya: o.dosya,
    dugum: m,
    kod: kod!,
    durum: ortak!.durum,
    onay: ortak.onay,
    kaynaklar: ortak.kaynaklar,
    incelemeNotu: ortak.incelemeNotu,
    ad: ad!,
    renk: renk!,
    onem: onem!,
    anlami: anlami!,
    neYapmali: ne!,
    surulebilir: surulebilir!,
    medya: medya,
    notlar: notlar,
  );
}

Dugum? _dugum(_Okuyucu o, YamlMap m) {
  o.alanlar(m, {'etiket', 'soru', 'cevaplar', 'kontrol', 'rehber', 'ustaya_git'});
  final cevaplar = <Dugum>[];
  for (final c in o.esleListesi(m, 'cevaplar')) {
    final d = _dugum(o, c);
    if (d != null) cevaplar.add(d);
  }
  return Dugum(
    o.metin(m, 'etiket', zorunlu: false),
    o.metin(m, 'soru', zorunlu: false),
    cevaplar,
    o.metin(m, 'kontrol', zorunlu: false),
    o.metin(m, 'rehber', zorunlu: false),
    o.mantik(m, 'ustaya_git', zorunlu: false) ?? false,
    o.satir(m),
  );
}

Belirti? _belirti(_Okuyucu o, YamlMap m, String dosyaAdi) {
  o.alanlar(m, {..._ortakAlanlar, 'slug', 'baslik', 'kategori', 'akis', 'ustaya_soyle'});
  final slug = o.metin(m, 'slug');
  o.dosyaAdi(m, 'slug', dosyaAdi, slug);
  final ortak = o.ortak(m);
  final baslik = o.metin(m, 'baslik');
  final kategori = o.metin(m, 'kategori');
  Dugum? akis;
  final a = m.nodes['akis'];
  if (a == null || (a is YamlScalar && a.value == null)) {
    o.hata(o.satir(m), 'zorunlu alan eksik: akis');
  } else if (a is! YamlMap) {
    o.hata(o.satir(a), 'akis bir soru düğümü ("soru:" ve "cevaplar:") olmalı');
  } else {
    akis = _dugum(o, a);
  }
  final ustaya = <UstayaSoyle>[];
  for (final n in o.esleListesi(m, 'ustaya_soyle')) {
    o.alanlar(n, {'etiket', 'ipucu'});
    final e = o.metin(n, 'etiket');
    if (e != null) ustaya.add(UstayaSoyle(e, o.metin(n, 'ipucu', zorunlu: false)));
  }
  if (o.hataSayisi > 0) return null;
  return Belirti(
    dosya: o.dosya,
    dugum: m,
    slug: slug!,
    durum: ortak!.durum,
    onay: ortak.onay,
    kaynaklar: ortak.kaynaklar,
    incelemeNotu: ortak.incelemeNotu,
    baslik: baslik!,
    kategori: kategori!,
    akis: akis!,
    ustayaSoyle: ustaya,
  );
}

Araclar _araclar(_Okuyucu o, YamlMap m) {
  o.alanlar(m, {'motor_aileleri', 'markalar'});
  final aileler = <MotorAilesi>[];
  for (final n in o.esleListesi(m, 'motor_aileleri')) {
    final once = o.hataSayisi;
    o.alanlar(n, {'kod', 'ad', 'yakit'});
    final kod = o.metin(n, 'kod');
    final ad = o.metin(n, 'ad');
    final yakit = o.secim(n, 'yakit', {
      'benzin',
      'dizel',
      'hibrit',
      'elektrik',
      'lpg',
    }, 'benzin, dizel, hibrit, elektrik ya da lpg');
    if (o.hataSayisi == once) aileler.add(MotorAilesi(kod!, ad!, yakit!, o.satir(n)));
  }
  bool yayinda(YamlMap n) => o.mantik(n, 'yayinda', zorunlu: false) ?? true;
  int sira(YamlMap n) => o.tamsayi(n, 'sira', zorunlu: false) ?? 0;

  Motor? motor(YamlMap n) {
    final once = o.hataSayisi;
    o.alanlar(n, {'slug', 'ad', 'aile', 'guc_hp', 'sanziman', 'yayinda', 'degerler'});
    final degerler = <Deger>[];
    for (final d in o.esleListesi(n, 'degerler')) {
      o.alanlar(d, {'anahtar', 'deger', 'birim', 'kaynak'});
      final a = o.metin(d, 'anahtar');
      final v = o.metin(d, 'deger');
      if (a != null && v != null) {
        degerler.add(
          Deger(a, v, o.metin(d, 'birim', zorunlu: false), o.metin(d, 'kaynak', zorunlu: false), o.satir(d)),
        );
      }
    }
    final m = Motor(
      o.metin(n, 'slug') ?? '',
      o.metin(n, 'ad') ?? '',
      o.metin(n, 'aile') ?? '',
      o.tamsayi(n, 'guc_hp', zorunlu: false, enAz: 1, aciklama: 'pozitif bir tam sayı olmalı'),
      o.secim(
        n,
        'sanziman',
        {'manuel', 'otomatik', 'cvt', 'edc'},
        'manuel, otomatik, cvt ya da edc',
        zorunlu: false,
      ),
      yayinda(n),
      degerler,
      o.satir(n),
    );
    return o.hataSayisi == once ? m : null;
  }

  Nesil? nesil(YamlMap n) {
    final once = o.hataSayisi;
    o.alanlar(n, {'slug', 'ad', 'yil_baslangic', 'yil_bitis', 'govde', 'yayinda', 'motorlar'});
    final yeni = Nesil(
      o.metin(n, 'slug') ?? '',
      o.metin(n, 'ad') ?? '',
      o.tamsayi(n, 'yil_baslangic', enAz: 1950, enCok: 2100, aciklama: 'bir yıl olmalı') ?? 0,
      o.tamsayi(n, 'yil_bitis', zorunlu: false, enAz: 1950, enCok: 2100, aciklama: 'bir yıl olmalı'),
      o.metinListesi(n, 'govde'),
      yayinda(n),
      [for (final x in o.esleListesi(n, 'motorlar')) ?motor(x)],
      o.satir(n),
    );
    return o.hataSayisi == once ? yeni : null;
  }

  AracModeli? model(YamlMap n) {
    final once = o.hataSayisi;
    o.alanlar(n, {'slug', 'ad', 'sira', 'yayinda', 'nesiller'});
    final yeni = AracModeli(o.metin(n, 'slug') ?? '', o.metin(n, 'ad') ?? '', sira(n), yayinda(n), [
      for (final x in o.esleListesi(n, 'nesiller')) ?nesil(x),
    ], o.satir(n));
    return o.hataSayisi == once ? yeni : null;
  }

  final markalar = <Marka>[];
  for (final n in o.esleListesi(m, 'markalar')) {
    final once = o.hataSayisi;
    o.alanlar(n, {'slug', 'ad', 'sira', 'yayinda', 'modeller'});
    final yeni = Marka(o.metin(n, 'slug') ?? '', o.metin(n, 'ad') ?? '', sira(n), yayinda(n), [
      for (final x in o.esleListesi(n, 'modeller')) ?model(x),
    ], o.satir(n));
    if (o.hataSayisi == once) markalar.add(yeni);
  }
  return Araclar(aileler, markalar);
}

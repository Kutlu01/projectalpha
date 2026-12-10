import 'package:yaml/yaml.dart';

enum Durum { taslak, onaylandi }

class Onay {
  Onay(this.tarih, this.not, this.ozetHash);
  final String tarih;
  final String? not;
  final String? ozetHash;
}

enum KapsamTuru {
  hepsi('hepsi', 'all'),
  marka('marka', 'brand'),
  model('model', 'model'),
  nesil('nesil', 'generation'),
  motorAilesi('motor_ailesi', 'engine_family'),
  motor('motor', 'engine');

  const KapsamTuru(this.dosyaAdi, this.dbAdi);

  /// YAML'daki anahtar.
  final String dosyaAdi;

  /// Veritabanındaki `scope` değeri.
  final String dbAdi;
}

class Kapsam {
  Kapsam(this.tur, this.ref, this.satir);
  final KapsamTuru tur;

  /// `hepsi` için null; `model` için `marka/model`, `nesil` için `marka/model/nesil`.
  final String? ref;
  final int satir;
}

/// Onay akışına giren öğeler: rehber, ışık, belirti.
abstract class OnayliOge {
  /// `rehber`, `isik` ya da `belirti`.
  String get tur;

  /// Slug ya da ışık kodu.
  String get anahtar;
  Durum get durum;
  Onay? get onay;
  List<String> get kaynaklar;
  String? get incelemeNotu;
  String get dosya;
  YamlMap get dugum;
}

class AletRef {
  AletRef(this.ad, this.not, this.satir);
  final String ad;
  final String? not;
  final int satir;
}

class Parca {
  Parca(this.tur, this.ozellik, this.miktar);
  final String tur;
  final String? ozellik;
  final String? miktar;
}

class Adim {
  Adim(this.baslik, this.metin, this.uyari, this.medya, this.satir);
  final String baslik;
  final String metin;
  final String? uyari;
  final String? medya;
  final int satir;
}

class Rehber implements OnayliOge {
  Rehber({
    required this.dosya,
    required this.dugum,
    required this.slug,
    required this.durum,
    required this.onay,
    required this.kaynaklar,
    required this.incelemeNotu,
    required this.kategori,
    required this.baslik,
    required this.ozet,
    required this.zorluk,
    required this.sureDk,
    required this.kendinYap,
    required this.guvenlik,
    required this.uygulanir,
    required this.aletler,
    required this.parcalar,
    required this.adimlar,
  });

  @override
  final String dosya;
  @override
  final YamlMap dugum;
  final String slug;
  @override
  final Durum durum;
  @override
  final Onay? onay;
  @override
  final List<String> kaynaklar;
  @override
  final String? incelemeNotu;
  final String kategori;
  final String baslik;
  final String ozet;
  final int zorluk;
  final int sureDk;
  final bool kendinYap;
  final String? guvenlik;
  final List<Kapsam> uygulanir;
  final List<AletRef> aletler;
  final List<Parca> parcalar;
  final List<Adim> adimlar;

  @override
  String get tur => 'rehber';
  @override
  String get anahtar => slug;
}

class IsikNotu {
  IsikNotu(this.kapsam, this.metin);
  final Kapsam kapsam;
  final String metin;
}

class Isik implements OnayliOge {
  Isik({
    required this.dosya,
    required this.dugum,
    required this.kod,
    required this.durum,
    required this.onay,
    required this.kaynaklar,
    required this.incelemeNotu,
    required this.ad,
    required this.renk,
    required this.onem,
    required this.anlami,
    required this.neYapmali,
    required this.surulebilir,
    required this.medya,
    required this.notlar,
  });

  @override
  final String dosya;
  @override
  final YamlMap dugum;
  final String kod;
  @override
  final Durum durum;
  @override
  final Onay? onay;
  @override
  final List<String> kaynaklar;
  @override
  final String? incelemeNotu;
  final String ad;
  final String renk;
  final int onem;
  final String anlami;
  final String neYapmali;
  final bool surulebilir;
  final String? medya;
  final List<IsikNotu> notlar;

  @override
  String get tur => 'isik';
  @override
  String get anahtar => kod;
}

class Dugum {
  Dugum(this.etiket, this.soru, this.cevaplar, this.kontrol, this.rehber, this.ustayaGit, this.satir);
  final String? etiket;
  final String? soru;
  final List<Dugum> cevaplar;
  final String? kontrol;
  final String? rehber;
  final bool ustayaGit;
  final int satir;
}

class UstayaSoyle {
  UstayaSoyle(this.etiket, this.ipucu);
  final String etiket;
  final String? ipucu;
}

class Belirti implements OnayliOge {
  Belirti({
    required this.dosya,
    required this.dugum,
    required this.slug,
    required this.durum,
    required this.onay,
    required this.kaynaklar,
    required this.incelemeNotu,
    required this.baslik,
    required this.kategori,
    required this.akis,
    required this.ustayaSoyle,
  });

  @override
  final String dosya;
  @override
  final YamlMap dugum;
  final String slug;
  @override
  final Durum durum;
  @override
  final Onay? onay;
  @override
  final List<String> kaynaklar;
  @override
  final String? incelemeNotu;
  final String baslik;
  final String kategori;
  final Dugum akis;
  final List<UstayaSoyle> ustayaSoyle;

  @override
  String get tur => 'belirti';
  @override
  String get anahtar => slug;
}

class MotorAilesi {
  MotorAilesi(this.kod, this.ad, this.yakit, this.satir);
  final String kod;
  final String ad;
  final String yakit;
  final int satir;
}

class Deger {
  Deger(this.anahtar, this.deger, this.birim, this.kaynak, this.satir);
  final String anahtar;
  final String deger;
  final String? birim;
  final String? kaynak;
  final int satir;
}

class Motor {
  Motor(this.slug, this.ad, this.aile, this.gucHp, this.sanziman, this.yayinda, this.degerler, this.satir);
  final String slug;
  final String ad;
  final String aile;
  final int? gucHp;
  final String? sanziman;
  final bool yayinda;
  final List<Deger> degerler;
  final int satir;
}

class Nesil {
  Nesil(
    this.slug,
    this.ad,
    this.yilBaslangic,
    this.yilBitis,
    this.govde,
    this.yayinda,
    this.motorlar,
    this.satir,
  );
  final String slug;
  final String ad;
  final int yilBaslangic;
  final int? yilBitis;
  final List<String> govde;
  final bool yayinda;
  final List<Motor> motorlar;
  final int satir;
}

class AracModeli {
  AracModeli(this.slug, this.ad, this.sira, this.yayinda, this.nesiller, this.satir);
  final String slug;
  final String ad;
  final int sira;
  final bool yayinda;
  final List<Nesil> nesiller;
  final int satir;
}

class Marka {
  Marka(this.slug, this.ad, this.sira, this.yayinda, this.modeller, this.satir);
  final String slug;
  final String ad;
  final int sira;
  final bool yayinda;
  final List<AracModeli> modeller;
  final int satir;
}

class Araclar {
  Araclar(this.aileler, this.markalar, {this.dosya = 'content/araclar.yaml'});
  final List<MotorAilesi> aileler;
  final List<Marka> markalar;
  final String dosya;
}

class Alet {
  Alet(this.ad, this.simge, this.satir);
  final String ad;
  final String? simge;
  final int satir;
}

class IcerikDeposu {
  IcerikDeposu(this.kok, this.araclar, this.aletler, this.rehberler, this.isiklar, this.belirtiler);
  final String kok;
  final Araclar araclar;
  final List<Alet> aletler;
  final List<Rehber> rehberler;
  final List<Isik> isiklar;
  final List<Belirti> belirtiler;

  Iterable<OnayliOge> get onayliOgeler => [...rehberler, ...isiklar, ...belirtiler];
}

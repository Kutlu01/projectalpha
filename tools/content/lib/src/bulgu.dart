enum Seviye { hata, uyari }

/// Kontrol ya da yükleme sırasında bulunan bir sorun. [dosya] repo köküne göredir.
class Bulgu {
  Bulgu(this.seviye, this.dosya, this.satir, this.mesaj);

  final Seviye seviye;
  final String dosya;
  final int? satir;
  final String mesaj;

  @override
  String toString() =>
      '$dosya${satir == null ? '' : ':$satir'}: ${seviye == Seviye.hata ? 'HATA' : 'UYARI'}: $mesaj';
}

int hataSayisi(Iterable<Bulgu> b) => b.where((x) => x.seviye == Seviye.hata).length;
int uyariSayisi(Iterable<Bulgu> b) => b.where((x) => x.seviye == Seviye.uyari).length;

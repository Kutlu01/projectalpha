enum Seviye { hata, uyari }

/// Kontrol ya da yükleme sırasında bulunan bir sorun. [dosya] repo köküne göredir.
class Bulgu {
  Bulgu(this.seviye, this.dosya, this.satir, this.mesaj, {this.rehber});

  final Seviye seviye;
  final String dosya;
  final int? satir;
  final String mesaj;

  /// "onaylı içerik onaysız rehbere başvuruyor" bulgusunda başvurulan rehberin slug'ı.
  final String? rehber;

  @override
  String toString() =>
      '$dosya${satir == null ? '' : ':$satir'}: ${seviye == Seviye.hata ? 'HATA' : 'UYARI'}: $mesaj';
}

int hataSayisi(Iterable<Bulgu> b) => b.where((x) => x.seviye == Seviye.hata).length;
int uyariSayisi(Iterable<Bulgu> b) => b.where((x) => x.seviye == Seviye.uyari).length;

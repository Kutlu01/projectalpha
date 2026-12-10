import 'dart:io';

/// Testler için geçici bir repo kökü kurar. [ornekten] doğruysa `test/ornekler/gecerli/content`
/// kopyalanır; [dosyalar] (repo köküne göre yol → içerik) üstüne yazılır, içerik null ise silinir.
String geciciRepo([Map<String, String?> dosyalar = const {}, bool ornekten = true]) {
  final kok = Directory.systemTemp.createTempSync('icerik_test_').path;
  Directory('$kok/content').createSync(recursive: true);
  Directory('$kok/supabase').createSync();
  if (ornekten) {
    final kaynak = Directory('test/ornekler/gecerli/content');
    for (final f in kaynak.listSync(recursive: true).whereType<File>()) {
      final goreli = f.path.substring(kaynak.path.length + 1);
      final hedef = File('$kok/content/$goreli')..createSync(recursive: true);
      hedef.writeAsBytesSync(f.readAsBytesSync());
    }
  }
  dosyalar.forEach((yol, icerik) {
    final f = File('$kok/$yol');
    if (icerik == null) {
      if (f.existsSync()) f.deleteSync();
    } else {
      f
        ..createSync(recursive: true)
        ..writeAsStringSync(icerik);
    }
  });
  return kok;
}

String ornekOku(String goreli) => File('test/ornekler/gecerli/content/$goreli').readAsStringSync();

/// Gerçek `content/` klasörünün geçici bir kopyasıyla repo kökü kurar.
String gercekIcerikKopyasi(String gercekKok) {
  final kok = geciciRepo(const {}, false);
  final kaynak = Directory('$gercekKok/content');
  for (final f in kaynak.listSync(recursive: true).whereType<File>()) {
    final goreli = f.path.substring(kaynak.path.length + 1);
    File('$kok/content/$goreli')
      ..createSync(recursive: true)
      ..writeAsBytesSync(f.readAsBytesSync());
  }
  return kok;
}

/// Geçici repodaki bir dosyada metin değiştirir; eski metin yoksa hata verir.
void degistir(String kok, String yol, String eski, String yeni) {
  final f = File('$kok/$yol');
  final s = f.readAsStringSync();
  if (!s.contains(eski)) throw StateError('$yol içinde yok: $eski');
  f.writeAsStringSync(s.replaceFirst(eski, yeni));
}

/// Testlerin karşılaştırma tabanı: `supabase/seed.sql` ve `app/test/fixtures` ile birebir eşleşen,
/// dondurulmuş içerik. Gerçek `content/` büyüdükçe testler bozulmasın diye kullanılır.
String seedKoku() => Directory('test/ornekler/seed_anlik').absolute.path;

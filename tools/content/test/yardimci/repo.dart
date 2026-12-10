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

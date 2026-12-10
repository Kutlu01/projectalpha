import 'dart:io';

/// İçinde `content/` ve `supabase/` bulunan ilk üst dizini döner.
String repoKoku([String? baslangic]) {
  var d = Directory(baslangic ?? Directory.current.path).absolute;
  while (true) {
    if (Directory('${d.path}/content').existsSync() && Directory('${d.path}/supabase').existsSync()) {
      return d.path;
    }
    final ust = d.parent;
    if (ust.path == d.path) throw StateError('repo kökü bulunamadı');
    d = ust;
  }
}

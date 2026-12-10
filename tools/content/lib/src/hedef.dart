import 'dart:convert';
import 'dart:io';

/// Yayın hedefi (yerel PostgreSQL ya da canlı Supabase).
abstract class Hedef {
  String get ad;

  /// Tek satır, tek sütun dönen sorgunun JSON çözülmüş değeri. SQL birden çok ifade içerebilir;
  /// sonucu son SELECT'inki olur.
  Future<Object?> jsonSorgu(String sql);

  /// Sonuç beklemeden çalıştırır.
  Future<void> uygula(String sql);
}

class HedefHatasi implements Exception {
  HedefHatasi(this.mesaj);
  final String mesaj;
  @override
  String toString() => mesaj;
}

class YerelHedef implements Hedef {
  YerelHedef({this.db = 'projectalpha_test'});
  final String db;

  @override
  String get ad => 'yerel ($db)';

  static final bool _kok =
      Platform.isLinux &&
      (() {
        try {
          return Process.runSync('id', ['-u']).stdout.toString().trim() == '0';
        } on ProcessException {
          return false;
        }
      })();

  Future<String> _psql(String sql) async {
    final args = ['-X', '-q', '-At', '-v', 'ON_ERROR_STOP=1', '-d', db];
    Process p;
    try {
      p = _kok
          ? await Process.start(
              'runuser',
              ['-u', 'postgres', '--', 'psql', ...args],
              environment: {'PGCLIENTENCODING': 'UTF8'},
            )
          : await Process.start('psql', args, environment: {'PGCLIENTENCODING': 'UTF8'});
    } on ProcessException {
      throw HedefHatasi('yerel hedef için PostgreSQL (psql) gerekli');
    }
    final cikti = p.stdout.transform(utf8.decoder).join();
    final hata = p.stderr.transform(utf8.decoder).join();
    p.stdin.add(utf8.encode(sql));
    await p.stdin.close();
    final kod = await p.exitCode;
    if (kod != 0) throw HedefHatasi('yerel sorgu hatası: ${(await hata).trim()}');
    return cikti;
  }

  @override
  Future<Object?> jsonSorgu(String sql) async {
    final satirlar = (await _psql(sql)).split('\n').where((s) => s.trim().isNotEmpty).toList();
    if (satirlar.isEmpty) return null;
    return jsonDecode(satirlar.last);
  }

  @override
  Future<void> uygula(String sql) => _psql(sql);
}

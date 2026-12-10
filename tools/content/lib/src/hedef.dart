import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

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
  HedefHatasi(this.mesaj, {this.belirsiz = false});
  final String mesaj;

  /// İstek gönderildikten sonra yanıt alınamadı: işlem uygulanmış da olabilir, uygulanmamış da.
  final bool belirsiz;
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

/// Supabase Management API (`POST /v1/projects/{ref}/database/query`) üzerinden canlı veritabanı.
/// Proje kimliği gizli değildir. Yetki `SUPABASE_ACCESS_TOKEN`'dan okunur; yoksa `proxy` gönderilir
/// (bulut oturumunda başlığı ağ proxy'si ekler).
class CanliHedef implements Hedef {
  CanliHedef({
    String? ref,
    String? token,
    http.Client? istemci,
    Map<String, String>? ortam,
    this.zamanAsimi = const Duration(minutes: 2),
  }) : ref = ref ?? (ortam ?? Platform.environment)['SUPABASE_PROJECT_REF'] ?? 'piagwjkicetmveipjvhx',
       token = token ?? (ortam ?? Platform.environment)['SUPABASE_ACCESS_TOKEN'] ?? 'proxy',
       _istemci = istemci ?? _varsayilanIstemci();

  final String ref;
  final String token;
  final Duration zamanAsimi;
  final http.Client _istemci;

  @override
  String get ad => 'canlı ($ref)';

  static http.Client _varsayilanIstemci() {
    final sertifika = Platform.environment['SSL_CERT_FILE'];
    final baglam = SecurityContext(withTrustedRoots: true);
    if (sertifika != null && File(sertifika).existsSync()) baglam.setTrustedCertificates(sertifika);
    return IOClient(HttpClient(context: baglam)..findProxy = HttpClient.findProxyFromEnvironment);
  }

  Future<List<Object?>> _sorgu(String sql) async {
    http.Response r;
    try {
      r = await _istemci
          .post(
            Uri.parse('https://api.supabase.com/v1/projects/$ref/database/query'),
            headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
            body: jsonEncode({'query': sql}),
          )
          .timeout(zamanAsimi);
    } on TimeoutException {
      throw HedefHatasi('canlı istek zaman aşımına uğradı (${zamanAsimi.inSeconds} sn)', belirsiz: true);
    } on Exception catch (e) {
      throw HedefHatasi("Supabase'e bağlanılamadı: $e", belirsiz: true);
    }
    final govde = utf8.decode(r.bodyBytes);
    if (r.statusCode == 401 || r.statusCode == 403) {
      throw HedefHatasi(
        'canlı yetki reddedildi (${r.statusCode}): SUPABASE_ACCESS_TOKEN tanımlı ve geçerli mi?',
      );
    }
    if (r.statusCode >= 400) {
      String mesaj = govde;
      try {
        final j = jsonDecode(govde);
        if (j is Map && j['message'] != null) mesaj = j['message'].toString();
      } on FormatException {
        // gövde JSON değilse olduğu gibi gösterilir
      }
      throw HedefHatasi('canlı sorgu hatası (${r.statusCode}): $mesaj');
    }
    try {
      final j = jsonDecode(govde);
      return j is List ? j : const [];
    } on FormatException {
      final kisa = govde.length > 200 ? '${govde.substring(0, 200)}…' : govde;
      throw HedefHatasi('canlı yanıt okunamadı (${r.statusCode}): $kisa', belirsiz: true);
    }
  }

  @override
  Future<Object?> jsonSorgu(String sql) async {
    final satirlar = await _sorgu(sql);
    if (satirlar.isEmpty) return null;
    final ilk = satirlar.first;
    if (ilk is! Map || ilk.isEmpty) return null;
    final v = ilk.values.first;
    if (v is String) {
      try {
        return jsonDecode(v);
      } on FormatException {
        return v;
      }
    }
    return v;
  }

  @override
  Future<void> uygula(String sql) => _sorgu(sql);
}

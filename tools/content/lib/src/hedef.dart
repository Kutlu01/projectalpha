import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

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
    this.parcaSiniri = 1000000,
  }) : ref = ref ?? (ortam ?? Platform.environment)['SUPABASE_PROJECT_REF'] ?? 'piagwjkicetmveipjvhx',
       token = token ?? (ortam ?? Platform.environment)['SUPABASE_ACCESS_TOKEN'] ?? 'proxy',
       _istemci = istemci ?? _varsayilanIstemci();

  final String ref;
  final String token;
  final Duration zamanAsimi;

  /// Tek istekte gönderilecek en büyük gövde (bayt). Management API ~3-4 MB üstünü 413 ile reddeder;
  /// daha büyük yayınlar `content_publish_chunk` tablosuna parça parça yüklenip tek işlemde uygulanır.
  final int parcaSiniri;
  final http.Client _istemci;

  static int _istekBoyu(String sql) => utf8.encode(jsonEncode({'query': sql})).length;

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
  Future<void> uygula(String sql) => _istekBoyu(sql) <= parcaSiniri ? _sorgu(sql) : _parcaliUygula(sql);

  /// `begin; ... commit;` biçimindeki büyük yayını parçalara böler. Parçalar canlı içeriğe dokunmayan
  /// `content_publish_chunk` tablosuna yüklenir; son istek hepsini tek işlemde `execute` eder ve parçaları siler.
  /// Yükleme sırasında hata olursa canlı içerik değişmemiştir (belirsiz değildir).
  Future<void> _parcaliUygula(String sql) async {
    final t = sql.trim();
    if (!t.startsWith('begin;') || !t.endsWith('commit;')) {
      throw HedefHatasi('büyük yayın SQL\'i tek işlem (begin; ... commit;) biçiminde değil');
    }
    final govde = t.substring('begin;'.length, t.length - 'commit;'.length);
    final rnd = Random.secure();
    final id = List.generate(16, (_) => rnd.nextInt(16).toRadixString(16)).join();
    String parcaSql(int sira, String metin) =>
        "insert into content_publish_chunk (yayin_id, sira, sql) values ('$id', $sira, "
        "'${metin.replaceAll("'", "''")}');";
    final sil = "delete from content_publish_chunk where yayin_id = '$id';";

    // JSON kaçışı karakter başına olduğundan gövde boyu satırların kaçışlı boylarının toplamıdır.
    int satirBoyu(String satir) => utf8.encode(jsonEncode(satir.replaceAll("'", "''"))).length - 2;
    final sabit = _istekBoyu(parcaSql(0, '')) + 16;
    final parcalar = <String>[];
    final buf = StringBuffer();
    var boy = sabit;
    for (final satir in govde.split('\n')) {
      final ek = satirBoyu(satir) + 2; // satır sonu JSON'da \n (2 bayt)
      if (sabit + ek > parcaSiniri) {
        throw HedefHatasi('yayın SQL\'inde tek satır parça sınırını aşıyor ($parcaSiniri bayt)');
      }
      if (buf.isNotEmpty && boy + ek > parcaSiniri) {
        parcalar.add(buf.toString());
        buf.clear();
        boy = sabit;
      }
      buf
        ..write(satir)
        ..write('\n');
      boy += ek;
    }
    if (buf.isNotEmpty) parcalar.add(buf.toString());

    try {
      await _sorgu("delete from content_publish_chunk where olusturuldu < now() - interval '1 day';");
      for (var i = 0; i < parcalar.length; i++) {
        await _sorgu(parcaSql(i, parcalar[i]));
      }
    } on HedefHatasi catch (e) {
      try {
        await _sorgu(sil);
      } on HedefHatasi {
        // eski parçalar bir sonraki yayında temizlenir
      }
      throw HedefHatasi('yayın parçaları yüklenemedi, canlı içerik değişmedi: ${e.mesaj}');
    }
    try {
      await _sorgu(
        'begin;\n'
        "do \$yayin\$ begin if (select count(*) from content_publish_chunk where yayin_id = '$id') "
        "<> ${parcalar.length} then raise exception 'yayın parçaları eksik'; end if; "
        "execute (select string_agg(sql, '' order by sira) from content_publish_chunk where yayin_id = '$id'); "
        'end \$yayin\$;\n'
        '$sil\n'
        'commit;\n',
      );
    } on HedefHatasi catch (e) {
      if (e.belirsiz) rethrow;
      try {
        await _sorgu(sil);
      } on HedefHatasi {
        // eski parçalar bir sonraki yayında temizlenir
      }
      rethrow;
    }
  }
}

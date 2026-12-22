import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:icerik/src/hedef.dart';
import 'package:test/test.dart';

void main() {
  test('istek dogru adrese ve govdeyle gider', () async {
    late http.Request istek;
    final h = CanliHedef(
      ref: 'abc',
      token: 'tok',
      istemci: MockClient((r) async {
        istek = r;
        return http.Response('[{"x": 1}]', 201);
      }),
    );
    await h.jsonSorgu('select 1');
    expect(istek.method, 'POST');
    expect(istek.url.toString(), 'https://api.supabase.com/v1/projects/abc/database/query');
    expect(istek.headers['Authorization'], 'Bearer tok');
    expect(istek.headers['Content-Type'], startsWith('application/json'));
    expect(jsonDecode(istek.body), {'query': 'select 1'});
  });

  test('jsonSorgu ilk satirin degerini cozer', () async {
    for (final govde in ['[{"x": {"a":1}}]', '[{"x": "{\\"a\\":1}"}]']) {
      final h = CanliHedef(
        ref: 'abc',
        token: 't',
        istemci: MockClient((_) async => http.Response(govde, 200)),
      );
      expect(await h.jsonSorgu('select'), {'a': 1});
    }
  });

  test('bos sonuc null doner', () async {
    final h = CanliHedef(ref: 'abc', token: 't', istemci: MockClient((_) async => http.Response('[]', 200)));
    expect(await h.jsonSorgu('select'), isNull);
  });

  test('401 anlasilir hata verir', () async {
    final h = CanliHedef(
      ref: 'abc',
      token: 't',
      istemci: MockClient((_) async => http.Response('{"message":"Unauthorized"}', 401)),
    );
    expect(
      h.uygula('select 1'),
      throwsA(isA<HedefHatasi>().having((e) => e.mesaj, 'mesaj', contains('SUPABASE_ACCESS_TOKEN'))),
    );
  });

  test('sql hatasi yayini durdurur', () async {
    final h = CanliHedef(
      ref: 'abc',
      token: 't',
      istemci: MockClient(
        (_) async =>
            http.Response.bytes(utf8.encode('{"message":"ERROR: P0001: medya bulunamadı: a.svg"}'), 400),
      ),
    );
    expect(
      h.uygula('select 1'),
      throwsA(
        isA<HedefHatasi>().having(
          (e) => e.mesaj,
          'mesaj',
          allOf(contains('400'), contains('medya bulunamadı')),
        ),
      ),
    );
  });

  test('ag hatasi', () async {
    final h = CanliHedef(
      ref: 'abc',
      token: 't',
      istemci: MockClient((_) async => throw http.ClientException('bağlantı koptu')),
    );
    expect(
      h.jsonSorgu('select 1'),
      throwsA(isA<HedefHatasi>().having((e) => e.mesaj, 'mesaj', contains('bağlanılamadı'))),
    );
  });

  test('ref ve token ortamdan okunur', () {
    final h = CanliHedef(ortam: {'SUPABASE_PROJECT_REF': 'xyz', 'SUPABASE_ACCESS_TOKEN': 'sbp_1'});
    expect(h.ref, 'xyz');
    expect(h.token, 'sbp_1');
    final v = CanliHedef(ortam: const {});
    expect(v.ref, 'piagwjkicetmveipjvhx');
    expect(v.token, 'proxy');
    expect(v.ad, contains('piagwjkicetmveipjvhx'));
  });

  test('ag hatasi sonucu belirsiz sayilir', () async {
    final h = CanliHedef(
      ref: 'abc',
      token: 't',
      istemci: MockClient((_) async => throw http.ClientException('koptu')),
    );
    expect(h.uygula('select 1'), throwsA(isA<HedefHatasi>().having((e) => e.belirsiz, 'belirsiz', isTrue)));
  });

  test('json olmayan 2xx yanit anlasilir hata verir', () async {
    final h = CanliHedef(
      ref: 'abc',
      token: 't',
      istemci: MockClient((_) async => http.Response('<html>proxy</html>', 200)),
    );
    expect(
      h.jsonSorgu('select 1'),
      throwsA(isA<HedefHatasi>().having((e) => e.belirsiz, 'belirsiz', isTrue)),
    );
  });

  test('zaman asimi', () async {
    final h = CanliHedef(
      ref: 'abc',
      token: 't',
      zamanAsimi: const Duration(milliseconds: 50),
      istemci: MockClient((_) async {
        await Future<void>.delayed(const Duration(seconds: 2));
        return http.Response('[]', 200);
      }),
    );
    expect(
      h.uygula('select 1'),
      throwsA(isA<HedefHatasi>().having((e) => e.mesaj, 'mesaj', contains('zaman aşımı'))),
    );
  });

  test('401 belirsiz degildir', () async {
    final h = CanliHedef(ref: 'abc', token: 't', istemci: MockClient((_) async => http.Response('{}', 401)));
    expect(h.uygula('select 1'), throwsA(isA<HedefHatasi>().having((e) => e.belirsiz, 'belirsiz', isFalse)));
  });

  group('buyuk yayin parcali gider', () {
    final parcaRe = RegExp(
      r"^insert into content_publish_chunk \(yayin_id, sira, sql\) values \('([0-9a-f]+)', (\d+), '(.*)'\);$",
      dotAll: true,
    );
    final govde = [for (var i = 0; i < 40; i++) "insert into x values ($i, 'o''nun');"].join('\n');
    final sql = 'begin;\n$govde\ncommit;\n';

    test('parcalar sinirin altinda yuklenir, son istek tek islemde uygular', () async {
      final sorgular = <String>[];
      final h = CanliHedef(
        ref: 'abc',
        token: 't',
        parcaSiniri: 300,
        istemci: MockClient((r) async {
          sorgular.add((jsonDecode(r.body) as Map)['query'] as String);
          return http.Response('[]', 201);
        }),
      );
      await h.uygula(sql);
      final parcalar = sorgular.where(parcaRe.hasMatch).toList();
      expect(parcalar.length, greaterThan(1));
      final kimlikler = {for (final q in parcalar) parcaRe.firstMatch(q)!.group(1)};
      expect(kimlikler, hasLength(1));
      final id = kimlikler.single!;
      final birlesik = [for (final q in parcalar) parcaRe.firstMatch(q)!.group(3)!.replaceAll("''", "'")]
          .join();
      expect(birlesik.trim(), govde);
      for (final q in parcalar) {
        expect(utf8.encode(jsonEncode({'query': q})).length, lessThanOrEqualTo(300 + 400));
      }
      final son = sorgular.last;
      expect(son, startsWith('begin;'));
      expect(son, contains('execute'));
      expect(son, contains("yayin_id = '$id'"));
      expect(son, contains('<> ${parcalar.length}'));
      expect(son, contains("delete from content_publish_chunk where yayin_id = '$id'"));
      expect(son.trimRight(), endsWith('commit;'));
    });

    test('parca yuklenemezse canli degismez: belirsiz degil, temizlik yapilir', () async {
      final sorgular = <String>[];
      var n = 0;
      final h = CanliHedef(
        ref: 'abc',
        token: 't',
        parcaSiniri: 300,
        istemci: MockClient((r) async {
          final q = (jsonDecode(r.body) as Map)['query'] as String;
          sorgular.add(q);
          if (parcaRe.hasMatch(q) && ++n == 2) return http.Response('{"message":"boom"}', 500);
          return http.Response('[]', 201);
        }),
      );
      await expectLater(
        h.uygula(sql),
        throwsA(isA<HedefHatasi>().having((e) => e.belirsiz, 'belirsiz', isFalse)),
      );
      expect(sorgular.any((q) => q.contains('execute')), isFalse);
      expect(sorgular.last, startsWith('delete from content_publish_chunk where yayin_id ='));
    });

    test('begin/commit olmayan buyuk SQL reddedilir', () async {
      var istek = 0;
      final h = CanliHedef(
        ref: 'abc',
        token: 't',
        parcaSiniri: 300,
        istemci: MockClient((_) async {
          istek++;
          return http.Response('[]', 201);
        }),
      );
      await expectLater(h.uygula(govde), throwsA(isA<HedefHatasi>()));
      expect(istek, 0);
    });
  });
}

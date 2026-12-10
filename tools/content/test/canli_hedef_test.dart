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
}

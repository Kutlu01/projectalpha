import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/data/content_store.dart';

void main() {
  late Directory dir;
  late ContentStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('store_test');
    store = ContentStore(dir);
  });
  tearDown(() => dir.delete(recursive: true));

  test('yazılan okunur ve geçici dosya kalmaz', () async {
    await store.write('bundle_x', {'release': 2, 'a': 'ş'});
    expect(await store.read('bundle_x'), {'release': 2, 'a': 'ş'});
    expect(dir.listSync().map((f) => f.path).where((p) => p.endsWith('.tmp')), isEmpty);
  });

  test('bozuk dosya null döner', () async {
    File('${dir.path}/bundle_x.json').writeAsStringSync('{bozuk');
    expect(await store.read('bundle_x'), isNull);
  });

  test('olmayan anahtar null döner', () async {
    expect(await store.read('yok'), isNull);
  });
}

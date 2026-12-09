import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/data/content_repository.dart';
import 'package:projectalpha/data/content_store.dart';

import '../support/fakes.dart';

const slug = 'renault-clio-5-15dci-100';

void main() {
  late Directory dir;
  late ContentStore store;
  late FakeContentApi api;
  late ContentRepository repo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('repo_test');
    store = ContentStore(dir);
    api = FakeContentApi(
      release: 1,
      bundles: {slug: readFixture('bundle_clio5_15dci.json')},
      catalog: readFixture('catalog.json'),
    );
    repo = ContentRepository(api, store);
  });
  tearDown(() => dir.delete(recursive: true));

  test('önbellek yok + çevrimdışı → OfflineNoCacheException', () async {
    api.offline = true;
    await expectLater(repo.loadBundle(slug), throwsA(isA<OfflineNoCacheException>()));
    await expectLater(repo.loadCatalog(), throwsA(isA<OfflineNoCacheException>()));
  });

  test('önbellek var + çevrimdışı → önbellek döner', () async {
    await repo.loadBundle(slug);
    api.offline = true;
    api.bundleCalls = 0;
    final b = await repo.loadBundle(slug);
    expect(b.vehicle.familyCode, 'K9K');
    expect(api.bundleCalls, 0);
  });

  test('release aynı → yeniden indirme yok', () async {
    await repo.loadBundle(slug);
    await repo.loadBundle(slug);
    expect(api.bundleCalls, 1);
    await repo.loadCatalog();
    await repo.loadCatalog();
    expect(api.catalogCalls, 1);
  });

  test('release arttı → indirilir ve önbellek güncellenir', () async {
    await repo.loadBundle(slug);
    api.release = 2;
    final b = await repo.loadBundle(slug);
    expect(b.release, 2);
    expect(api.bundleCalls, 2);
    expect((await store.read('bundle_$slug'))!['release'], 2);
  });

  test('fetchBundle null → EngineNotFoundException', () async {
    await expectLater(repo.loadBundle('yok-boyle-motor'), throwsA(isA<EngineNotFoundException>()));
  });

  test('bozuk önbellek + çevrimiçi → yeniden indirilir', () async {
    File('${dir.path}/bundle_$slug.json').writeAsStringSync('{bozuk');
    final b = await repo.loadBundle(slug);
    expect(b.guides.length, 1);
    expect(api.bundleCalls, 1);
  });

  test('biçimi bozuk ama geçerli JSON önbellek + çevrimdışı → OfflineNoCacheException', () async {
    await store.write('bundle_$slug', {'release': 5});
    api.offline = true;
    await expectLater(repo.loadBundle(slug), throwsA(isA<OfflineNoCacheException>()));
  });

  test('yeni yayın bozuk biçimde gelirse geçerli önbellek döner', () async {
    await repo.loadBundle(slug);
    api.release = 2;
    api.bundles[slug] = {'beklenmeyen': true};
    final b = await repo.loadBundle(slug);
    expect(b.release, 1);
  });

  test('önbelleğe yazma başarısız olsa da indirilen içerik döner', () async {
    final r = ContentRepository(api, FailingWriteStore(dir));
    final b = await r.loadBundle(slug);
    expect(b.guides.length, 1);
  });

  test('sürüm sorgusu asılı kalırsa zaman aşımında önbellek döner', () async {
    final r = ContentRepository(api, store, releaseTimeout: const Duration(milliseconds: 50));
    await r.loadBundle(slug);
    api.hang = true;
    final b = await r.loadBundle(slug).timeout(const Duration(seconds: 2));
    expect(b.vehicle.familyCode, 'K9K');
  });

  test('sürüm sorgusu asılı kalır ve önbellek yoksa OfflineNoCacheException', () async {
    final r = ContentRepository(api, store, releaseTimeout: const Duration(milliseconds: 50));
    api.hang = true;
    await expectLater(
      r.loadBundle(slug).timeout(const Duration(seconds: 2)),
      throwsA(isA<OfflineNoCacheException>()),
    );
  });
}

class FailingWriteStore extends ContentStore {
  FailingWriteStore(super.root);

  @override
  Future<void> write(String key, Map<String, dynamic> json) async =>
      throw const FileSystemException('disk dolu (test)');
}

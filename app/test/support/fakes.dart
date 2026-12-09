import 'dart:convert';
import 'package:projectalpha/data/content_api.dart';
import 'dart:io';

/// test/fixtures altındaki JSON dosyasını okur (scripts/export_fixtures.sh üretir).
Map<String, dynamic> readFixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Map<String, dynamic>;

/// Bellek içi ContentApi: çevrimdışı durumu ve indirme sayılarını test eder.
class FakeContentApi implements ContentApi {
  FakeContentApi({this.release = 1, this.offline = false, Map<String, Map<String, dynamic>>? bundles, this.catalog})
      : bundles = bundles ?? {};

  int release;
  bool offline;
  Map<String, Map<String, dynamic>> bundles;
  Map<String, dynamic>? catalog;
  int bundleCalls = 0;
  int catalogCalls = 0;

  void _check() {
    if (offline) throw const SocketException('çevrimdışı (test)');
  }

  @override
  Future<int> fetchRelease() async {
    _check();
    return release;
  }

  @override
  Future<Map<String, dynamic>> fetchCatalog() async {
    _check();
    catalogCalls++;
    return {...?catalog, 'release': release};
  }

  @override
  Future<Map<String, dynamic>?> fetchBundle(String engineSlug) async {
    _check();
    bundleCalls++;
    final b = bundles[engineSlug];
    return b == null ? null : {...b, 'release': release};
  }
}

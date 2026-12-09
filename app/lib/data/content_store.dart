import 'dart:convert';
import 'dart:io';

/// JSON belgelerini dosya olarak saklar. Yazma atomiktir: önce `.tmp`, sonra yeniden adlandırma.
/// Böylece yazma sırasında uygulama kapansa bile yarım dosya okunmaz.
class ContentStore {
  ContentStore(this.root);

  final Directory root;

  File _file(String key) => File('${root.path}/$key.json');

  Future<Map<String, dynamic>?> read(String key) async {
    final f = _file(key);
    if (!await f.exists()) return null;
    try {
      final v = jsonDecode(await f.readAsString());
      return v is Map<String, dynamic> ? v : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> write(String key, Map<String, dynamic> json) async {
    await root.create(recursive: true);
    final tmp = File('${_file(key).path}.tmp');
    await tmp.writeAsString(jsonEncode(json), flush: true);
    await tmp.rename(_file(key).path);
  }
}

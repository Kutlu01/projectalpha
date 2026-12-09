import '../core/models/catalog.dart';
import '../core/models/vehicle_bundle.dart';
import 'content_api.dart';
import 'content_store.dart';

/// İnternet yok ve önbellekte de içerik yok.
class OfflineNoCacheException implements Exception {
  const OfflineNoCacheException();
  @override
  String toString() => 'İnternet bağlantısı gerekiyor';
}

/// Seçili motor sunucuda artık yok.
class EngineNotFoundException implements Exception {
  const EngineNotFoundException(this.slug);
  final String slug;
  @override
  String toString() => 'Motor bulunamadı: $slug';
}

/// Önbellek öncelikli içerik deposu. Sunucuya önce yalnızca yayın numarası sorulur;
/// içerik ancak yeni bir yayın varsa yeniden indirilir.
class ContentRepository {
  ContentRepository(this._api, this._store);

  final ContentApi _api;
  final ContentStore _store;

  Future<Catalog> loadCatalog() =>
      _load('catalog', Catalog.fromJson, (c) => c.release, () => _api.fetchCatalog());

  Future<VehicleBundle> loadBundle(String engineSlug) => _load(
        'bundle_$engineSlug',
        VehicleBundle.fromJson,
        (b) => b.release,
        () async => await _api.fetchBundle(engineSlug) ?? (throw EngineNotFoundException(engineSlug)),
      );

  Future<T> _load<T>(
    String key,
    T Function(Map<String, dynamic>) parse,
    int Function(T) releaseOf,
    Future<Map<String, dynamic>> Function() download,
  ) async {
    final cached = _tryParse(await _store.read(key), parse);

    final int remote;
    try {
      remote = await _api.fetchRelease();
    } catch (_) {
      if (cached != null) return cached;
      throw const OfflineNoCacheException();
    }
    if (cached != null && releaseOf(cached) >= remote) return cached;

    final Map<String, dynamic> json;
    try {
      json = await download();
    } on EngineNotFoundException {
      rethrow;
    } catch (_) {
      if (cached != null) return cached;
      throw const OfflineNoCacheException();
    }
    final fresh = parse(json);
    await _store.write(key, json);
    return fresh;
  }

  T? _tryParse<T>(Map<String, dynamic>? json, T Function(Map<String, dynamic>) parse) {
    if (json == null) return null;
    try {
      return parse(json);
    } on FormatException {
      return null;
    }
  }
}

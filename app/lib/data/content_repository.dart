import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart' show debugPrint;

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

/// İnternet var ama sunucu yanıt vermiyor ya da hata döndürüyor; önbellekte de içerik yok.
class ServerUnavailableException implements Exception {
  const ServerUnavailableException();
  @override
  String toString() => 'Sunucuya ulaşılamıyor';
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
  ContentRepository(
    this._api,
    this._store, {
    this.releaseTimeout = const Duration(seconds: 5),
    this.downloadTimeout = const Duration(seconds: 30),
    this.bundledCatalog,
  });

  final ContentApi _api;
  final ContentStore _store;

  /// Zayıf bağlantıda (otopark, kafe Wi-Fi'si) asılı kalmamak için: süre dolunca önbellek kullanılır.
  final Duration releaseTimeout;
  final Duration downloadTimeout;

  /// Uygulamayla gelen katalog; sunucuya hiç ulaşılamadıysa araç eklenebilsin diye kullanılır.
  final Future<Map<String, dynamic>> Function()? bundledCatalog;

  Future<Catalog> loadCatalog() async {
    try {
      return await _load('catalog', Catalog.fromJson, (c) => c.release, () => _api.fetchCatalog());
    } on Object {
      final bundled = await _bundledCatalog();
      if (bundled != null) return bundled;
      rethrow;
    }
  }

  Future<Catalog?> _bundledCatalog() async {
    try {
      return _tryParse(await bundledCatalog?.call(), Catalog.fromJson);
    } on Object catch (e) {
      debugPrint('Gömülü katalog okunamadı: $e');
      return null;
    }
  }

  static Exception _connectionError(Object e) =>
      e is SocketException ? const OfflineNoCacheException() : const ServerUnavailableException();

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
      remote = await _api.fetchRelease().timeout(releaseTimeout);
    } catch (e) {
      if (cached != null) return cached;
      throw _connectionError(e);
    }
    if (cached != null && releaseOf(cached) >= remote) return cached;

    final Map<String, dynamic> json;
    try {
      json = await download().timeout(downloadTimeout);
    } on EngineNotFoundException {
      rethrow;
    } catch (e) {
      if (cached != null) return cached;
      throw _connectionError(e);
    }

    final T fresh;
    try {
      fresh = parse(json);
    } on FormatException catch (e) {
      // Sunucudaki hatalı bir yayın, elinde geçerli önbellek olan kullanıcıyı kilitlemesin.
      debugPrint('İçerik biçimi hatalı ($key): $e');
      if (cached != null) return cached;
      rethrow;
    }
    try {
      await _store.write(key, json);
    } catch (e) {
      debugPrint('Önbelleğe yazılamadı ($key): $e');
    }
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

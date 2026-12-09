import 'package:supabase_flutter/supabase_flutter.dart';

/// İçerik sunucusuna erişim. Yalnızca okuma yapan üç RPC'yi sarar.
abstract class ContentApi {
  Future<int> fetchRelease();
  Future<Map<String, dynamic>> fetchCatalog();

  /// Motor bulunamazsa `null`.
  Future<Map<String, dynamic>?> fetchBundle(String engineSlug);
}

class SupabaseContentApi implements ContentApi {
  SupabaseContentApi(this._client);

  final SupabaseClient _client;

  @override
  Future<int> fetchRelease() async => (await _client.rpc('get_content_release') as num).toInt();

  @override
  Future<Map<String, dynamic>> fetchCatalog() async =>
      Map<String, dynamic>.from(await _client.rpc('get_catalog') as Map);

  @override
  Future<Map<String, dynamic>?> fetchBundle(String engineSlug) async {
    final r = await _client.rpc('get_vehicle_bundle', params: {'p_engine_slug': engineSlug});
    return r == null ? null : Map<String, dynamic>.from(r as Map);
  }
}

/// Backend ayarı verilmeden derlenen uygulama için: her istek "çevrimdışı" gibi davranır.
class UnconfiguredContentApi implements ContentApi {
  const UnconfiguredContentApi();

  Never _fail() => throw StateError('SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY tanımlı değil');

  @override
  Future<int> fetchRelease() async => _fail();
  @override
  Future<Map<String, dynamic>> fetchCatalog() async => _fail();
  @override
  Future<Map<String, dynamic>?> fetchBundle(String engineSlug) async => _fail();
}

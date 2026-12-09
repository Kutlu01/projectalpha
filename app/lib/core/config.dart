/// Derleme zamanında `--dart-define` ile verilen ayarlar. Gizli bilgi içermez:
/// Supabase publishable (sb_publishable_…) anahtarı istemciye açık bir anahtardır.
class AppConfig {
  const AppConfig._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get hasBackend => supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}

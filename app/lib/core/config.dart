/// Derleme zamanında `--dart-define` ile verilen ayarlar. Gizli bilgi içermez:
/// Supabase publishable (anon) anahtarı istemciye açık bir anahtardır.
class AppConfig {
  const AppConfig._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get hasBackend => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}

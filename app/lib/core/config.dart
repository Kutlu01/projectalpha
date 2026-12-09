/// Derleme zamanında `--dart-define` ile verilen ayarlar. Gizli bilgi içermez:
/// Supabase publishable (sb_publishable_…) anahtarı istemciye açık bir anahtardır.
class AppConfig {
  const AppConfig._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get hasBackend => supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

  /// Release derlemesi backend ayarı olmadan yapılmışsa kullanıcıya gösterilecek hata; aksi halde `null`.
  static String? configProblem({required bool isRelease, required bool hasBackend}) =>
      isRelease && !hasBackend
          ? 'Bu sürüm hatalı derlenmiş (içerik sunucusu ayarı eksik). Lütfen uygulamayı güncelleyin.'
          : null;
}

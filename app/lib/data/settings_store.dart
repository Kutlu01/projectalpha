import 'package:shared_preferences/shared_preferences.dart';

/// Cihazda tutulan küçük ayarlar. Kişisel veri yoktur.
class SettingsStore {
  static const _disclaimerKey = 'disclaimer_v1';
  static const _engineKey = 'engine_slug';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<bool> disclaimerAccepted() async => (await _prefs).getBool(_disclaimerKey) ?? false;

  Future<void> acceptDisclaimer() async => (await _prefs).setBool(_disclaimerKey, true);

  Future<String?> selectedEngine() async => (await _prefs).getString(_engineKey);

  Future<void> setSelectedEngine(String? slug) async {
    final p = await _prefs;
    slug == null ? await p.remove(_engineKey) : await p.setString(_engineKey, slug);
  }
}

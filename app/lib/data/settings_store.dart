import 'package:shared_preferences/shared_preferences.dart';

/// Cihazda tutulan küçük ayarlar. Araç bilgileri `GarageStore`'dadır.
class SettingsStore {
  static const _agreementKey = 'agreement_v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<bool> agreementAccepted() async => (await _prefs).getBool(_agreementKey) ?? false;

  Future<void> acceptAgreement() async => (await _prefs).setBool(_agreementKey, true);
}

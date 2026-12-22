import 'dart:convert';

import 'garage.dart';

const _format = 'projectalpha-garaj';
const _version = 1;

/// Garajın dosyaya yazılan yedeği (araçlar, km, plaka ve hatırlatıcı bilgileri).
String encodeGarageBackup(GarageState s) => const JsonEncoder.withIndent('  ').convert({
  'format': _format,
  'version': _version,
  'active': s.active?.id,
  'vehicles': [for (final v in s.vehicles) v.toJson()],
});

/// Yedek dosyasını okur. Dosya bu uygulamanın yedeği değilse ya da okunabilen araç yoksa [FormatException].
GarageState decodeGarageBackup(String text) {
  final Object? j = jsonDecode(text);
  if (j is! Map<String, dynamic> || j['format'] != _format || j['version'] != _version) {
    throw const FormatException('garaj yedeği değil');
  }
  final list = j['vehicles'];
  final vehicles = list is List<dynamic> ? parseVehicles(list) : const <VehicleProfile>[];
  if (vehicles.isEmpty) throw const FormatException('yedekte araç yok');
  final active = j['active'];
  return GarageState(vehicles: vehicles, activeId: active is String ? active : null);
}

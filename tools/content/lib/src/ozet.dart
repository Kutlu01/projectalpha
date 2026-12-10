import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:yaml/yaml.dart';

import 'model.dart';

/// Özete girmeyen üst düzey alanlar: bunlar değişince onay bozulmaz.
const ozetDisiAlanlar = {'durum', 'onay', 'inceleme_notu', 'kaynaklar'};

/// YAML düğümünü düz Dart değerine çevirir.
Object? duzDeger(Object? d) {
  if (d is YamlMap) return {for (final e in d.entries) e.key.toString(): duzDeger(e.value)};
  if (d is Map) return {for (final e in d.entries) e.key.toString(): duzDeger(e.value)};
  if (d is YamlList) return [for (final x in d) duzDeger(x)];
  if (d is List) return [for (final x in d) duzDeger(x)];
  if (d is YamlScalar) return d.value;
  return d;
}

Object? _sirala(Object? d) {
  if (d is Map) {
    final anahtarlar = d.keys.map((k) => k.toString()).toList()..sort();
    return {for (final k in anahtarlar) k: _sirala(d[k])};
  }
  if (d is List) return [for (final x in d) _sirala(x)];
  return d;
}

/// Eşlem anahtarları özyinelemeli sıralanmış JSON.
String kanonikJson(Object? deger) => jsonEncode(_sirala(duzDeger(deger)));

/// Onaylanan içeriğin özeti: [ozetDisiAlanlar] hariç alanların sha256'sının ilk 16 hex karakteri.
String icerikOzeti(YamlMap dugum) {
  final m = duzDeger(dugum) as Map<String, Object?>;
  m.removeWhere((k, _) => ozetDisiAlanlar.contains(k));
  return sha256.convert(utf8.encode(kanonikJson(m))).toString().substring(0, 16);
}

extension OnayDurumu on OnayliOge {
  /// Onaylı ve onaydan sonra içeriği değişmemiş.
  bool get onayli => durum == Durum.onaylandi && onay?.ozetHash == icerikOzeti(dugum);
}

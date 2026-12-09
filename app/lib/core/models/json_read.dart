/// JSON okuma yardımcıları: eksik ya da yanlış türde alan FormatException fırlatır.
T req<T>(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v is T) return v;
  throw FormatException('"$key" alanı eksik ya da hatalı (beklenen $T, gelen ${v.runtimeType})');
}

T? opt<T>(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v == null) return null;
  if (v is T) return v;
  throw FormatException('"$key" alanı hatalı (beklenen $T, gelen ${v.runtimeType})');
}

List<R> reqList<R>(Map<String, dynamic> j, String key, R Function(Map<String, dynamic>) f) =>
    req<List<dynamic>>(j, key)
        .map((e) {
          if (e is Map<String, dynamic>) return f(e);
          throw FormatException('"$key" listesinde hatalı öğe');
        })
        .toList(growable: false);

const _katla = {
  'İ': 'i', 'I': 'i', 'ı': 'i', 'î': 'i', 'í': 'i', 'ï': 'i', //
  'ş': 's', 'Ş': 's', 'š': 's', 'Š': 's', //
  'ç': 'c', 'Ç': 'c', 'ğ': 'g', 'Ğ': 'g', //
  'ü': 'u', 'Ü': 'u', 'û': 'u', 'ú': 'u', 'ö': 'o', 'Ö': 'o', 'ó': 'o', 'ô': 'o', //
  'â': 'a', 'Â': 'a', 'á': 'a', 'ä': 'a', 'Ä': 'a', 'à': 'a', //
  'é': 'e', 'É': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'Ë': 'e', 'ñ': 'n', 'ž': 'z', //
};

final _ayirici = RegExp(r'[^a-z0-9\s]');
final _bosluk = RegExp(r'\s+');
final _parca = RegExp(r'\d+|\D+');

/// Türkçe harfleri ve aksanları sadeleştirip küçük harfe çevirir: `Işık` → `isik`, `Škoda` → `skoda`.
String foldTr(String s) =>
    String.fromCharCodes([for (final r in s.runes) ...(_katla[String.fromCharCode(r)] ?? String.fromCharCode(r)).runes])
        .toLowerCase();

List<String> _kelimeler(String s) =>
    foldTr(s).replaceAll(_ayirici, '').split(_bosluk).where((w) => w.isNotEmpty).toList();

/// [query] içindeki her kelime [text] içinde geçiyorsa `true`. Boşluk ve tire farkı önemsizdir
/// (`cserisi` → `C Serisi`, `chr` → `C-HR`); boş arama her metinle eşleşir.
bool matchesTr(String text, String query) {
  final words = _kelimeler(text);
  bool found(String q) {
    for (var i = 0; i < words.length; i++) {
      if (words[i].contains(q) || words.skip(i).join().startsWith(q)) return true;
    }
    return false;
  }

  return _kelimeler(query).every(found);
}

/// Alfabetik sıralama; sayılar büyüklüğüne göre dizilir (`208`, `2008`, `i10`, `i20`).
int compareTr(String a, String b) {
  final x = _parca.allMatches(foldTr(a)).map((m) => m[0]!).toList();
  final y = _parca.allMatches(foldTr(b)).map((m) => m[0]!).toList();
  for (var i = 0; i < x.length && i < y.length; i++) {
    final nx = int.tryParse(x[i]), ny = int.tryParse(y[i]);
    final c = nx != null && ny != null ? nx.compareTo(ny) : x[i].compareTo(y[i]);
    if (c != 0) return c;
  }
  final c = x.length.compareTo(y.length);
  return c != 0 ? c : a.compareTo(b);
}

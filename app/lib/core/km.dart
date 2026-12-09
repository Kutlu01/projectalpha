const maxKm = 2000000;

/// `.`, `,` ve boşluk ayırıcı kabul edilir. 0–2.000.000 dışı ya da sayı olmayan → `null`.
int? parseKm(String input) {
  final digits = input.replaceAll(RegExp(r'[.,\s]'), '');
  if (!RegExp(r'^\d{1,7}$').hasMatch(digits)) return null;
  final km = int.parse(digits);
  return km > maxKm ? null : km;
}

/// `123456` → `'123.456 km'`.
String formatKm(int km) {
  final s = km.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '$b km';
}

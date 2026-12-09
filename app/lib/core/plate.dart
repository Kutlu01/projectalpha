/// Türk plakası: il kodu (01–81), 1–3 harf (Ç Ğ İ Ö Ş Ü yok) ve harf sayısına bağlı rakam grubu.
/// 1 harf → 4 rakam, 2 harf → 3–4 rakam, 3 harf → 2–3 rakam.
final _plate = RegExp(r'^(0[1-9]|[1-7][0-9]|8[01])([A-Z]{1,3})(\d{2,4})$');

/// Geçerliyse `'34 AG 4560'` biçimini, değilse (boş dahil) `null` döner.
String? normalizePlate(String input) {
  // Türkçe klavye büyük harf kipinde i tuşu 'İ' yazar; plakada İ yoktur, kullanıcı I demek ister.
  // Diğer Türkçe harfler (Ç Ğ Ö Ş Ü) A–Z dışında kalır ve reddedilir.
  final compact = input.replaceAll(RegExp(r'\s+'), '').replaceAll('İ', 'I').toUpperCase();
  final m = _plate.firstMatch(compact);
  if (m == null) return null;
  final letters = m.group(2)!;
  final digits = m.group(3)!;
  final ok = switch (letters.length) {
    1 => digits.length == 4,
    2 => digits.length == 3 || digits.length == 4,
    _ => digits.length == 2 || digits.length == 3,
  };
  return ok ? '${m.group(1)} $letters $digits' : null;
}

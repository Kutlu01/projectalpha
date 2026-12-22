/// Veritabanındaki yakıt ve şanzıman kodlarının ekranda görünen adları; bilinmeyen kod için `null`.
String? fuelLabel(String code) => const {
  'benzin': 'Benzin',
  'dizel': 'Dizel',
  'hibrit': 'Hibrit',
  'elektrik': 'Elektrik',
  'lpg': 'LPG',
}[code];

String? transmissionLabel(String? code) => const {
  'manuel': 'Manuel',
  'otomatik': 'Otomatik',
  'cvt': 'CVT (otomatik)',
  'edc': 'EDC (otomatik)',
}[code];

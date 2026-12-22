import '../../core/models/vehicle_bundle.dart';
import '../../data/garage.dart';

/// Yıllık km bilinmiyorsa kullanılan tahmin.
const defaultYearlyKm = 15000;

/// Bakım aralığı. [assumed] doğruysa değerlerden en az biri varsayımdır; [custom] doğruysa kullanıcı girdi.
class ServiceInterval {
  const ServiceInterval({required this.km, required this.months, this.assumed = false, this.custom = false});

  static const fallback = ServiceInterval(km: 15000, months: 12, assumed: true);

  final int km;
  final int months;
  final bool assumed;
  final bool custom;
}

/// Aracın geçerli bakım aralığı: kullanıcının girdiği değer, içerikteki [content] değerinin önüne geçer.
ServiceInterval intervalFor(VehicleProfile v, ServiceInterval content) {
  final km = v.serviceIntervalKm;
  final ay = v.serviceIntervalMonths;
  if (km == null && ay == null) return content;
  return ServiceInterval(
    km: km ?? content.km,
    months: ay ?? content.months,
    assumed: content.assumed && (km == null || ay == null),
    custom: true,
  );
}

ServiceInterval serviceIntervalFrom(List<SpecItem> specs) {
  int? deger(String k) {
    for (final s in specs) {
      if (s.key == k) return int.tryParse(s.value.replaceAll('.', '').trim());
    }
    return null;
  }

  final km = deger('bakim_araligi_km');
  final ay = deger('bakim_araligi_ay');
  if (km == null || ay == null || km <= 0 || ay <= 0) return ServiceInterval.fallback;
  return ServiceInterval(km: km, months: ay);
}

DateTime _gun(DateTime d) => DateTime(d.year, d.month, d.day);

/// [d]'ye [months] ay ekler; ayın son günü taşarsa o ayın son gününe çeker (31 Ocak + 1 ay → 28/29 Şubat).
DateTime addMonths(DateTime d, int months) {
  final toplam = d.month - 1 + months;
  final y = d.year + toplam ~/ 12;
  final m = toplam % 12 + 1;
  final sonGun = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, d.day > sonGun ? sonGun : d.day);
}

/// Yıllık km tahmini: son bakımdan bu yana en az 30 gün geçmiş ve km artmışsa gerçek kullanım,
/// yoksa kullanıcının girdiği değer, o da yoksa 15.000.
int estimatedYearlyKm(VehicleProfile v) {
  final sd = v.lastServiceDate;
  final sk = v.lastServiceKm;
  if (sd != null && sk != null && v.km > sk) {
    final gun = _gun(v.kmUpdatedAt).difference(_gun(sd)).inDays;
    if (gun >= 30) return ((v.km - sk) * 365 / gun).round();
  }
  final y = v.yearlyKm;
  return y != null && y > 0 ? y : defaultYearlyKm;
}

/// Sonraki bakım günü: tarih sınırı ile km sınırının tahmini gününden önce geleni. Son bakım tarihi
/// bilinmiyorsa `null`.
DateTime? serviceDue(VehicleProfile v, ServiceInterval i, DateTime now) {
  final sd = v.lastServiceDate;
  if (sd == null) return null;
  final tarih = addMonths(_gun(sd), i.months);
  final sk = v.lastServiceKm;
  if (sk == null) return tarih;
  final kalan = sk + i.km - v.km;
  final DateTime kmGunu;
  if (kalan <= 0) {
    kmGunu = _gun(now);
  } else {
    final gunluk = estimatedYearlyKm(v) / 365;
    kmGunu = _gun(v.kmUpdatedAt).add(Duration(days: (kalan / gunluk).floor()));
  }
  return kmGunu.isBefore(tarih) ? kmGunu : tarih;
}

/// Sonraki muayene günü. Araç Muayene Yönetmeliği (RG 6.1.2021/31356) m. 14: hususi otomobil ilk üç yaş
/// sonunda, sonra iki yılda bir; kamyonet ve ticari araçlar ilk yaş sonunda, sonra her yıl.
DateTime? inspectionDue(VehicleProfile v) {
  final son = v.lastInspectionDate;
  if (son != null) return addMonths(_gun(son), v.commercial ? 12 : 24);
  final tescil = v.registrationDate;
  if (tescil != null) return addMonths(_gun(tescil), v.commercial ? 12 : 36);
  return null;
}

/// Kurulacak bildirim: [daysLeft] kalan gün; 0 günü geldi, eksi değer gecikme.
typedef NotifyTime = ({int daysLeft, DateTime at});

/// Bildirim günleri, saat 10:00: 30 ve 7 gün önce, gününde, 1 hafta sonra ve ardından ayda bir (sıradaki
/// üç ay). Her açılışta yeniden kurulduğu için gecikme sürdükçe hatırlatma da sürer. [now]'dan öncekiler atılır.
List<NotifyTime> notifyTimes(DateTime due, DateTime now) {
  NotifyTime z(int kalan) => (daysLeft: kalan, at: DateTime(due.year, due.month, due.day - kalan, 10));
  var n = 1;
  while (!z(-30 * n).at.isAfter(now)) {
    n++;
  }
  return [
    for (final k in [30, 7, 0, -7, -30 * n, -30 * (n + 1), -30 * (n + 2)]) z(k),
  ].where((t) => t.at.isAfter(now)).toList(growable: false);
}

/// Geçmiş bir tarihteki km tahmini: güncel km'den, o tarihten bu yana yıllık kullanıma göre gidilen yol düşülür.
int kmOnDate(VehicleProfile v, DateTime date) {
  final gun = _gun(v.kmUpdatedAt).difference(_gun(date)).inDays;
  if (gun <= 0) return v.km;
  final yillik = v.yearlyKm != null && v.yearlyKm! > 0 ? v.yearlyKm! : defaultYearlyKm;
  final km = v.km - (yillik * gun / 365).round();
  return km < 0 ? 0 : km;
}

import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/core/models/vehicle_bundle.dart';
import 'package:projectalpha/data/garage.dart';
import 'package:projectalpha/features/reminders/reminder_calc.dart';

VehicleProfile arac({
  int km = 50000,
  DateTime? kmAt,
  int? yearlyKm,
  DateTime? lastServiceDate,
  int? lastServiceKm,
  DateTime? lastInspectionDate,
  DateTime? registrationDate,
  bool commercial = false,
  int? intervalKm,
  int? intervalMonths,
}) => VehicleProfile(
  id: 'v1',
  engineSlug: 'renault-clio-5-15dci-100',
  brand: 'Renault',
  model: 'Clio',
  generation: 'Clio 5',
  year: 2021,
  engineName: '1.5 dCi 100 hp',
  bodyType: 'hatchback',
  km: km,
  kmUpdatedAt: kmAt ?? DateTime(2026, 12, 1),
  yearlyKm: yearlyKm,
  lastServiceDate: lastServiceDate,
  lastServiceKm: lastServiceKm,
  lastInspectionDate: lastInspectionDate,
  registrationDate: registrationDate,
  commercial: commercial,
  serviceIntervalKm: intervalKm,
  serviceIntervalMonths: intervalMonths,
);

void main() {
  const i = ServiceInterval(km: 15000, months: 12);
  final now = DateTime(2026, 12, 1, 12);

  group('bakim araligi', () {
    test('spec varsa onu kullanir', () {
      final r = serviceIntervalFrom(const [
        SpecItem(key: 'bakim_araligi_km', value: '30000'),
        SpecItem(key: 'bakim_araligi_ay', value: '24'),
      ]);
      expect([r.km, r.months, r.assumed], [30000, 24, false]);
    });
    test('yoksa varsayilan 12 ay / 15000 km', () {
      final r = serviceIntervalFrom(const []);
      expect([r.km, r.months, r.assumed], [15000, 12, true]);
    });
  });

  group('kullanicinin araligi', () {
    test('ikisi de girilmisse icerikteki deger yerine kullanilir', () {
      final r = intervalFor(arac(intervalKm: 10000, intervalMonths: 6), ServiceInterval.fallback);
      expect([r.km, r.months, r.assumed, r.custom], [10000, 6, false, true]);
    });
    test('biri girilmisse digeri icerikten gelir ve varsayim notu kalir', () {
      final r = intervalFor(arac(intervalKm: 10000), ServiceInterval.fallback);
      expect([r.km, r.months, r.assumed, r.custom], [10000, 12, true, true]);
    });
    test('girilmemisse icerik aynen kalir', () {
      final r = intervalFor(arac(), i);
      expect([r.km, r.months, r.assumed, r.custom], [15000, 12, false, false]);
    });
  });

  group('yillik km', () {
    test('girilen deger, yoksa 15000', () {
      expect(estimatedYearlyKm(arac()), 15000);
      expect(estimatedYearlyKm(arac(yearlyKm: 8000)), 8000);
    });
    test('son bakimdan bu yana yeterli sure varsa gercek kullanim', () {
      final v = arac(
        km: 60000,
        kmAt: DateTime(2026, 12, 1),
        lastServiceDate: DateTime(2026, 6, 4),
        lastServiceKm: 50000,
      );
      expect(estimatedYearlyKm(v), closeTo(20000, 300));
    });
    test('km son bakim km sinden kucukse girilen degere duser', () {
      final v = arac(km: 40000, yearlyKm: 9000, lastServiceDate: DateTime(2026, 1, 1), lastServiceKm: 50000);
      expect(estimatedYearlyKm(v), 9000);
    });
  });

  group('bakim tarihi', () {
    test('bilgi yoksa null', () {
      expect(serviceDue(arac(), i, now), isNull);
    });
    test('tarih siniri once gelir', () {
      final v = arac(km: 51000, yearlyKm: 5000, lastServiceDate: DateTime(2026, 3, 1), lastServiceKm: 50000);
      expect(serviceDue(v, i, now), DateTime(2027, 3, 1));
    });
    test('km siniri once gelir', () {
      // 14.000 km yapılmış, kalan 1.000 km; yılda 36.500 km → günde 100 km → 10 gün
      final v = arac(
        km: 64000,
        yearlyKm: 36500,
        lastServiceDate: DateTime(2026, 11, 20),
        lastServiceKm: 50000,
      );
      expect(serviceDue(v, i, now), DateTime(2026, 12, 11));
    });
    test('km asilmissa bugun', () {
      final v = arac(km: 70000, lastServiceDate: DateTime(2026, 6, 1), lastServiceKm: 50000);
      expect(serviceDue(v, i, now), DateTime(2026, 12, 1));
    });
    test('son bakim km si yoksa yalniz tarih', () {
      final v = arac(lastServiceDate: DateTime(2026, 1, 31));
      expect(serviceDue(v, const ServiceInterval(km: 15000, months: 1), now), DateTime(2026, 2, 28));
    });
  });

  group('muayene', () {
    test('son muayeneden 2 yil sonra', () {
      expect(inspectionDue(arac(lastInspectionDate: DateTime(2025, 5, 10))), DateTime(2027, 5, 10));
    });
    test('hic muayene olmamis sifir arac tescilden 3 yil sonra', () {
      expect(inspectionDue(arac(registrationDate: DateTime(2024, 2, 29))), DateTime(2027, 2, 28));
    });
    test('ticari arac ve kamyonet ilk yildan sonra her yil', () {
      expect(
        inspectionDue(arac(registrationDate: DateTime(2026, 3, 1), commercial: true)),
        DateTime(2027, 3, 1),
      );
      expect(
        inspectionDue(arac(lastInspectionDate: DateTime(2026, 5, 10), commercial: true)),
        DateTime(2027, 5, 10),
      );
    });
    test('son muayene varsa tescil tarihi kullanilmaz', () {
      final v = arac(registrationDate: DateTime(2020, 1, 1), lastInspectionDate: DateTime(2026, 1, 1));
      expect(inspectionDue(v), DateTime(2028, 1, 1));
    });
    test('bilgi yoksa null', () {
      expect(inspectionDue(arac()), isNull);
    });
  });

  group('bildirim zamanlari', () {
    List<(int, DateTime)> z(DateTime due) => [for (final n in notifyTimes(due, now)) (n.daysLeft, n.at)];

    test('30 ve 7 gun once, gununde, 1 hafta sonra ve sonra ayda bir; saat 10:00', () {
      expect(z(DateTime(2027, 3, 1)), [
        (30, DateTime(2027, 1, 30, 10)),
        (7, DateTime(2027, 2, 22, 10)),
        (0, DateTime(2027, 3, 1, 10)),
        (-7, DateTime(2027, 3, 8, 10)),
        (-30, DateTime(2027, 3, 31, 10)),
        (-60, DateTime(2027, 4, 30, 10)),
        (-90, DateTime(2027, 5, 30, 10)),
      ]);
    });
    test('gecmise dusenler atilir', () {
      expect(z(DateTime(2026, 12, 11)).first, (7, DateTime(2026, 12, 4, 10)));
      expect(z(DateTime(2026, 12, 3)).first, (0, DateTime(2026, 12, 3, 10)));
    });
    test('cok gecikmis is icin de ayda bir hatirlatma kurulur', () {
      final r = z(DateTime(2025, 12, 1));
      expect(r, hasLength(3));
      expect(r.every((e) => e.$1 < -300 && e.$2.isAfter(now)), isTrue);
      expect(r.first.$2.difference(now).inDays, lessThanOrEqualTo(30));
    });
  });
}

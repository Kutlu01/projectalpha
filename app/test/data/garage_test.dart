import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/data/garage.dart';
import 'package:projectalpha/data/garage_backup.dart';
import 'package:projectalpha/data/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

VehicleProfile vehicle(String id, {int km = 123456, String? plate}) => VehicleProfile(
  id: id,
  engineSlug: 'renault-clio-5-15dci-100',
  brand: 'Renault',
  model: 'Clio',
  generation: 'Clio 5',
  year: 2021,
  engineName: '1.5 dCi 100 hp',
  bodyType: 'hatchback',
  km: km,
  kmUpdatedAt: DateTime(2026, 12, 1),
  plate: plate,
);

ProviderContainer container() {
  final c = ProviderContainer(retry: (_, _) => null);
  addTearDown(c.dispose);
  return c;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('ekle → aktif olur ve kalıcıdır', () async {
    final c = container();
    await c.read(garageProvider.future);
    await c.read(garageProvider.notifier).add(vehicle('a', plate: '34 AG 4560'));
    expect(c.read(activeVehicleProvider)?.id, 'a');

    final c2 = container();
    final s = await c2.read(garageProvider.future);
    expect(s.vehicles.single.plate, '34 AG 4560');
    expect(s.active?.id, 'a');
    expect(c2.read(activeVehicleProvider)?.kmUpdatedAt, DateTime(2026, 12, 1));
  });

  test('bozuk bir kayıt diğer araçları silmez', () async {
    SharedPreferences.setMockInitialValues({
      'garage_v1': jsonEncode([
        vehicle('a').toJson(),
        {'id': 'bozuk', 'km': 'çok'},
        'metin',
        vehicle('b').toJson(),
      ]),
      'garage_active_v1': 'b',
    });
    final s = await container().read(garageProvider.future);
    expect(s.vehicles.map((v) => v.id), ['a', 'b']);
    expect(s.active?.id, 'b');
  });

  test('yedek: dışa aktarılan garaj aynen geri okunur', () {
    final s = GarageState(
      vehicles: [vehicle('a', plate: '34 AG 4560'), vehicle('b').withReminder(serviceIntervalKm: 10000)],
      activeId: 'b',
    );
    final geri = decodeGarageBackup(encodeGarageBackup(s));
    expect(jsonEncode([for (final v in geri.vehicles) v.toJson()]), jsonEncode([for (final v in s.vehicles) v.toJson()]));
    expect(geri.active?.id, 'b');
  });

  test('yedek olmayan ya da araçsız dosya reddedilir', () {
    for (final s in [
      'merhaba',
      '[]',
      '{}',
      '{"format":"baska","version":1,"vehicles":[]}',
      '{"format":"projectalpha-garaj","version":1,"vehicles":[]}',
      '{"format":"projectalpha-garaj","version":99,"vehicles":[${jsonEncode(vehicle('a').toJson())}]}',
    ]) {
      expect(() => decodeGarageBackup(s), throwsFormatException, reason: s);
    }
  });

  test('geri yükleme: aynı araç yedekteki haline döner, diğerleri kalır', () async {
    final c = container();
    await c.read(garageProvider.future);
    final g = c.read(garageProvider.notifier);
    await g.add(vehicle('a', km: 5));
    await g.add(vehicle('x'));
    await g.restore(GarageState(vehicles: [vehicle('a', km: 90000), vehicle('b')], activeId: 'b'));
    final s = await container().read(garageProvider.future);
    expect({for (final v in s.vehicles) v.id: v.km}, {'x': 123456, 'a': 90000, 'b': 123456});
    expect(s.active?.id, 'b');
  });

  test('iki araç: setActive ikinciyi aktif yapar', () async {
    final c = container();
    await c.read(garageProvider.future);
    final g = c.read(garageProvider.notifier);
    await g.add(vehicle('a'));
    await g.add(vehicle('b'));
    expect(c.read(activeVehicleProvider)?.id, 'b');
    await g.setActive('a');
    expect(c.read(activeVehicleProvider)?.id, 'a');
    expect((await container().read(garageProvider.future)).active?.id, 'a');
  });

  test('aktif araç silinince ilk kalan aktif olur; son araç silinince active null', () async {
    final c = container();
    await c.read(garageProvider.future);
    final g = c.read(garageProvider.notifier);
    await g.add(vehicle('a'));
    await g.add(vehicle('b'));
    await g.add(vehicle('c'));
    await g.remove('c');
    expect(c.read(activeVehicleProvider)?.id, 'a');
    await g.remove('a');
    await g.remove('b');
    expect(c.read(activeVehicleProvider), isNull);
    expect((await container().read(garageProvider.future)).vehicles, isEmpty);
  });

  test("updateKm km'yi ve tarihi günceller, diğer alanlar aynı kalır", () async {
    final c = container();
    await c.read(garageProvider.future);
    final g = c.read(garageProvider.notifier);
    await g.add(vehicle('a', plate: '06 A 1234'));
    await g.updateKm('a', 150000);
    final v = c.read(activeVehicleProvider)!;
    expect(v.km, 150000);
    expect(v.kmUpdatedAt.isAfter(DateTime(2026, 12, 1)), isTrue);
    expect(v.plate, '06 A 1234');
    expect(v.engineSlug, 'renault-clio-5-15dci-100');
  });

  test('bozuk garage_v1 JSON → boş garaj', () async {
    SharedPreferences.setMockInitialValues({'garage_v1': '{bozuk'});
    final s = await container().read(garageProvider.future);
    expect(s.vehicles, isEmpty);
    expect(s.active, isNull);
  });

  test('geçerli JSON ama eksik alanlı araç → boş garaj', () async {
    SharedPreferences.setMockInitialValues({'garage_v1': '[{"id":"x"}]'});
    expect((await container().read(garageProvider.future)).vehicles, isEmpty);
  });

  test('title/subtitle biçimi', () {
    final v = vehicle('a');
    expect(v.title, 'Renault Clio 5 · 1.5 dCi 100 hp');
    expect(v.subtitle, '2021 · 123.456 km');
  });

  test('sözleşme onayı agreement_v1 anahtarında', () async {
    final c = container();
    expect(await c.read(agreementAcceptedProvider.future), isFalse);
    await c.read(agreementAcceptedProvider.notifier).accept();
    expect((await SharedPreferences.getInstance()).getBool('agreement_v1'), isTrue);
  });

  test('eski kayit (hatirlatici alani yok) okunur, yeni alanlar gidis-donus', () {
    final eski = vehicle('a').toJson()
      ..remove('yearly_km')
      ..remove('last_service_date');
    expect(VehicleProfile.fromJson(eski).lastServiceDate, isNull);
    final yeni = vehicle('a').withReminder(
      yearlyKm: 12000,
      lastServiceDate: DateTime(2026, 5, 1),
      lastServiceKm: 40000,
      lastInspectionDate: DateTime(2025, 3, 2),
      registrationDate: DateTime(2021, 3, 2),
    );
    final geri = VehicleProfile.fromJson(yeni.toJson());
    expect(
      [
        geri.yearlyKm,
        geri.lastServiceDate,
        geri.lastServiceKm,
        geri.lastInspectionDate,
        geri.registrationDate,
      ],
      [12000, DateTime(2026, 5, 1), 40000, DateTime(2025, 3, 2), DateTime(2021, 3, 2)],
    );
    expect(geri.withReminder(yearlyKm: 12000).lastServiceDate, isNull);
  });

  test('bakim ve muayene yapildi kaydi', () async {
    final c = container();
    await c.read(garageProvider.future);
    await c.read(garageProvider.notifier).add(vehicle('a', km: 61000));
    await c.read(garageProvider.notifier).markServiceDone('a', DateTime(2026, 12, 5));
    await c.read(garageProvider.notifier).markInspectionDone('a', DateTime(2026, 12, 6));
    final v = c.read(garageProvider).value!.vehicles.single;
    expect(
      [v.lastServiceDate, v.lastServiceKm, v.lastInspectionDate],
      [DateTime(2026, 12, 5), 61000, DateTime(2026, 12, 6)],
    );
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/features/reminders/reminder_calc.dart';
import 'package:projectalpha/features/reminders/reminder_scheduler.dart';

import '../../support/fakes.dart';
import 'reminder_calc_test.dart' show arac;

void main() {
  final now = DateTime(2026, 12, 1, 12);
  const aralik = {'renault-clio-5-15dci-100': ServiceInterval(km: 15000, months: 12)};

  test('bakim ve muayene icin once, gununde ve gecikince kurulur', () async {
    final s = FakeReminderScheduler();
    final v = arac(
      km: 51000,
      yearlyKm: 5000,
      lastServiceDate: DateTime(2026, 3, 1),
      lastServiceKm: 50000,
      lastInspectionDate: DateTime(2025, 6, 1),
    );
    await syncReminders(s, [v], aralik, now);
    expect(s.cancelAllCount, 1);
    final bakim = s.scheduled.where((e) => e.title.contains('Bakım')).toList();
    final muayene = s.scheduled.where((e) => e.title.contains('Muayene')).toList();
    expect(bakim.take(4).map((e) => e.at), [
      DateTime(2027, 1, 30, 10),
      DateTime(2027, 2, 22, 10),
      DateTime(2027, 3, 1, 10),
      DateTime(2027, 3, 8, 10),
    ]);
    expect(bakim.map((e) => e.title).take(4), [
      'Bakım zamanı yaklaşıyor',
      'Bakım zamanı yaklaşıyor',
      'Bakım zamanı geldi',
      'Bakım gecikti',
    ]);
    expect(muayene.take(3).map((e) => e.at), [
      DateTime(2027, 5, 2, 10),
      DateTime(2027, 5, 25, 10),
      DateTime(2027, 6, 1, 10),
    ]);
    expect(muayene[2].title, 'Muayene günü geldi');
    expect(muayene[3].title, 'Muayene süresi geçti');
    expect(s.scheduled.every((e) => e.payload == reminderPayload), isTrue);
    expect(s.scheduled.first.body, contains('Renault Clio 5'));
    expect(s.scheduled.map((e) => e.id).toSet(), hasLength(s.scheduled.length));
  });

  test('bilgisi eksik arac icin bildirim kurulmaz, gecmis zaman kurulmaz', () async {
    final s = FakeReminderScheduler();
    await syncReminders(s, [arac(), arac(lastInspectionDate: DateTime(2024, 12, 20))], aralik, now);
    // muayene 20.12.2026: 30 gün öncesi geçmişte kaldı, 7 gün öncesinden başlar
    expect(s.scheduled.first.at, DateTime(2026, 12, 13, 10));
    expect(s.scheduled.every((e) => e.title.startsWith('Muayene')), isTrue);
  });

  test('arac silinince yeniden senkronda bildirimi kalmaz', () async {
    final s = FakeReminderScheduler();
    final v = arac(lastInspectionDate: DateTime(2025, 6, 1));
    await syncReminders(s, [v], aralik, now);
    expect(s.scheduled, isNotEmpty);
    await syncReminders(s, [], aralik, now);
    expect(s.scheduled, isEmpty);
    expect(s.cancelAllCount, 2);
  });

  test('araliği bilinmeyen motor varsayilanla kurulur', () async {
    final s = FakeReminderScheduler();
    final v = arac(lastServiceDate: DateTime(2026, 6, 1));
    await syncReminders(s, [v], const {}, now);
    expect(s.scheduled.take(3).map((e) => e.at), [
      DateTime(2027, 5, 2, 10),
      DateTime(2027, 5, 25, 10),
      DateTime(2027, 6, 1, 10),
    ]);
  });

  test('kullanicinin araligi bildirim tarihini belirler', () async {
    final s = FakeReminderScheduler();
    final v = arac(lastServiceDate: DateTime(2026, 11, 1), intervalMonths: 6);
    await syncReminders(s, [v], aralik, now);
    expect(s.scheduled[2].at, DateTime(2027, 5, 1, 10));
  });

  test('cok aracta bildirim numaralari cakismaz', () async {
    final s = FakeReminderScheduler();
    final v = arac(lastServiceDate: DateTime(2026, 6, 1), lastInspectionDate: DateTime(2026, 6, 1));
    await syncReminders(s, [v, v, v], aralik, now);
    expect(s.scheduled.map((e) => e.id).toSet(), hasLength(s.scheduled.length));
  });
}

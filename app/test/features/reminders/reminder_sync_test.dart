import 'package:flutter_test/flutter_test.dart';
import 'package:projectalpha/features/reminders/reminder_calc.dart';
import 'package:projectalpha/features/reminders/reminder_scheduler.dart';

import '../../support/fakes.dart';
import 'reminder_calc_test.dart' show arac;

void main() {
  final now = DateTime(2026, 12, 1, 12);
  const aralik = {'renault-clio-5-15dci-100': ServiceInterval(km: 15000, months: 12)};

  test('bakim ve muayene icin 30 ve 7 gun once kurulur', () async {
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
    expect(s.scheduled.map((e) => e.at), [
      DateTime(2027, 1, 30, 10),
      DateTime(2027, 2, 22, 10),
      DateTime(2027, 5, 2, 10),
      DateTime(2027, 5, 25, 10),
    ]);
    expect(s.scheduled.every((e) => e.payload == reminderPayload), isTrue);
    expect(s.scheduled.first.body, contains('Renault Clio 5'));
    expect(s.scheduled.first.title, contains('Bakım'));
    expect(s.scheduled[2].title, contains('Muayene'));
    expect(s.scheduled.map((e) => e.id).toSet(), hasLength(4));
  });

  test('bilgisi eksik arac icin bildirim kurulmaz, gecmis zaman kurulmaz', () async {
    final s = FakeReminderScheduler();
    await syncReminders(s, [arac(), arac(lastInspectionDate: DateTime(2024, 12, 20))], aralik, now);
    // muayene 20.12.2026: 30 gün öncesi geçmişte kaldı, yalnız 7 gün öncesi kurulur
    expect(s.scheduled.map((e) => e.at), [DateTime(2026, 12, 13, 10)]);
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
    expect(s.scheduled.map((e) => e.at), [DateTime(2027, 5, 2, 10), DateTime(2027, 5, 25, 10)]);
  });
}

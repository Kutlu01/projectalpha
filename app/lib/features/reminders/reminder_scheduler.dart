import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../data/garage.dart';
import 'reminder_calc.dart';

/// Bildirime dokununca açılacak sayfa.
const reminderPayload = '/reminders';

/// Telefona yerel bildirim kuran katman. Testlerde sahtesi kullanılır.
abstract class ReminderScheduler {
  /// [onTap] bildirime dokunulunca (uygulama bildirimle açıldıysa da) payload ile çağrılır.
  Future<void> init(void Function(String payload) onTap);
  Future<bool> requestPermission();
  Future<void> cancelAll();
  Future<void> schedule(int id, DateTime at, String title, String body, String payload);
}

/// Bildirimsiz varsayılan (testler, desteklenmeyen platformlar).
class NoReminderScheduler implements ReminderScheduler {
  @override
  Future<void> init(void Function(String payload) onTap) async {}
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<void> cancelAll() async {}
  @override
  Future<void> schedule(int id, DateTime at, String title, String body, String payload) async {}
}

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) => NoReminderScheduler());

String _tarih(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Bütün hatırlatıcı bildirimlerini iptal edip garajdaki araçlara göre yeniden kurar.
/// [intervals]: motor slug'ı → bakım aralığı (yoksa varsayılan).
Future<void> syncReminders(
  ReminderScheduler s,
  List<VehicleProfile> vehicles,
  Map<String, ServiceInterval> intervals,
  DateTime now,
) async {
  await s.cancelAll();
  for (var i = 0; i < vehicles.length; i++) {
    final v = vehicles[i];
    final ad = '${v.brand} ${v.generation}';
    final bakim = serviceDue(v, intervals[v.engineSlug] ?? ServiceInterval.fallback, now);
    final muayene = inspectionDue(v);
    final kalan = ['1 ay', '1 hafta'];
    if (bakim != null) {
      final zamanlar = notifyTimes(bakim, now);
      final atlanan = 2 - zamanlar.length;
      for (var k = 0; k < zamanlar.length; k++) {
        await s.schedule(
          i * 10 + atlanan + k,
          zamanlar[k],
          'Bakım zamanı yaklaşıyor',
          '$ad: bakıma yaklaşık ${kalan[atlanan + k]} kaldı (${_tarih(bakim)}). Yapılacakları görmek için dokunun.',
          reminderPayload,
        );
      }
    }
    if (muayene != null) {
      final zamanlar = notifyTimes(muayene, now);
      final atlanan = 2 - zamanlar.length;
      for (var k = 0; k < zamanlar.length; k++) {
        await s.schedule(
          i * 10 + 2 + atlanan + k,
          zamanlar[k],
          'Muayene zamanı yaklaşıyor',
          '$ad: araç muayenesine ${kalan[atlanan + k]} kaldı (${_tarih(muayene)}). Randevu almayı unutmayın.',
          reminderPayload,
        );
      }
    }
  }
}

/// flutter_local_notifications ile Android/iOS yerel bildirimleri. Saat dilimi Europe/Istanbul.
class LocalReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'hatirlaticilar',
      'Hatırlatıcılar',
      channelDescription: 'Bakım ve muayene hatırlatmaları',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  @override
  Future<void> init(void Function(String payload) onTap) async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      onDidReceiveNotificationResponse: (r) {
        final p = r.payload;
        if (p != null) onTap(p);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final p = launch?.notificationResponse?.payload;
    if ((launch?.didNotificationLaunchApp ?? false) && p != null) onTap(p);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> requestPermission() async => await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<void> schedule(int id, DateTime at, String title, String body, String payload) =>
      _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime(tz.local, at.year, at.month, at.day, at.hour, at.minute),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
        payload: payload,
      );
}

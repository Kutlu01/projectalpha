import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/garage.dart';
import '../../data/providers.dart';
import 'reminder_calc.dart';
import 'reminder_scheduler.dart';

/// Motorun bakım aralığı: önbellekteki (ya da indirilen) paketten; alınamazsa varsayılan.
final serviceIntervalProvider = FutureProvider.family<ServiceInterval, String>((ref, engineSlug) async {
  try {
    final repo = await ref.watch(contentRepositoryProvider.future);
    return serviceIntervalFrom((await repo.loadBundle(engineSlug)).specs);
  } on Object {
    return ServiceInterval.fallback;
  }
});

/// Dokunulan bildirimin açacağı sayfa; uygulama kökü dinler ve oraya gider.
final reminderTapProvider = NotifierProvider<ReminderTap, String?>(ReminderTap.new);

class ReminderTap extends Notifier<String?> {
  @override
  String? build() => null;

  void open(String payload) => state = payload;

  /// Aynı sayfayı açan ikinci bildirim de dinleyiciye ulaşır.
  @override
  bool updateShouldNotify(String? previous, String? next) => true;
}

/// Bildirim sistemini başlatır. Hatırlatıcılar bu bitmeden kurulmaz.
final reminderInitProvider = FutureProvider<void>((ref) async {
  try {
    await ref.read(reminderSchedulerProvider).init(ref.read(reminderTapProvider.notifier).open);
  } on Object catch (e) {
    debugPrint('Bildirimler başlatılamadı: $e');
  }
});

/// Garaj her değiştiğinde bütün hatırlatıcı bildirimlerini yeniden kurar. Uygulama kökünde izlenir.
final reminderSyncProvider = Provider<void>((ref) {
  var surum = 0;
  ref.listen<AsyncValue<GarageState>>(garageProvider, (_, next) async {
    final vehicles = next.value?.vehicles;
    if (vehicles == null) return;
    final benim = ++surum;
    await ref.read(reminderInitProvider.future);
    final intervals = <String, ServiceInterval>{};
    for (final slug in {for (final v in vehicles) v.engineSlug}) {
      intervals[slug] = await ref.read(serviceIntervalProvider(slug).future);
    }
    if (benim != surum) return; // daha yeni bir değişiklik geldi
    final s = ref.read(reminderSchedulerProvider);
    try {
      await syncReminders(s, vehicles, intervals, DateTime.now());
      if (vehicles.isNotEmpty) await _ilkIzin(s);
    } on Object catch (e) {
      debugPrint('Hatırlatıcılar kurulamadı: $e');
    }
  }, fireImmediately: true);
});

/// Garajda araç olduğunda bildirim iznini bir kez ister.
Future<void> _ilkIzin(ReminderScheduler s) async {
  const k = 'notification_asked_v1';
  final p = await SharedPreferences.getInstance();
  if (p.getBool(k) ?? false) return;
  await p.setBool(k, true);
  await s.requestPermission();
}

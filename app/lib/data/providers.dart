import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../core/models/catalog.dart';
import '../core/models/vehicle_bundle.dart';
import 'content_api.dart';
import 'content_repository.dart';
import 'content_store.dart';
import 'garage.dart';
import 'settings_store.dart';

final settingsStoreProvider = Provider<SettingsStore>((ref) => SettingsStore());

final contentApiProvider = Provider<ContentApi>(
  (ref) =>
      AppConfig.hasBackend ? SupabaseContentApi(Supabase.instance.client) : const UnconfiguredContentApi(),
);

final contentDirProvider = FutureProvider<Directory>((ref) async {
  final base = await getApplicationSupportDirectory();
  return Directory('${base.path}/content');
});

final contentRepositoryProvider = FutureProvider<ContentRepository>(
  (ref) async => ContentRepository(
    ref.watch(contentApiProvider),
    ContentStore(await ref.watch(contentDirProvider.future)),
    bundledCatalog: () async =>
        jsonDecode(await rootBundle.loadString('assets/catalog.json', cache: false)) as Map<String, dynamic>,
  ),
);

final catalogProvider = FutureProvider<Catalog>(
  (ref) async => (await ref.watch(contentRepositoryProvider.future)).loadCatalog(),
);

final agreementAcceptedProvider = AsyncNotifierProvider<AgreementAccepted, bool>(AgreementAccepted.new);

class AgreementAccepted extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => ref.watch(settingsStoreProvider).agreementAccepted();

  Future<void> accept() async {
    await ref.read(settingsStoreProvider).acceptAgreement();
    state = const AsyncData(true);
  }
}

final garageStoreProvider = Provider<GarageStore>((ref) => GarageStore());

final garageProvider = AsyncNotifierProvider<Garage, GarageState>(Garage.new);

class Garage extends AsyncNotifier<GarageState> {
  @override
  Future<GarageState> build() => ref.watch(garageStoreProvider).load();

  Future<void> _pending = Future.value();

  /// Değişiklikler sırayla uygulanır: her biri bir öncekinin sonucundan başlar, eş zamanlı
  /// çağrılar birbirinin güncellemesini kaybettirmez. Kayıt başarısızsa durum değişmez ve hata
  /// çağırana iletilir.
  Future<void> _mutate(GarageState Function(GarageState s) change) {
    final run = _pending.then((_) async {
      final next = change(state.value ?? const GarageState());
      await ref.read(garageStoreProvider).save(next);
      state = AsyncData(next);
    });
    _pending = run.then((_) {}, onError: (_) {});
    return run;
  }

  /// Aracı ekler ve aktif yapar.
  Future<void> add(VehicleProfile v) =>
      _mutate((s) => GarageState(vehicles: [...s.vehicles.where((e) => e.id != v.id), v], activeId: v.id));

  /// Yedekteki araçları ekler; garajda aynı araç varsa yedekteki hali geçerli olur, diğer araçlar kalır.
  Future<void> restore(GarageState backup) => _mutate((s) {
    final ids = {for (final v in backup.vehicles) v.id};
    return GarageState(
      vehicles: [...s.vehicles.where((v) => !ids.contains(v.id)), ...backup.vehicles],
      activeId: backup.active?.id ?? s.activeId,
    );
  });

  /// Aracı siler; aktif araç silinirse ilk kalan araç aktif olur.
  Future<void> remove(String id) => _mutate((s) {
    final rest = s.vehicles.where((e) => e.id != id).toList(growable: false);
    final activeId = s.activeId == id || !rest.any((e) => e.id == s.activeId)
        ? (rest.isEmpty ? null : rest.first.id)
        : s.activeId;
    return GarageState(vehicles: rest, activeId: activeId);
  });

  Future<void> setActive(String id) =>
      _mutate((s) => s.vehicles.any((e) => e.id == id) ? GarageState(vehicles: s.vehicles, activeId: id) : s);

  Future<void> _update(String id, VehicleProfile Function(VehicleProfile v) f) => _mutate(
    (s) => GarageState(vehicles: [for (final v in s.vehicles) v.id == id ? f(v) : v], activeId: s.activeId),
  );

  Future<void> updateReminderInfo(
    String id, {
    int? yearlyKm,
    DateTime? lastServiceDate,
    int? lastServiceKm,
    DateTime? lastInspectionDate,
    DateTime? registrationDate,
    int? serviceIntervalKm,
    int? serviceIntervalMonths,
  }) => _update(
    id,
    (v) => v.withReminder(
      yearlyKm: yearlyKm,
      lastServiceDate: lastServiceDate,
      lastServiceKm: lastServiceKm,
      lastInspectionDate: lastInspectionDate,
      registrationDate: registrationDate,
      serviceIntervalKm: serviceIntervalKm,
      serviceIntervalMonths: serviceIntervalMonths,
    ),
  );

  /// Son bakımı [today] olarak kaydeder; km verilmezse aracın güncel km'si yazılır.
  Future<void> markServiceDone(String id, DateTime today, {int? km}) => _update(
    id,
    (v) => v.copyWith(
      lastServiceDate: DateTime(today.year, today.month, today.day),
      lastServiceKm: km ?? v.km,
    ),
  );

  /// Son muayeneyi [today] olarak kaydeder.
  Future<void> markInspectionDone(String id, DateTime today) =>
      _update(id, (v) => v.copyWith(lastInspectionDate: DateTime(today.year, today.month, today.day)));

  /// Muayene aralığını belirler: ticari araç ve kamyonet her yıl, hususi otomobil 3, sonra 2 yılda bir.
  Future<void> setCommercial(String id, bool commercial) =>
      _update(id, (v) => v.copyWith(commercial: commercial));

  Future<void> updateKm(String id, int km) => _mutate(
    (s) => GarageState(
      vehicles: [
        for (final v in s.vehicles) v.id == id ? v.copyWith(km: km, kmUpdatedAt: DateTime.now()) : v,
      ],
      activeId: s.activeId,
    ),
  );
}

/// Aktif araç; garaj yüklenmediyse ya da boşsa `null`.
final activeVehicleProvider = Provider<VehicleProfile?>((ref) => ref.watch(garageProvider).value?.active);

/// Aktif aracın içerik paketi; araç yoksa `null`.
final bundleProvider = FutureProvider<VehicleBundle?>((ref) async {
  final slug = ref.watch(activeVehicleProvider.select((v) => v?.engineSlug));
  if (slug == null) return null;
  return (await ref.watch(contentRepositoryProvider.future)).loadBundle(slug);
});

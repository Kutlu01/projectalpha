import 'dart:io';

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

  Future<void> _set(GarageState next) async {
    await ref.read(garageStoreProvider).save(next);
    state = AsyncData(next);
  }

  GarageState get _current => state.value ?? const GarageState();

  /// Aracı ekler ve aktif yapar.
  Future<void> add(VehicleProfile v) async {
    final s = _current;
    await _set(GarageState(vehicles: [...s.vehicles.where((e) => e.id != v.id), v], activeId: v.id));
  }

  /// Aracı siler; aktif araç silinirse ilk kalan araç aktif olur.
  Future<void> remove(String id) async {
    final s = _current;
    final rest = s.vehicles.where((e) => e.id != id).toList(growable: false);
    final activeId = s.activeId == id || !rest.any((e) => e.id == s.activeId)
        ? (rest.isEmpty ? null : rest.first.id)
        : s.activeId;
    await _set(GarageState(vehicles: rest, activeId: activeId));
  }

  Future<void> setActive(String id) async {
    final s = _current;
    if (!s.vehicles.any((e) => e.id == id)) return;
    await _set(GarageState(vehicles: s.vehicles, activeId: id));
  }

  Future<void> updateKm(String id, int km) async {
    final s = _current;
    await _set(
      GarageState(
        vehicles: [
          for (final v in s.vehicles) v.id == id ? v.copyWith(km: km, kmUpdatedAt: DateTime.now()) : v,
        ],
        activeId: s.activeId,
      ),
    );
  }
}

/// Aktif araç; garaj yüklenmediyse ya da boşsa `null`.
final activeVehicleProvider = Provider<VehicleProfile?>((ref) => ref.watch(garageProvider).value?.active);

/// Aktif aracın içerik paketi; araç yoksa `null`.
final bundleProvider = FutureProvider<VehicleBundle?>((ref) async {
  final slug = ref.watch(activeVehicleProvider.select((v) => v?.engineSlug));
  if (slug == null) return null;
  return (await ref.watch(contentRepositoryProvider.future)).loadBundle(slug);
});

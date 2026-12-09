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
import 'settings_store.dart';

final settingsStoreProvider = Provider<SettingsStore>((ref) => SettingsStore());

final contentApiProvider = Provider<ContentApi>((ref) => AppConfig.hasBackend
    ? SupabaseContentApi(Supabase.instance.client)
    : const UnconfiguredContentApi());

final contentDirProvider = FutureProvider<Directory>((ref) async {
  final base = await getApplicationSupportDirectory();
  return Directory('${base.path}/content');
});

final contentRepositoryProvider = FutureProvider<ContentRepository>((ref) async =>
    ContentRepository(ref.watch(contentApiProvider), ContentStore(await ref.watch(contentDirProvider.future))));

final catalogProvider = FutureProvider<Catalog>(
    (ref) async => (await ref.watch(contentRepositoryProvider.future)).loadCatalog());

final disclaimerAcceptedProvider =
    AsyncNotifierProvider<DisclaimerAccepted, bool>(DisclaimerAccepted.new);

class DisclaimerAccepted extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => ref.watch(settingsStoreProvider).disclaimerAccepted();

  Future<void> accept() async {
    await ref.read(settingsStoreProvider).acceptDisclaimer();
    state = const AsyncData(true);
  }
}

final selectedEngineProvider = AsyncNotifierProvider<SelectedEngine, String?>(SelectedEngine.new);

class SelectedEngine extends AsyncNotifier<String?> {
  @override
  Future<String?> build() => ref.watch(settingsStoreProvider).selectedEngine();

  Future<void> select(String? slug) async {
    await ref.read(settingsStoreProvider).setSelectedEngine(slug);
    state = AsyncData(slug);
  }
}

/// Seçili motorun içerik paketi; motor seçilmemişse `null`.
final bundleProvider = FutureProvider<VehicleBundle?>((ref) async {
  final slug = await ref.watch(selectedEngineProvider.future);
  if (slug == null) return null;
  return (await ref.watch(contentRepositoryProvider.future)).loadBundle(slug);
});

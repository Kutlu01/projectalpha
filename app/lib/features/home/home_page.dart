import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/vehicle_bundle.dart';
import '../../data/content_repository.dart';
import '../../data/providers.dart';
import '../ads/ads_service.dart';
import '../ads/banner_slot.dart';
import '../common/retry_view.dart';

const _categoryIcons = <String, IconData>{
  'oil': Icons.oil_barrel_outlined,
  'warning': Icons.warning_amber_outlined,
  'screen': Icons.tv_outlined,
  'tire': Icons.tire_repair_outlined,
  'info': Icons.info_outline,
  'search': Icons.search,
  'wrench': Icons.build_outlined,
};

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(bundleProvider, (_, next) {
      // Seçili motor sunucudan kaldırılmışsa seçimi temizle; yönlendirici araç seçimine götürür.
      if (next.error is EngineNotFoundException) {
        final v = ref.read(activeVehicleProvider);
        if (v != null) ref.read(garageProvider.notifier).remove(v.id);
      }
    });
    final bundle = ref.watch(bundleProvider);
    final ads = ref.watch(adsServiceProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(bundle.value?.vehicle.title ?? ''),
        actions: [
          IconButton(
            tooltip: 'Aracı değiştir',
            icon: const Icon(Icons.swap_horiz),
            onPressed: () => context.push('/vehicle/add'),
          ),
          ListenableBuilder(
            listenable: ads,
            builder: (context, _) => ads.privacyOptionsRequired
                ? PopupMenuButton<void>(
                    tooltip: 'Diğer',
                    itemBuilder: (_) => [
                      PopupMenuItem(onTap: ads.showPrivacyOptions, child: const Text('Reklam tercihleri')),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      bottomNavigationBar: const BannerSlot(),
      body: bundle.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => RetryView(onRetry: () => ref.invalidate(bundleProvider)),
        data: (b) => b == null ? const SizedBox.shrink() : _CategoryGrid(bundle: b),
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.bundle});

  final VehicleBundle bundle;

  @override
  Widget build(BuildContext context) {
    final categories = [...bundle.categories]..sort((a, b) => a.sort.compareTo(b.sort));
    return GridView.count(
      padding: const EdgeInsets.all(16),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.3,
      children: [
        for (final c in categories)
          Card(
            key: Key('category-${c.slug}'),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(const SnackBar(content: Text('Yakında'))),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(_categoryIcons[c.icon] ?? Icons.folder_outlined, size: 32),
                    const SizedBox(height: 8),
                    Text(c.name, textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

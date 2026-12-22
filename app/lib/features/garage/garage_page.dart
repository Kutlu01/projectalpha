import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/garage.dart';
import '../../data/providers.dart';
import '../../ui/plate_badge.dart';
import '../../ui/vehicle_silhouette.dart';
import 'backup.dart';

/// "Araçlarım": kayıtlı araçlar; dokununca aktif olur, Sil ile kaldırılır.
class GaragePage extends ConsumerWidget {
  const GaragePage({super.key});

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, VehicleProfile v) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bu aracı silmek istiyor musunuz?'),
        content: Text('${v.title}\nKilometre ve plaka bilgisi de silinir.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil')),
        ],
      ),
    );
    // Son araç silinirse yönlendirici araç ekleme ekranına götürür.
    if (ok == true) await ref.read(garageProvider.notifier).remove(v.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final garage = ref.watch(garageProvider).value ?? const GarageState();
    final activeId = garage.active?.id;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Araçlarım'),
        actions: [
          PopupMenuButton<void>(
            tooltip: 'Yedekleme',
            icon: const Icon(Icons.save_alt),
            itemBuilder: (_) => [
              PopupMenuItem(onTap: () => saveBackup(context, ref), child: const Text('Yedeği kaydet')),
              PopupMenuItem(
                onTap: () => restoreBackup(context, ref),
                child: const Text('Yedekten geri yükle'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/vehicle/add'),
        icon: const Icon(Icons.add),
        label: const Text('Araç ekle'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: garage.vehicles.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final v = garage.vehicles[i];
          final active = v.id == activeId;
          return Card(
            shape: active
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: scheme.primary, width: 1.5),
                  )
                : null,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () async {
                await ref.read(garageProvider.notifier).setActive(v.id);
                if (context.mounted) context.go('/');
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
                child: Row(
                  children: [
                    VehicleSilhouette(bodyType: v.bodyType, height: 36, hero: false),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(v.title, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 2),
                          Text(v.subtitle, style: TextStyle(color: scheme.onSurfaceVariant)),
                          if (v.plate != null || active) const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (v.plate != null) PlateBadge(plate: v.plate!),
                              if (active)
                                Chip(
                                  label: const Text('Aktif'),
                                  avatar: Icon(Icons.check_circle, size: 18, color: scheme.primary),
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sil',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _confirmDelete(context, ref, v),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

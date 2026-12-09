import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/catalog.dart';
import '../../data/garage.dart';
import '../../data/providers.dart';
import '../common/retry_view.dart';

/// Marka → Model → Nesil → Motor sırasıyla araç seçimi. Geri tuşu bir üst seviyeye döner.
class VehicleSelectPage extends ConsumerStatefulWidget {
  const VehicleSelectPage({super.key});

  @override
  ConsumerState<VehicleSelectPage> createState() => _VehicleSelectPageState();
}

class _VehicleSelectPageState extends ConsumerState<VehicleSelectPage> {
  BrandNode? _brand;
  ModelNode? _model;
  GenerationNode? _generation;

  int get _depth => _generation != null
      ? 3
      : _model != null
      ? 2
      : _brand != null
      ? 1
      : 0;

  void _up() => setState(() {
    if (_generation != null) {
      _generation = null;
    } else if (_model != null) {
      _model = null;
    } else {
      _brand = null;
    }
  });

  Future<void> _choose(EngineRef engine) async {
    // Geçici: Task 6'da araç ekleme ekranıyla değiştirilecek.
    await ref
        .read(garageProvider.notifier)
        .add(
          VehicleProfile(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            engineSlug: engine.slug,
            brand: _brand!.name,
            model: _model!.name,
            generation: _generation!.name,
            year: _generation!.yearFrom,
            engineName: engine.displayName,
            bodyType: _generation!.bodyTypes.firstOrNull ?? 'hatchback',
            km: 0,
            kmUpdatedAt: DateTime.now(),
          ),
        );
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    return PopScope(
      canPop: _depth == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _up();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Aracınızı seçin'),
          leading: _depth > 0 ? BackButton(onPressed: _up) : null,
        ),
        body: catalog.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => RetryView(onRetry: () => ref.invalidate(catalogProvider)),
          data: (c) => _list(c),
        ),
      ),
    );
  }

  Widget _list(Catalog c) {
    final List<(String, String?, VoidCallback)> rows = switch (_depth) {
      0 => [for (final b in c.brands) (b.name, null, () => setState(() => _brand = b))],
      1 => [for (final m in _brand!.models) (m.name, null, () => setState(() => _model = m))],
      2 => [
        for (final g in _model!.generations) (g.name, g.yearLabel, () => setState(() => _generation = g)),
      ],
      _ => [for (final e in _generation!.engines) (e.displayName, e.transmission, () => _choose(e))],
    };
    if (rows.isEmpty) return const Center(child: Text('Bu seviyede kayıt yok.'));
    return ListView(
      children: [
        for (final (title, subtitle, onTap) in rows)
          ListTile(
            title: Text(title),
            subtitle: subtitle == null ? null : Text(subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: onTap,
          ),
      ],
    );
  }
}

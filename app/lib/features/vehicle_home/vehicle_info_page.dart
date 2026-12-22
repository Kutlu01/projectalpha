import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/vehicle_bundle.dart';
import '../../core/vehicle_labels.dart';
import '../../data/providers.dart';
import '../common/retry_view.dart';

/// Gösterilen teknik değerler, ekrandaki sırasıyla. Burada olmayan anahtar gösterilmez.
const _teknik = {
  'lastik_olcusu': 'Lastik ölçüsü',
  'yakit_deposu': 'Yakıt deposu',
  'tork': 'Tork',
  'batarya_net': 'Kullanılabilir batarya',
  'wltp_menzil': 'Menzil (WLTP)',
  'dc_sarj_maks': 'En yüksek DC şarj gücü',
  'yag_viskozite': 'Yağ viskozitesi',
  'yag_onay': 'Yağ onayı',
  'yag_miktari': 'Yağ miktarı',
  'yag_filtresi': 'Yağ filtresi',
  'bakim_araligi_km': 'Bakım aralığı (km)',
  'bakim_araligi_ay': 'Bakım aralığı (ay)',
};

/// Aktif aracın motor ve teknik bilgileri.
class VehicleInfoPage extends ConsumerWidget {
  const VehicleInfoPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundle = ref.watch(bundleProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Araç bilgileri')),
      body: switch (bundle) {
        AsyncData(:final value) when value != null => _Info(bundle: value, year: ref.watch(activeVehicleProvider)?.year),
        AsyncError(:final error) => RetryView(error: error, onRetry: () => ref.invalidate(bundleProvider)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.bundle, required this.year});

  final VehicleBundle bundle;
  final int? year;

  @override
  Widget build(BuildContext context) {
    final v = bundle.vehicle;
    final e = v.engine;
    final specs = {for (final s in bundle.specs) s.key: s};
    final teknik = [
      for (final MapEntry(key: k, value: ad) in _teknik.entries)
        if (specs[k] case final s?) (ad, [s.value, ?s.unit].join(' ')),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _Kart([
          ('Araç', '${v.brand} ${v.generation}'),
          if (year != null) ('Model yılı', '$year'),
          ('Motor', e.displayName),
          if (e.powerHp != null) ('Güç', '${e.powerHp} hp'),
          if (fuelLabel(e.fuel) case final f?) ('Yakıt', f),
          if (transmissionLabel(e.transmission) case final t?) ('Şanzıman', t),
        ]),
        if (teknik.isNotEmpty) ...[
          const SizedBox(height: 14),
          _Kart(teknik),
          const SizedBox(height: 14),
          Text(
            'Değerler donanıma göre değişebilir. Lastik için sürücü kapısının yanındaki etikete, '
            'diğerleri için aracın kullanım kılavuzuna bakın.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

class _Kart extends StatelessWidget {
  const _Kart(this.rows);

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      children: [
        for (final (ad, deger) in rows)
          ListTile(
            title: Text(ad),
            trailing: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.5),
              child: Text(
                deger,
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    ),
  );
}

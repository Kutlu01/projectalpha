import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/km.dart';
import '../../data/content_repository.dart';
import '../../data/garage.dart';
import '../../data/providers.dart';
import '../../ui/plate_badge.dart';
import '../../ui/theme.dart';
import '../../ui/vehicle_silhouette.dart';
import '../ads/ads_service.dart';
import '../common/retry_view.dart';
import 'km_update_dialog.dart';

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Aktif aracın ana ekranı: silüet, araç bilgisi, plaka, km ve Tamir/Bakım tuşları.
class VehicleHomePage extends ConsumerWidget {
  const VehicleHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicle = ref.watch(activeVehicleProvider);
    final bundle = ref.watch(bundleProvider);
    final ads = ref.watch(adsServiceProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('ProjectAlpha', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Araçlarım',
            icon: const Icon(Icons.garage_outlined),
            onPressed: () => context.push('/garage'),
          ),
          ListenableBuilder(
            listenable: ads,
            builder: (context, _) => PopupMenuButton<void>(
              tooltip: 'Diğer',
              itemBuilder: (_) => [
                PopupMenuItem(onTap: () => context.push('/about'), child: const Text('Hakkında')),
                if (ads.privacyOptionsRequired)
                  PopupMenuItem(onTap: ads.showPrivacyOptions, child: const Text('Reklam tercihleri')),
              ],
            ),
          ),
        ],
      ),
      // Araç silinirken (yönlendirici araç eklemeye geçene kadar) boş gövde.
      body: vehicle == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                _VehicleCard(vehicle: vehicle),
                const SizedBox(height: 20),
                switch (bundle) {
                  AsyncError(:final error) when error is EngineNotFoundException => _EngineGone(
                    vehicle: vehicle,
                  ),
                  AsyncError(:final error) => RetryView(error: error, onRetry: () => ref.invalidate(bundleProvider)),
                  AsyncData(:final value) when value != null => const _SectionButtons(),
                  _ => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                },
                const SizedBox(height: 14),
                Card(
                  key: const Key('reminders-button'),
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(Icons.notifications_outlined),
                    title: const Text('Hatırlatıcılar', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Bakım ve muayene zamanı'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/reminders'),
                  ),
                ),
              ],
            ),
    );
  }
}

class _VehicleCard extends ConsumerWidget {
  const _VehicleCard({required this.vehicle});

  final VehicleProfile vehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
        child: Column(
          children: [
            VehicleSilhouette(bodyType: vehicle.bodyType, height: 110),
            const SizedBox(height: 18),
            Text(
              vehicle.title,
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text('${vehicle.year} model', style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
            if (vehicle.plate != null) ...[const SizedBox(height: 14), PlateBadge(plate: vehicle.plate!)],
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.speed_outlined, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatKm(vehicle.km),
                        style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Son güncelleme: ${_date(vehicle.kmUpdatedAt)}',
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final km = await KmUpdateDialog.show(context, vehicle.km);
                    if (km != null) await ref.read(garageProvider.notifier).updateKm(vehicle.id, km);
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Güncelle'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionButtons extends StatelessWidget {
  const _SectionButtons();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(
          child: _BigButton(
            key: Key('section-tamir'),
            section: 'tamir',
            title: 'Tamir',
            subtitle: 'Arıza, ışıklar, onarım',
            icon: Icons.build_circle_outlined,
            colors: [Color(0xFFDBEAFE), Color(0xFFBFDBFE)],
            ink: Color(0xFF1E3A8A),
          ),
        ),
        SizedBox(width: 14),
        Expanded(
          child: _BigButton(
            key: Key('section-bakim'),
            section: 'bakim',
            title: 'Bakım',
            subtitle: 'Periyodik kontroller',
            icon: Icons.event_available_outlined,
            colors: [Color(0xFFDCFCE7), Color(0xFFBBF7D0)],
            ink: Color(0xFF14532D),
          ),
        ),
      ],
    );
  }
}

/// Gradyanlı büyük tuş; basılıyken hafifçe küçülür.
class _BigButton extends StatefulWidget {
  const _BigButton({
    super.key,
    required this.section,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    required this.ink,
  });

  final String section;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
  final Color ink;

  @override
  State<_BigButton> createState() => _BigButtonState();
}

class _BigButtonState extends State<_BigButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(bigButtonRadius);
    return AnimatedScale(
      scale: _down ? 0.97 : 1,
      duration: const Duration(milliseconds: 120),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: widget.colors,
            ),
          ),
          child: InkWell(
            borderRadius: radius,
            onHighlightChanged: (v) => setState(() => _down = v),
            onTap: () => context.push('/section/${widget.section}'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(widget.icon, size: 36, color: widget.ink),
                  const SizedBox(height: 22),
                  Text(
                    widget.title,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: widget.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.subtitle,
                    style: TextStyle(fontSize: 13, color: widget.ink.withValues(alpha: 0.8), height: 1.3),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EngineGone extends ConsumerWidget {
  const _EngineGone({required this.vehicle});

  final VehicleProfile vehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(Icons.info_outline, size: 36),
            const SizedBox(height: 10),
            const Text('Bu aracın içeriği artık mevcut değil.', textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              'Aracı silip yeniden ekleyebilirsiniz.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            FilledButton.tonal(
              onPressed: () => ref.read(garageProvider.notifier).remove(vehicle.id),
              child: const Text('Aracı sil'),
            ),
          ],
        ),
      ),
    );
  }
}

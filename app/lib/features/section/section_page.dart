import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/vehicle_bundle.dart';
import '../../data/providers.dart';
import '../../ui/risk_badge.dart';
import '../ads/banner_slot.dart';
import '../common/retry_view.dart';
import '../tamir/diagnosis_page.dart';
import '../tamir/warning_light_page.dart';

/// İçeriği rehber yerine özel listeyle gösterilen sekmeler.
Widget? specialTab(String categorySlug) => switch (categorySlug) {
  'tamir-uyari-isiklari' => const WarningLightList(),
  'tamir-ariza-tespiti' => const SymptomList(),
  _ => null,
};

/// Tamir ya da Bakım bölümü: kategori sekmeleri ve rehber kartları.
class SectionPage extends ConsumerWidget {
  const SectionPage({super.key, required this.section, this.initialTab});

  final String section;

  /// Açılışta seçili olacak kategori; yoksa ilk sekme.
  final String? initialTab;

  String get _title => section == 'bakim' ? 'Bakım' : 'Tamir';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundle = ref.watch(bundleProvider);
    return switch (bundle) {
      AsyncData(:final value) when value != null => _tabs(context, value),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(title: Text(_title)),
        body: RetryView(error: error, onRetry: () => ref.invalidate(bundleProvider)),
      ),
      _ => Scaffold(
        appBar: AppBar(title: Text(_title)),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }

  Widget _tabs(BuildContext context, VehicleBundle bundle) {
    final categories = bundle.categoriesIn(section);
    final ilk = categories.indexWhere((c) => c.slug == initialTab);
    return DefaultTabController(
      length: categories.length,
      initialIndex: ilk < 0 ? 0 : ilk,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_title),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final c in categories) Tab(text: c.name)],
          ),
        ),
        bottomNavigationBar: const BannerSlot(),
        body: TabBarView(
          children: [
            for (final c in categories) specialTab(c.slug) ?? _GuideList(guides: bundle.guidesIn(c.slug)),
          ],
        ),
      ),
    );
  }
}

class _GuideList extends StatelessWidget {
  const _GuideList({required this.guides});

  final List<Guide> guides;

  @override
  Widget build(BuildContext context) {
    if (guides.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.hourglass_empty_rounded, size: 40, color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 12),
              const Text('Bu bölüm için içerik hazırlanıyor.', textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: guides.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) => GuideCard(guide: guides[i]),
    );
  }
}

class GuideCard extends StatelessWidget {
  const GuideCard({super.key, required this.guide});

  final Guide guide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/guide/${guide.slug}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: RiskBadge(difficulty: guide.difficulty, compact: true),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(guide.title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      guide.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant, height: 1.4),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _MiniChip(icon: Icons.schedule, label: '${guide.durationMin} dk'),
                        RiskBadge(difficulty: guide.difficulty),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: scheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(label, style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    );
  }
}

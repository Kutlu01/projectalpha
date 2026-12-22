import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/models/vehicle_bundle.dart';
import '../../data/providers.dart';
import '../../ui/readable_text.dart';
import '../../ui/risk_badge.dart';
import '../../ui/step_visual.dart';
import '../common/retry_view.dart';

/// İşlem sayfası: risk, süre, güvenlik notu, gerekenler ve görselli adımlar.
class GuidePage extends ConsumerWidget {
  const GuidePage({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundle = ref.watch(bundleProvider);
    return Scaffold(
      appBar: AppBar(),
      body: switch (bundle) {
        AsyncData(:final value) => switch (value?.guides.where((g) => g.slug == slug).firstOrNull) {
          final Guide g => _GuideBody(guide: g),
          null => const Center(child: Text('Rehber bulunamadı.')),
        },
        AsyncError(:final error) => RetryView(error: error, onRetry: () => ref.invalidate(bundleProvider)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _GuideBody extends StatelessWidget {
  const _GuideBody({required this.guide});

  final Guide guide;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final notes = guide.safetyNotes;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Text(guide.title, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800, height: 1.2)),
        const SizedBox(height: 8),
        Text(guide.summary, style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant, height: 1.45)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            RiskBadge(difficulty: guide.difficulty),
            Chip(avatar: const Icon(Icons.schedule, size: 18), label: Text('${guide.durationMin} dk')),
            Chip(
              avatar: Icon(guide.diyAllowed ? Icons.handyman_outlined : Icons.engineering_outlined, size: 18),
              label: Text(guide.diyAllowed ? 'Kendin yapabilirsin' : 'Ustaya bırak'),
            ),
          ],
        ),
        if (notes != null && notes.isNotEmpty) ...[const SizedBox(height: 16), _SafetyBox(text: notes)],
        if (guide.tools.isNotEmpty || guide.parts.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Gerekenler', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in guide.tools)
                Chip(avatar: const Icon(Icons.construction_outlined, size: 18), label: Text(t.name)),
              for (final p in guide.parts)
                Chip(
                  avatar: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: Text([p.partType, p.spec, if (p.quantity != null) p.quantity!].join(' · ')),
                ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        Text('Adımlar', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        for (final s in guide.steps) ...[_StepCard(guideSlug: guide.slug, step: s), const SizedBox(height: 14)],
      ],
    );
  }
}

class _SafetyBox extends StatelessWidget {
  const _SafetyBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF9C3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEAB308)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.health_and_safety_outlined, color: Color(0xFF854D0E)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Güvenlik',
                  style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF713F12)),
                ),
                const SizedBox(height: 4),
                Text(text, style: const TextStyle(color: Color(0xFF713F12), height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.guideSlug, required this.step});

  final String guideSlug;
  final GuideStep step;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warning = step.warning;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: scheme.primary,
                  child: Text(
                    '${step.stepNo}',
                    style: TextStyle(color: scheme.onPrimary, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    step.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            StepVisual(
              media: step.media,
              supabaseUrl: AppConfig.supabaseUrl,
              guideSlug: guideSlug,
              stepNo: step.stepNo,
            ),
            const SizedBox(height: 12),
            ReadableText(step.bodyMd),
            if (warning != null && warning.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(10),
                  border: const Border(left: BorderSide(color: Color(0xFFDC2626), width: 4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Color(0xFFB91C1C), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        warning,
                        style: const TextStyle(color: Color(0xFF7F1D1D), fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

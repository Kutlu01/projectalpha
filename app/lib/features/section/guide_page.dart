import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/models/vehicle_bundle.dart';
import '../../data/guide_progress.dart';
import '../../data/providers.dart';
import '../../ui/readable_text.dart';
import '../../ui/risk_badge.dart';
import '../../ui/step_visual.dart';
import '../../ui/theme.dart';
import '../common/retry_view.dart';
import '../common/save_error.dart';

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

class _GuideBody extends ConsumerWidget {
  const _GuideBody({required this.guide});

  final Guide guide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final notes = guide.safetyNotes;
    final key = GuideProgress.keyFor(ref.watch(activeVehicleProvider)?.id ?? '', guide.slug);
    final done = ref.watch(guideProgressProvider).value?[key]?.steps ?? const <int>{};
    final tamam = guide.steps.where((s) => done.contains(s.stepNo)).length;
    Future<void> kaydet(Future<void> Function(GuideProgress) is_) async {
      try {
        await is_(ref.read(guideProgressProvider.notifier));
      } on Object {
        if (context.mounted) showSaveError(context);
      }
    }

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
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Adımlar', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  if (guide.steps.isNotEmpty)
                    Text(
                      '$tamam / ${guide.steps.length} adım tamam',
                      style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            if (tamam > 0) TextButton(onPressed: () => kaydet((p) => p.reset(key)), child: const Text('Sıfırla')),
          ],
        ),
        const SizedBox(height: 10),
        for (final s in guide.steps) ...[
          _StepCard(
            guideSlug: guide.slug,
            step: s,
            done: done.contains(s.stepNo),
            onToggle: () => kaydet((p) => p.toggle(key, s.stepNo)),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

class _SafetyBox extends StatelessWidget {
  const _SafetyBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = NoticeColors.safety(Theme.of(context).brightness);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.health_and_safety_outlined, color: c.text),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Güvenlik',
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.text),
                ),
                const SizedBox(height: 4),
                Text(text, style: TextStyle(color: c.text, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.guideSlug, required this.step, required this.done, required this.onToggle});

  final String guideSlug;
  final GuideStep step;
  final bool done;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warning = step.warning;
    final danger = NoticeColors.danger(Theme.of(context).brightness);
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
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: done ? scheme.onSurfaceVariant : null,
                    ),
                  ),
                ),
                Checkbox(
                  key: Key('step-done-${step.stepNo}'),
                  value: done,
                  semanticLabel: '${step.stepNo}. adım tamam',
                  onChanged: (_) => onToggle(),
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
                  color: danger.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border(left: BorderSide(color: danger.border, width: 4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded, color: danger.text, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        warning,
                        style: TextStyle(color: danger.text, fontWeight: FontWeight.w600),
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

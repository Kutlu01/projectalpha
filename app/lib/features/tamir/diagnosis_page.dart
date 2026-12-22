import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/km.dart';
import '../../core/models/vehicle_bundle.dart';
import '../../data/garage.dart';
import '../../data/providers.dart';
import '../../ui/readable_text.dart';
import '../common/retry_view.dart';
import '../common/share_text.dart';

/// Arıza tespiti sekmesi: belirti listesi.
class SymptomList extends ConsumerWidget {
  const SymptomList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final symptoms = ref.watch(bundleProvider).value?.symptoms ?? const <Symptom>[];
    if (symptoms.isEmpty) return const Center(child: Text('Bu bölüm için içerik hazırlanıyor.'));
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: symptoms.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Text(
            'Belirtiyi seçin, birkaç soruyla ne yapmanız gerektiğini bulalım.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          );
        }
        final s = symptoms[i - 1];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: const CircleAvatar(child: Icon(Icons.manage_search)),
            title: Text(s.title),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/diagnosis/${s.slug}'),
          ),
        );
      },
    );
  }
}

/// Soru-cevap arıza akışı; yaprakta sonuç, gerekirse ustaya yönlendirme ve söylenecekler.
class DiagnosisPage extends ConsumerWidget {
  const DiagnosisPage({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundle = ref.watch(bundleProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Arıza tespiti')),
      body: switch (bundle) {
        AsyncData(:final value) => switch (value?.symptoms.where((s) => s.slug == slug).firstOrNull) {
          final Symptom s when s.nodes.any((n) => n.parentId == null) => _Flow(symptom: s),
          _ => const Center(child: Text('Belirti bulunamadı.')),
        },
        AsyncError(:final error) => RetryView(error: error, onRetry: () => ref.invalidate(bundleProvider)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// Ustaya gönderilecek metin. Plaka bilerek yazılmaz.
String handoverText(Symptom symptom, List<DiagNode> path, VehicleProfile? vehicle) => [
  if (vehicle != null) ...['${vehicle.title} (${vehicle.year})', formatKm(vehicle.km), ''],
  'Şikâyet: ${symptom.title}',
  for (var i = 1; i < path.length; i++) '${path[i - 1].question ?? ''} ${path[i].answerLabel ?? ''}'.trim(),
  '',
  'Ustaya söylenecekler:',
  for (final h in symptom.handover) '- ${h.label}',
].join('\n');

class _Flow extends ConsumerStatefulWidget {
  const _Flow({required this.symptom});

  final Symptom symptom;

  @override
  ConsumerState<_Flow> createState() => _FlowState();
}

class _FlowState extends ConsumerState<_Flow> {
  /// Kökten bulunulan soruya kadar geçilen düğümler.
  late List<DiagNode> _path = [_root];

  DiagNode get _node => _path.last;

  DiagNode get _root => widget.symptom.nodes.firstWhere((n) => n.parentId == null);

  List<DiagNode> _children(DiagNode n) =>
      widget.symptom.nodes.where((c) => c.parentId == n.id).toList()
        ..sort((a, b) => a.sort.compareTo(b.sort));

  Future<void> _share() async {
    try {
      await ref.read(shareTextProvider)(handoverText(widget.symptom, _path, ref.read(activeVehicleProvider)));
    } on Object catch (e) {
      debugPrint('Paylaşılamadı: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Paylaşım açılamadı.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final children = _children(_node);
    final leaf = children.isEmpty;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: ListView(
        key: ValueKey(_node.id),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Text(
            widget.symptom.title,
            style: text.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(height: 8),
          if (!leaf) ...[
            Text(
              _node.question ?? '',
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25),
            ),
            const SizedBox(height: 20),
            for (final c in children) ...[
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => setState(() => _path = [..._path, c]),
                child: Text(c.answerLabel ?? '', style: const TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 10),
            ],
          ] else
            ..._result(context),
          if (_path.length > 1) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () => setState(() => _path = _path.sublist(0, _path.length - 1)),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Önceki soru'),
                ),
                TextButton.icon(
                  onPressed: () => setState(() => _path = [_root]),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Baştan başla'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _result(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final guide = _node.resultGuide;
    return [
      if (_node.escalate) ...[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: const Color(0xFFDC2626), borderRadius: BorderRadius.circular(16)),
          child: const Row(
            children: [
              Icon(Icons.engineering_outlined, color: Colors.white, size: 28),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Ustaya gidin',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (_node.checkText != null) ReadableText(_node.checkText!),
      if (guide != null) ...[
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => context.push('/guide/$guide'),
          icon: const Icon(Icons.menu_book_outlined),
          label: const Text('Rehberi aç'),
        ),
      ],
      if (widget.symptom.handover.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text(
          _node.escalate ? 'Ustaya söyleyecekleriniz' : 'Ustaya giderseniz söyleyin',
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              for (final h in widget.symptom.handover)
                ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: Text(h.label),
                  subtitle: h.hint == null ? null : Text(h.hint!),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _share,
          icon: const Icon(Icons.share_outlined),
          label: const Text('Listeyi paylaş'),
        ),
      ],
    ];
  }
}

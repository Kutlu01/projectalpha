import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/vehicle_bundle.dart';
import '../../data/providers.dart';
import '../../ui/readable_text.dart';
import '../common/retry_view.dart';

const _colorOrder = ['kirmizi', 'sari', 'yesil', 'mavi'];

Color lightColor(String c) => switch (c) {
  'kirmizi' => const Color(0xFFDC2626),
  'sari' => const Color(0xFFEAB308),
  'yesil' => const Color(0xFF16A34A),
  _ => const Color(0xFF2563EB),
};

String _groupTitle(String c) => switch (c) {
  'kirmizi' => 'Kırmızı · Hemen durun',
  'sari' => 'Sarı · Dikkat',
  'yesil' => 'Yeşil · Bilgi',
  _ => 'Mavi · Bilgi',
};

int _rank(String c) {
  final i = _colorOrder.indexOf(c);
  return i < 0 ? _colorOrder.length : i;
}

class _LightIcon extends StatelessWidget {
  const _LightIcon({required this.color, this.size = 40});

  final String color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = lightColor(color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        shape: BoxShape.circle,
        border: Border.all(color: c, width: 2),
      ),
      child: Icon(Icons.emergency_outlined, color: c, size: size * 0.55),
    );
  }
}

/// Uyarı ışıkları listesi: kırmızı → sarı → yeşil/mavi gruplar, grup içinde önem sırası.
class WarningLightList extends ConsumerWidget {
  const WarningLightList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lights = [...?ref.watch(bundleProvider).value?.warningLights]
      ..sort((a, b) {
        final r = _rank(a.color).compareTo(_rank(b.color));
        return r != 0 ? r : b.severity.compareTo(a.severity);
      });
    if (lights.isEmpty) return const Center(child: Text('Bu bölüm için içerik hazırlanıyor.'));
    final children = <Widget>[];
    String? group;
    for (final l in lights) {
      if (l.color != group) {
        group = l.color;
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text(
              _groupTitle(l.color),
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: lightColor(l.color), fontWeight: FontWeight.w800, letterSpacing: 0.3),
            ),
          ),
        );
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: _LightIcon(color: l.color),
              title: Text(l.name),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/light/${l.isoCode}'),
            ),
          ),
        ),
      );
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: children);
  }
}

/// Uyarı ışığı detayı. Bu ekranda reklam gösterilmez.
class WarningLightPage extends ConsumerWidget {
  const WarningLightPage({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundle = ref.watch(bundleProvider);
    return Scaffold(
      appBar: AppBar(),
      body: switch (bundle) {
        AsyncData(:final value) => switch (value?.warningLights.where((l) => l.isoCode == code).firstOrNull) {
          final WarningLight l => _LightBody(light: l),
          null => const Center(child: Text('Uyarı ışığı bulunamadı.')),
        },
        AsyncError() => RetryView(onRetry: () => ref.invalidate(bundleProvider)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _LightBody extends StatelessWidget {
  const _LightBody({required this.light});

  final WarningLight light;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final stop = !light.canDrive;
    final bandColor = stop ? const Color(0xFFDC2626) : const Color(0xFFEAB308);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Center(child: _LightIcon(color: light.color, size: 84)),
        const SizedBox(height: 16),
        Text(
          light.name,
          textAlign: TextAlign.center,
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: bandColor, borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: [
              Icon(
                stop ? Icons.do_not_disturb_on_outlined : Icons.warning_amber_rounded,
                color: stop ? Colors.white : const Color(0xFF422006),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  stop ? 'Sürmeye devam etmeyin' : 'Dikkatli sürebilirsiniz',
                  style: TextStyle(
                    color: stop ? Colors.white : const Color(0xFF422006),
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Ne anlama gelir?', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        ReadableText(light.meaning),
        const SizedBox(height: 20),
        Text('Ne yapmalıyım?', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        ReadableText(light.whatToDo),
        if (light.notes.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Bu araç için notlar', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final n in light.notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(padding: EdgeInsets.only(top: 6), child: Icon(Icons.circle, size: 8)),
                  const SizedBox(width: 10),
                  Expanded(child: ReadableText(n)),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

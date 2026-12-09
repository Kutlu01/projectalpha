import 'package:material_ui/material_ui.dart';

/// Zorluk (1–3) → risk rengi ve etiketi.
({Color color, String label}) riskOf(int difficulty) => switch (difficulty) {
  <= 1 => (color: const Color(0xFF16A34A), label: 'Risksiz'),
  2 => (color: const Color(0xFFEAB308), label: 'Dikkat'),
  _ => (color: const Color(0xFFDC2626), label: 'Riskli · Ustaya bırak'),
};

/// Yeşil/sarı/kırmızı risk rozeti. [compact] ise yalnızca nokta görünür, etiket ekran okuyucuya kalır.
class RiskBadge extends StatelessWidget {
  const RiskBadge({super.key, required this.difficulty, this.compact = false});

  final int difficulty;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final r = riskOf(difficulty);
    final dot = Container(
      key: const Key('risk-dot'),
      width: compact ? 14 : 10,
      height: compact ? 14 : 10,
      decoration: BoxDecoration(
        color: r.color,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: r.color.withValues(alpha: 0.35), blurRadius: 6)],
      ),
    );
    if (compact) {
      return Semantics(
        label: r.label,
        child: ExcludeSemantics(child: dot),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: r.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          dot,
          const SizedBox(width: 6),
          Text(
            r.label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

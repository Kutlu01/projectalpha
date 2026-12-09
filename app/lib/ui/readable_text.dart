import 'package:material_ui/material_ui.dart';

/// Okunaklı paragraf: büyük yazı, geniş satır aralığı; `**kalın**` işaretleri kalın yazılır.
class ReadableText extends StatelessWidget {
  const ReadableText(this.md, {super.key});

  final String md;

  static List<TextSpan> spans(String md) {
    final out = <TextSpan>[];
    final parts = md.split('**');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      // Tek sayıdaki parçalar iki ** arasında kalır; kapanmamış ** düz metin olarak kalır.
      final bold = i.isOdd && i < parts.length - 1;
      final text = i.isOdd && !bold ? '**${parts[i]}' : parts[i];
      out.add(
        TextSpan(
          text: text,
          style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null,
        ),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 17, height: 1.5);
    return Text.rich(TextSpan(style: base, children: spans(md)));
  }
}

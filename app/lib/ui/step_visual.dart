import 'package:flutter_svg/flutter_svg.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models/vehicle_bundle.dart';
import 'vehicle_silhouette.dart';

/// Adım görseli: Lottie animasyonu, SVG ya da fotoğraf. Medya yoksa ya da yüklenemezse
/// yavaşça nefes alan silüetli bir yer tutucu gösterilir.
class StepVisual extends StatelessWidget {
  const StepVisual({super.key, required this.media, required this.supabaseUrl, this.height = 160});

  final MediaRef? media;
  final String supabaseUrl;
  final double height;

  @override
  Widget build(BuildContext context) {
    final m = media;
    if (m == null || supabaseUrl.isEmpty) return PlaceholderAnimation(height: height);
    final url = '$supabaseUrl/storage/v1/object/public/media/${m.path}';
    Widget fallback(BuildContext _, Object _, StackTrace? _) => PlaceholderAnimation(height: height);
    final child = switch (m.kind) {
      'lottie' => Lottie.network(url, height: height, errorBuilder: fallback),
      'svg' => SvgPicture.network(url, height: height, errorBuilder: fallback),
      _ => Image.network(url, height: height, fit: BoxFit.cover, errorBuilder: fallback),
    };
    return Semantics(
      label: m.altText,
      image: true,
      child: SizedBox(
        height: height,
        child: Center(child: child),
      ),
    );
  }
}

class PlaceholderAnimation extends StatefulWidget {
  const PlaceholderAnimation({super.key = const Key('step-placeholder'), this.height = 160});

  final double height;

  @override
  State<PlaceholderAnimation> createState() => _PlaceholderAnimationState();
}

class _PlaceholderAnimationState extends State<PlaceholderAnimation> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Erişilebilirlikte "animasyonları kapat" seçiliyse (ve testlerde) hareket etmez.
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.center,
      child: ScaleTransition(
        scale: Tween(begin: 0.97, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: Stack(
          alignment: Alignment.center,
          children: [
            VehicleSilhouette(
              bodyType: 'hatchback',
              height: widget.height * 0.55,
              color: scheme.outline,
              hero: false,
            ),
            CircleAvatar(
              radius: 20,
              backgroundColor: scheme.primaryContainer,
              child: Icon(Icons.build_rounded, color: scheme.onPrimaryContainer, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

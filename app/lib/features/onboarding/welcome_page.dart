import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/vehicle_silhouette.dart';

/// İlk açılış ekranı: silüet, kısa tanıtım ve "Başla".
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> with SingleTickerProviderStateMixin {
  static const _items = 4;
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600 + 120 * _items),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Öğeler 120 ms arayla aşağıdan yukarı kayarak belirir.
  Widget _enter(int i, Widget child) {
    final total = _c.duration!.inMilliseconds;
    final start = 120 * i / total;
    final a = CurvedAnimation(
      parent: _c,
      curve: Interval(start, (start + 600 / total).clamp(0, 1), curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.15), end: Offset.zero).animate(a),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(
                scheme.primary.withValues(alpha: 0.16),
                Theme.of(context).scaffoldBackgroundColor,
              ),
              Theme.of(context).scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // İçerik kaydırılabilir, "Başla" altta sabit: büyük yazı boyutunda da tuş ekranda kalır.
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _enter(0, const VehicleSilhouette(bodyType: 'hatchback', height: 120)),
                            const SizedBox(height: 40),
                            _enter(
                              1,
                              Text(
                                'Aracını tanı, bakımını kendin yap',
                                style: text.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            _enter(
                              2,
                              Text(
                                'Basit bakım ve arıza rehberi. Riskli işler için ne zaman ustaya gitmen gerektiğini de söyler.',
                                style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant, height: 1.5),
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _enter(
                  3,
                  FilledButton(onPressed: () => context.push('/agreement'), child: const Text('Başla')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

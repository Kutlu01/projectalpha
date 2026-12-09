import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/providers.dart';
import 'features/home/home_page.dart';
import 'features/onboarding/disclaimer_page.dart';
import 'features/vehicle_select/vehicle_select_page.dart';

/// Yönlendirme kuralları: feragatname onaylanmadıysa /disclaimer, motor seçilmediyse /vehicle.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(disclaimerAcceptedProvider, (_, _) => refresh.value++);
  ref.listen(selectedEngineProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final accepted = ref.read(disclaimerAcceptedProvider);
      final engine = ref.read(selectedEngineProvider);
      final loc = state.matchedLocation;
      if (accepted.isLoading || engine.isLoading) return loc == '/splash' ? null : '/splash';
      if (accepted.value != true) return loc == '/disclaimer' ? null : '/disclaimer';
      if (engine.value == null) return loc == '/vehicle' ? null : '/vehicle';
      if (loc == '/splash' || loc == '/disclaimer') return '/';
      return null;
    },
    routes: [
      GoRoute(
          path: '/splash',
          builder: (_, _) => const Scaffold(body: Center(child: CircularProgressIndicator()))),
      GoRoute(path: '/disclaimer', builder: (_, _) => const DisclaimerPage()),
      GoRoute(path: '/vehicle', builder: (_, _) => const VehicleSelectPage()),
      GoRoute(path: '/', builder: (_, _) => const HomePage()),
    ],
  );
});

class ProjectAlphaApp extends ConsumerWidget {
  const ProjectAlphaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'ProjectAlpha',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1F6FEB), useMaterial3: true),
      routerConfig: ref.watch(routerProvider),
    );
  }
}

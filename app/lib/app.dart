import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/providers.dart';
import 'features/home/home_page.dart';
import 'features/onboarding/disclaimer_page.dart';
import 'features/vehicle_select/vehicle_select_page.dart';
import 'ui/theme.dart';

/// Yönlendirme kuralları: feragatname onaylanmadıysa /disclaimer, motor seçilmediyse /vehicle.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(agreementAcceptedProvider, (_, _) => refresh.value++);
  ref.listen(garageProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final accepted = ref.read(agreementAcceptedProvider);
      final engine = ref.read(garageProvider);
      final loc = state.matchedLocation;
      if (accepted.isLoading || engine.isLoading) return loc == '/splash' ? null : '/splash';
      if (accepted.value != true) return loc == '/disclaimer' ? null : '/disclaimer';
      if (engine.value?.active == null) return loc == '/vehicle' ? null : '/vehicle';
      if (loc == '/splash' || loc == '/disclaimer') return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) => const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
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
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ThemeMode.system,
      routerConfig: ref.watch(routerProvider),
    );
  }
}

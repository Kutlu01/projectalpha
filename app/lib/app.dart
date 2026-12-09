import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/providers.dart';
import 'features/onboarding/agreement_page.dart';
import 'features/onboarding/welcome_page.dart';
import 'features/section/guide_page.dart';
import 'features/section/section_page.dart';
import 'features/tamir/diagnosis_page.dart';
import 'features/tamir/warning_light_page.dart';
import 'features/vehicle_home/vehicle_home_page.dart';
import 'features/garage/garage_page.dart';
import 'features/garage/vehicle_add_page.dart';
import 'ui/theme.dart';

const _onboarding = {'/welcome', '/agreement'};

/// Yönlendirme: ayarlar yüklenirken /splash; sözleşme onaylanmadıysa yalnızca karşılama ve sözleşme;
/// garaj boşsa araç ekleme; aksi halde istenen rota (karşılama/sözleşme/splash → ana ekran).
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(agreementAcceptedProvider, (_, _) => refresh.value++);
  ref.listen(
    garageProvider.select((g) => (g.isLoading, g.value?.vehicles.isEmpty)),
    (_, _) => refresh.value++,
  );
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final accepted = ref.read(agreementAcceptedProvider);
      final garage = ref.read(garageProvider);
      final loc = state.matchedLocation;
      if (accepted.isLoading || garage.isLoading) return loc == '/splash' ? null : '/splash';
      if (accepted.value != true) return _onboarding.contains(loc) ? null : '/welcome';
      if (garage.value?.active == null) return loc == '/vehicle/add' ? null : '/vehicle/add';
      if (loc == '/splash' || _onboarding.contains(loc)) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) => const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomePage()),
      GoRoute(path: '/agreement', builder: (_, _) => const AgreementPage()),
      GoRoute(path: '/vehicle/add', builder: (_, _) => const VehicleAddPage()),
      GoRoute(path: '/garage', builder: (_, _) => const GaragePage()),
      GoRoute(path: '/', builder: (_, _) => const VehicleHomePage()),
      GoRoute(
        path: '/section/:section',
        builder: (_, s) => SectionPage(section: s.pathParameters['section']!),
      ),
      GoRoute(
        path: '/guide/:slug',
        builder: (_, s) => GuidePage(slug: s.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/light/:code',
        builder: (_, s) => WarningLightPage(code: s.pathParameters['code']!),
      ),
      GoRoute(
        path: '/diagnosis/:slug',
        builder: (_, s) => DiagnosisPage(slug: s.pathParameters['slug']!),
      ),
    ],
  );
});

class ProjectAlphaApp extends ConsumerWidget {
  const ProjectAlphaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'ProjectAlpha',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ThemeMode.system,
      routerConfig: ref.watch(routerProvider),
    );
  }
}

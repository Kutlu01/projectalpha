import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/providers.dart';
import 'features/onboarding/agreement_page.dart';
import 'features/onboarding/welcome_page.dart';
import 'features/search/search_page.dart';
import 'features/section/guide_page.dart';
import 'features/section/section_page.dart';
import 'features/tamir/diagnosis_page.dart';
import 'features/tamir/warning_light_page.dart';
import 'features/vehicle_home/vehicle_home_page.dart';
import 'features/vehicle_home/vehicle_info_page.dart';
import 'features/garage/garage_page.dart';
import 'features/garage/vehicle_add_page.dart';
import 'features/reminders/reminder_service.dart';
import 'features/about/about_page.dart';
import 'features/reminders/reminders_page.dart';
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
      // Yüklenirken istenen sayfa (ör. bildirimden /reminders) "to" ile saklanır, sonra oraya dönülür.
      if (accepted.isLoading || garage.isLoading) {
        return loc == '/splash' ? null : Uri(path: '/splash', queryParameters: {'to': state.uri.toString()}).toString();
      }
      if (accepted.value != true) return _onboarding.contains(loc) ? null : '/welcome';
      if (garage.value?.active == null) return loc == '/vehicle/add' ? null : '/vehicle/add';
      if (loc == '/splash') {
        final to = state.uri.queryParameters['to'];
        return to != null && to.startsWith('/') && to != '/splash' && !_onboarding.contains(to) ? to : '/';
      }
      if (_onboarding.contains(loc)) return '/';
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
      GoRoute(
        path: '/',
        builder: (_, _) => const VehicleHomePage(),
        routes: [GoRoute(path: 'reminders', builder: (_, _) => const RemindersPage())],
      ),
      GoRoute(
        path: '/section/:section',
        builder: (_, s) => SectionPage(section: s.pathParameters['section']!, initialTab: s.uri.queryParameters['tab']),
      ),
      GoRoute(
        path: '/guide/:slug',
        builder: (_, s) => GuidePage(slug: s.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/light/:code',
        builder: (_, s) => WarningLightPage(code: s.pathParameters['code']!),
      ),
      GoRoute(path: '/search', builder: (_, _) => const SearchPage()),
      GoRoute(path: '/vehicle-info', builder: (_, _) => const VehicleInfoPage()),
      GoRoute(path: '/about', builder: (_, _) => const AboutPage()),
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
    // Bildirime dokununca ana sayfanın üstünde açılır; geri tuşu uygulamadan çıkarmaz.
    ref.listen(reminderTapProvider, (_, payload) {
      if (payload != null) ref.read(routerProvider).go(payload);
    });
    ref.watch(reminderSyncProvider);
    return MaterialApp.router(
      title: 'ProjectAlpha',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ThemeMode.system,
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}

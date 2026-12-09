import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final _router = GoRouter(routes: [
  GoRoute(path: '/', builder: (context, state) => const Placeholder()),
]);

class ProjectAlphaApp extends ConsumerWidget {
  const ProjectAlphaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'ProjectAlpha',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1F6FEB), useMaterial3: true),
      routerConfig: _router,
    );
  }
}

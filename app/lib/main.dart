import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.hasBackend) {
    await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabasePublishableKey);
  }
  // Otomatik yeniden deneme kapalı: hata durumunda kullanıcı "Tekrar dene" ile kendisi dener.
  runApp(ProviderScope(retry: (_, _) => null, child: const ProjectAlphaApp()));
}

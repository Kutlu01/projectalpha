import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config.dart';
import 'features/ads/ads_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.hasBackend) {
    await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabasePublishableKey);
  }
  // Otomatik yeniden deneme kapalı: hata durumunda kullanıcı "Tekrar dene" ile kendisi dener.
  final ads = GoogleAdsService();
  runApp(ProviderScope(
    retry: (_, _) => null,
    overrides: [adsServiceProvider.overrideWithValue(ads)],
    child: const ProjectAlphaApp(),
  ));
  // Onay formu ve reklam SDK'sı açılışı bekletmeden arka planda başlatılır.
  unawaited(ads.init());
}

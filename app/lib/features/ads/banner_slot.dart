import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'ads_service.dart';

/// Ekranın altındaki reklam alanı. Araç ana ekranında ve içerik listelerinde kullanılır;
/// karşılama, sözleşme, araç ekleme ve uyarı ışığı detay ekranlarında kullanılmaz.
class BannerSlot extends ConsumerWidget {
  const BannerSlot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ads = ref.watch(adsServiceProvider);
    return ListenableBuilder(
      listenable: ads,
      builder: (context, _) => ads.canShowAds
          ? SafeArea(
              top: false,
              child: Center(key: const Key('banner'), heightFactor: 1, child: ads.buildBanner()),
            )
          : const SizedBox.shrink(),
    );
  }
}

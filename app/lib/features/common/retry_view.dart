import 'package:material_ui/material_ui.dart';

import '../../data/content_repository.dart';

/// İçerik indirilemediğinde ve önbellekte de yokken gösterilen görünüm. İnternet yoksa bunu, internet varken
/// sunucu yanıt vermiyorsa onu söyler.
class RetryView extends StatelessWidget {
  const RetryView({super.key, required this.error, required this.onRetry});

  final Object error;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final offline = error is OfflineNoCacheException;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(offline ? Icons.wifi_off : Icons.cloud_off, size: 48),
            const SizedBox(height: 12),
            Text(offline ? 'İnternet bağlantısı gerekiyor' : 'Sunucuya ulaşılamıyor', textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              offline
                  ? 'İlk kullanımda içerik indirilir. Sonrasında internetsiz de çalışır.'
                  : 'İnternetiniz çalışıyorsa sorun bizim tarafımızda. Birkaç dakika sonra tekrar deneyin.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Tekrar dene')),
          ],
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

/// İnternet yokken ve önbellekte içerik yokken gösterilen görünüm.
class RetryView extends StatelessWidget {
  const RetryView({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 48),
            const SizedBox(height: 12),
            const Text('İnternet bağlantısı gerekiyor', textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              'İlk kullanımda içerik indirilir. Sonrasında internetsiz de çalışır.',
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

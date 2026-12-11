import 'package:material_ui/material_ui.dart';

/// Uygulama hakkında bilgi ve açık veri kümelerinin atıfları.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Hakkında')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('ProjectAlpha', style: t.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'Aracınızın bakımı ve basit arızaları için rehber. Bilgiler genel amaçlıdır; '
            'aracınızın kullanım kılavuzu ve yetkili servis her zaman önce gelir.',
          ),
          const SizedBox(height: 24),
          Text('Veri kaynakları', style: t.titleMedium),
          const SizedBox(height: 8),
          // ODbL-1.0 atfı: tools/kaynak-veri/LISANSLAR.md
          const SelectableText(
            'Araç ve motor teknik verilerinin bir bölümü gor3a/vehicle-makes-models açık veri kümesinden '
            'yararlanılarak hazırlanmıştır (ODbL-1.0).\n'
            'https://github.com/gor3a/vehicle-makes-models\n'
            'https://opendatacommons.org/licenses/odbl/1-0/',
          ),
          const SizedBox(height: 12),
          const SelectableText(
            'Arıza kodu bilgilerinde foerbsnavi/OBDex (CC0-1.0) veri kümesinden yararlanılmıştır.\n'
            'https://github.com/foerbsnavi/OBDex',
          ),
          const SizedBox(height: 12),
          // CC-BY 4.0 ve CDLA-Permissive-2.0 atıfları: tools/kaynak-veri/LISANSLAR.md
          const SelectableText(
            'Binek ve hafif ticari araç kataloğu ve eşleştirme verilerinde vehiclesdb (CC-BY 4.0) '
            'kaynağından yararlanılmıştır.\n'
            'https://github.com/vehiclesdb/vehiclesdb',
          ),
          const SizedBox(height: 12),
          const SelectableText(
            'Elektrikli araç batarya, şarj ve menzil verilerinde open-ev-data (CDLA-Permissive-2.0) '
            'veri kümesinden yararlanılmıştır.\n'
            'https://github.com/open-ev-data/open-ev-data-dataset',
          ),
          const SizedBox(height: 24),
          TextButton(
            onPressed: () => showLicensePage(context: context, applicationName: 'ProjectAlpha'),
            child: const Text('Açık kaynak lisansları'),
          ),
        ],
      ),
    );
  }
}

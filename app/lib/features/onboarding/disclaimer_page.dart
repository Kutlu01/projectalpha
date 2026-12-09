import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';

const disclaimerItems = [
  'Bu uygulamadaki rehberler genel bilgi amaçlıdır. Aracınızın kullanım kılavuzu ve yetkili servisin önerileri her zaman önceliklidir.',
  'Her rehberdeki güvenlik uyarılarına uyun. Emin olmadığınız ya da "Ustaya bırak" olarak işaretlenen işlemleri bir ustaya yaptırın.',
  'Uygulamadaki bilgilere dayanarak yaptığınız işlemlerin sorumluluğu size aittir.',
  'Bu uygulama hiçbir araç üreticisiyle bağlantılı değildir; marka ve model adları yalnızca aracı tanımlamak için kullanılır.',
];

class DisclaimerPage extends ConsumerWidget {
  const DisclaimerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Başlamadan önce')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final item in disclaimerItems)
                    ListTile(leading: const Icon(Icons.info_outline), title: Text(item)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => ref.read(agreementAcceptedProvider.notifier).accept(),
                  child: const Text('Okudum, kabul ediyorum'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

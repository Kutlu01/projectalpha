import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../common/save_error.dart';

const agreementItems = [
  'Bu uygulamadaki rehberler genel bilgi amaçlıdır. Aracınızın kullanım kılavuzu ve yetkili servisin önerileri her zaman önceliklidir.',
  'Her rehberdeki güvenlik uyarılarına uyun. Emin olmadığınız ya da "Ustaya bırak" olarak işaretlenen işlemleri bir ustaya yaptırın.',
  'Uygulamadaki bilgilere dayanarak yaptığınız işlemlerin sorumluluğu size aittir.',
  'Bu uygulama hiçbir araç üreticisiyle bağlantılı değildir; marka ve model adları yalnızca aracı tanımlamak için kullanılır.',
  'Plaka ve kilometre bilgilerim yalnızca bu cihazda saklanır.',
];

/// Kullanıcı sözleşmesi: her madde tek tek işaretlenmeden onay verilemez.
class AgreementPage extends ConsumerStatefulWidget {
  const AgreementPage({super.key});

  @override
  ConsumerState<AgreementPage> createState() => _AgreementPageState();
}

class _AgreementPageState extends ConsumerState<AgreementPage> {
  final _checked = List.filled(agreementItems.length, false);

  bool get _all => _checked.every((c) => c);

  Future<void> _accept() async {
    try {
      await ref.read(agreementAcceptedProvider.notifier).accept();
    } on Object {
      if (mounted) showSaveError(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Kullanıcı sözleşmesi')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                'Devam etmek için her maddeyi okuyup işaretleyin.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
            Expanded(
              // Yalnızca 5 madde: hepsi tek seferde kurulur (tembel liste gerekmez).
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  children: [
                    for (var i = 0; i < agreementItems.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      CheckboxListTile(
                        value: _checked[i],
                        onChanged: (v) => setState(() => _checked[i] = v ?? false),
                        controlAffinity: ListTileControlAffinity.leading,
                        tileColor: _checked[i]
                            ? scheme.primaryContainer.withValues(alpha: 0.45)
                            : scheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: _checked[i] ? scheme.primary : scheme.outlineVariant),
                        ),
                        title: Text(agreementItems[i], style: const TextStyle(height: 1.4)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                // Onay kaydedilince yönlendirici araç ekleme ekranına götürür.
                onPressed: _all ? _accept : null,
                child: const Text('Tümünü onaylıyorum'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

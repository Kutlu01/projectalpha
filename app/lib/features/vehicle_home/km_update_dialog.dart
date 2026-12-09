import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/km.dart';

/// Kilometre güncelleme diyaloğu; geçerli değer girilince yeni km'yi döner.
class KmUpdateDialog extends StatefulWidget {
  const KmUpdateDialog({super.key, required this.current});

  final int current;

  static Future<int?> show(BuildContext context, int current) => showDialog<int>(
    context: context,
    builder: (_) => KmUpdateDialog(current: current),
  );

  @override
  State<KmUpdateDialog> createState() => _KmUpdateDialogState();
}

class _KmUpdateDialogState extends State<KmUpdateDialog> {
  late final _c = TextEditingController(text: formatKm(widget.current).replaceAll(' km', ''));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final km = parseKm(_c.text);
    return AlertDialog(
      title: const Text('Kilometreyi güncelle'),
      content: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9., ]'))],
        decoration: InputDecoration(
          labelText: 'Kilometre',
          suffixText: 'km',
          errorText: _c.text.isNotEmpty && km == null ? 'Geçerli bir kilometre girin' : null,
        ),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: km == null ? null : () => Navigator.pop(context, km),
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}

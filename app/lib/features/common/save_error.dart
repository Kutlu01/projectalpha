import 'package:material_ui/material_ui.dart';

/// Cihaza yazma başarısız olduğunda gösterilen kısa uyarı.
void showSaveError(BuildContext context) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(const SnackBar(content: Text('Kaydedilemedi. Lütfen tekrar deneyin.')));

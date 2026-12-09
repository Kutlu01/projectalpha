import 'package:material_ui/material_ui.dart';

/// Tamir ya da Bakım bölümü.
class SectionPage extends StatelessWidget {
  const SectionPage({super.key, required this.section});

  final String section;

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: Text(section == 'bakim' ? 'Bakım' : 'Tamir')));
  }
}

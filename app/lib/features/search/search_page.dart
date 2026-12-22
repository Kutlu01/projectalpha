import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/vehicle_bundle.dart';
import '../../core/tr_text.dart';
import '../../data/providers.dart';
import '../../ui/warning_light_icon.dart';

typedef _Sonuc = ({Widget leading, String title, String kind, String route});

/// Aktif aracın rehberlerinde, uyarı ışıklarında ve belirtilerinde arama. Önce adı eşleşenler gelir.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  String _query = '';

  List<_Sonuc> _search(VehicleBundle b) {
    final ad = <_Sonuc>[];
    final aciklama = <_Sonuc>[];
    void ekle(String title, String text, _Sonuc s) {
      if (matchesTr(title, _query)) {
        ad.add(s);
      } else if (matchesTr('$title $text', _query)) {
        aciklama.add(s);
      }
    }

    for (final g in b.guides) {
      ekle(g.title, g.summary, (
        leading: const CircleAvatar(child: Icon(Icons.menu_book_outlined)),
        title: g.title,
        kind: 'Rehber',
        route: '/guide/${g.slug}',
      ));
    }
    for (final l in b.warningLights) {
      ekle(l.name, l.meaning, (
        leading: WarningLightIcon(isoCode: l.isoCode, color: l.color, media: l.media),
        title: l.name,
        kind: 'Uyarı ışığı',
        route: '/light/${l.isoCode}',
      ));
    }
    for (final s in b.symptoms) {
      ekle(s.title, '', (
        leading: const CircleAvatar(child: Icon(Icons.manage_search)),
        title: s.title,
        kind: 'Arıza tespiti',
        route: '/diagnosis/${s.slug}',
      ));
    }
    return [...ad, ...aciklama];
  }

  @override
  Widget build(BuildContext context) {
    final bundle = ref.watch(bundleProvider).value;
    final results = bundle == null || _query.trim().isEmpty ? null : _search(bundle);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Rehber, ışık ya da belirti ara',
            filled: false,
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      body: switch (results) {
        null => const _Mesaj('Örneğin: yağ, fren, akü, lastik'),
        [] => const _Mesaj('Sonuç yok'),
        final r => ListView.builder(
          itemCount: r.length,
          itemBuilder: (context, i) => ListTile(
            leading: r[i].leading,
            title: Text(r[i].title),
            subtitle: Text(r[i].kind),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(r[i].route),
          ),
        ),
      },
    );
  }
}

class _Mesaj extends StatelessWidget {
  const _Mesaj(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}

import 'package:material_ui/material_ui.dart';

import '../../core/tr_text.dart';

typedef PickerItem<T> = ({T value, String label, String? detail});

/// Dokununca alttan liste açan seçim alanı. [searchHint] verilirse listenin üstünde arama kutusu olur.
class PickerField<T extends Object> extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.icon,
    required this.items,
    required this.value,
    required this.onSelected,
    this.enabled = true,
    this.searchHint,
  });

  final String label;
  final IconData icon;
  final List<PickerItem<T>> items;
  final T? value;
  final ValueChanged<T> onSelected;
  final bool enabled;
  final String? searchHint;

  Future<void> _open(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PickerSheet<T>(title: label, items: items, value: value, searchHint: searchHint),
    );
    if (v != null) onSelected(v);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final secili = items.where((i) => i.value == value).firstOrNull;
    return Semantics(
      button: true,
      enabled: enabled,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? () => _open(context) : null,
        child: InputDecorator(
          isEmpty: secili == null,
          decoration: InputDecoration(
            enabled: enabled,
            labelText: label,
            prefixIcon: Icon(icon),
            suffixIcon: const Icon(Icons.arrow_drop_down),
          ),
          child: secili == null
              ? null
              : Text(
                  secili.label,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: enabled ? scheme.onSurface : scheme.onSurface.withValues(alpha: 0.38),
                  ),
                ),
        ),
      ),
    );
  }
}

class _PickerSheet<T extends Object> extends StatefulWidget {
  const _PickerSheet({required this.title, required this.items, required this.value, this.searchHint});

  final String title;
  final List<PickerItem<T>> items;
  final T? value;
  final String? searchHint;

  @override
  State<_PickerSheet<T>> createState() => _PickerSheetState<T>();
}

class _PickerSheetState<T extends Object> extends State<_PickerSheet<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final search = widget.searchHint;
    final shown = [
      for (final i in widget.items)
        if (matchesTr(i.label, _query)) i,
    ];
    final list = shown.isEmpty
        ? const Padding(
            padding: EdgeInsets.all(32),
            child: Text('Sonuç yok', textAlign: TextAlign.center),
          )
        : ListView.builder(
            shrinkWrap: search == null,
            itemCount: shown.length,
            itemBuilder: (context, n) {
              final i = shown[n];
              final secili = i.value == widget.value;
              return ListTile(
                title: Text(i.label),
                subtitle: i.detail == null ? null : Text(i.detail!),
                selected: secili,
                trailing: secili ? Icon(Icons.check, color: scheme.primary) : null,
                onTap: () => Navigator.pop(context, i.value),
              );
            },
          );
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: search == null
              ? Text(widget.title, style: Theme.of(context).textTheme.titleMedium)
              : TextField(
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(hintText: search, prefixIcon: const Icon(Icons.search)),
                  onChanged: (v) => setState(() => _query = v),
                ),
        ),
        if (search == null) Flexible(child: list) else Expanded(child: list),
      ],
    );
    // Aramalı listede yükseklik sabittir: yazdıkça pencere zıplamaz.
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: search == null ? body : FractionallySizedBox(heightFactor: 0.9, child: body),
    );
  }
}

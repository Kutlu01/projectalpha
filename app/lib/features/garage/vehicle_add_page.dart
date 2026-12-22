import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/km.dart';
import '../../core/models/catalog.dart';
import '../../core/plate.dart';
import '../../core/year_options.dart';
import '../../data/garage.dart';
import '../../data/providers.dart';
import '../../ui/vehicle_silhouette.dart';
import '../common/retry_view.dart';
import '../common/save_error.dart';
import 'backup.dart';

/// Araç ekleme: Marka → Model → Yıl → Motor → Kilometre → Plaka (isteğe bağlı).
/// Bir üst seçim değişince alttaki seçimler sıfırlanır.
class VehicleAddPage extends ConsumerStatefulWidget {
  const VehicleAddPage({super.key});

  @override
  ConsumerState<VehicleAddPage> createState() => _VehicleAddPageState();
}

class _VehicleAddPageState extends ConsumerState<VehicleAddPage> {
  BrandNode? _brand;
  ModelNode? _model;
  YearOption? _year;
  EngineRef? _engine;
  final _km = TextEditingController();
  final _yearlyKm = TextEditingController(text: '15.000');
  final _plate = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _km.dispose();
    _yearlyKm.dispose();
    _plate.dispose();
    super.dispose();
  }

  int? get _kmValue => parseKm(_km.text);
  bool get _plateEmpty => _plate.text.trim().isEmpty;
  String? get _plateValue => normalizePlate(_plate.text);

  bool get _valid =>
      _brand != null &&
      _model != null &&
      _year != null &&
      _engine != null &&
      _kmValue != null &&
      (_plateEmpty || _plateValue != null);

  Future<void> _save() async {
    final y = _year!;
    final e = _engine!;
    setState(() => _saving = true);
    final now = DateTime.now();
    try {
      await ref
          .read(garageProvider.notifier)
          .add(
            VehicleProfile(
              id: now.microsecondsSinceEpoch.toString(),
              engineSlug: e.slug,
              brand: _brand!.name,
              model: _model!.name,
              generation: y.generation.name,
              year: y.year,
              engineName: e.displayName,
              bodyType: y.generation.bodyTypes.firstOrNull ?? 'hatchback',
              km: _kmValue!,
              kmUpdatedAt: now,
              plate: _plateEmpty ? null : _plateValue,
              yearlyKm: parseKm(_yearlyKm.text) ?? 15000,
            ),
          );
    } on Object {
      // Kayıt yazılamadı: tuş yeniden etkinleşir, kullanıcı tekrar deneyebilir.
      if (!mounted) return;
      setState(() => _saving = false);
      showSaveError(context);
      return;
    }
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final hasVehicles = ref.watch(activeVehicleProvider) != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Araç ekle'), automaticallyImplyLeading: hasVehicles),
      body: SafeArea(
        child: switch (catalog) {
          AsyncData(:final value) => _form(context, value),
          AsyncError(:final error) => RetryView(error: error, onRetry: () => ref.invalidate(catalogProvider)),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Widget _dropdown<T>({
    required String field,
    required String label,
    required IconData icon,
    required Object? resetKey,
    required List<(T, String)> items,
    required T? value,
    required bool enabled,
    required ValueChanged<T?> onSelected,
  }) {
    return LayoutBuilder(
      builder: (context, c) => DropdownMenu<T>(
        // Üst seçim değişince alan yeniden kurulur: metni ve seçimi sıfırlanır.
        key: ValueKey('dd-$field|$resetKey'),
        width: c.maxWidth,
        enabled: enabled,
        label: Text(label),
        leadingIcon: Icon(icon),
        initialSelection: value,
        menuHeight: 320,
        requestFocusOnTap: false,
        dropdownMenuEntries: [for (final (v, l) in items) DropdownMenuEntry(value: v, label: l)],
        onSelected: onSelected,
      ),
    );
  }

  Widget _form(BuildContext context, Catalog catalog) {
    final years = _model == null ? <YearOption>[] : yearOptionsFor(_model!, currentYear: DateTime.now().year);
    final engines = _year?.generation.engines ?? const <EngineRef>[];
    final kmError = _km.text.isNotEmpty && _kmValue == null ? 'Geçerli bir kilometre girin' : null;
    final plateError = !_plateEmpty && _plateValue == null ? 'Plaka biçimi geçersiz' : null;
    const gap = SizedBox(height: 14);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: VehicleSilhouette(
              key: ValueKey(_year?.generation.bodyTypes.firstOrNull),
              bodyType: _year?.generation.bodyTypes.firstOrNull ?? 'hatchback',
              height: 72,
              hero: false,
              color: _year == null ? Theme.of(context).colorScheme.outlineVariant : null,
            ),
          ),
        ),
        const SizedBox(height: 16),
        KeyedSubtree(
          key: const Key('dd-brand'),
          child: _dropdown<BrandNode>(
            field: 'brand',
            label: 'Marka',
            icon: Icons.directions_car_outlined,
            resetKey: null,
            items: [for (final b in catalog.brands) (b, b.name)],
            value: _brand,
            enabled: true,
            onSelected: (b) => setState(() {
              if (b == _brand) return;
              _brand = b;
              _model = null;
              _year = null;
              _engine = null;
            }),
          ),
        ),
        gap,
        KeyedSubtree(
          key: const Key('dd-model'),
          child: _dropdown<ModelNode>(
            field: 'model',
            label: 'Model',
            icon: Icons.category_outlined,
            resetKey: _brand?.slug,
            items: [for (final m in _brand?.models ?? const <ModelNode>[]) (m, m.name)],
            value: _model,
            enabled: _brand != null,
            onSelected: (m) => setState(() {
              if (m == _model) return;
              _model = m;
              _year = null;
              _engine = null;
            }),
          ),
        ),
        gap,
        KeyedSubtree(
          key: const Key('dd-year'),
          child: _dropdown<YearOption>(
            field: 'year',
            label: 'Yıl',
            icon: Icons.calendar_today_outlined,
            resetKey: '${_brand?.slug}/${_model?.slug}',
            items: [for (final y in years) (y, y.label)],
            value: _year,
            enabled: _model != null,
            onSelected: (y) => setState(() {
              if (y == _year) return;
              // Aynı nesil içinde yıl değişirse motor seçimi geçerli kalır.
              if (y?.generation != _year?.generation) _engine = null;
              _year = y;
            }),
          ),
        ),
        gap,
        KeyedSubtree(
          key: const Key('dd-engine'),
          child: _dropdown<EngineRef>(
            field: 'engine',
            label: 'Motor',
            icon: Icons.settings_outlined,
            resetKey: '${_brand?.slug}/${_model?.slug}/${_year?.generation.slug}',
            items: [for (final e in engines) (e, e.displayName)],
            value: _engine,
            enabled: _year != null,
            onSelected: (e) => setState(() => _engine = e),
          ),
        ),
        gap,
        TextField(
          controller: _km,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9., ]'))],
          decoration: InputDecoration(
            labelText: 'Kilometre',
            prefixIcon: const Icon(Icons.speed_outlined),
            suffixText: 'km',
            errorText: kmError,
          ),
          onChanged: (_) => setState(() {}),
        ),
        gap,
        TextField(
          controller: _yearlyKm,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9., ]'))],
          decoration: const InputDecoration(
            labelText: 'Yılda yaklaşık kaç km?',
            helperText: 'Bakım hatırlatıcısı için. Bilmiyorsanız 15.000 kalabilir.',
            prefixIcon: Icon(Icons.calendar_month_outlined),
            suffixText: 'km',
          ),
        ),
        gap,
        TextField(
          controller: _plate,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'Plaka (isteğe bağlı)',
            hintText: 'Örn. 34 AG 4560',
            prefixIcon: const Icon(Icons.badge_outlined),
            errorText: plateError,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 28),
        FilledButton(onPressed: _valid && !_saving ? _save : null, child: const Text('Kaydet')),
        if (ref.watch(activeVehicleProvider) == null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            icon: const Icon(Icons.settings_backup_restore),
            label: const Text('Yedekten geri yükle'),
            onPressed: () async {
              final ok = await restoreBackup(context, ref);
              if (ok && context.mounted) context.go('/');
            },
          ),
        ],
      ],
    );
  }
}

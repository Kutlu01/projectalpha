import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/km.dart';
import '../../core/models/catalog.dart';
import '../../core/plate.dart';
import '../../core/tr_text.dart';
import '../../core/vehicle_labels.dart';
import '../../core/year_options.dart';
import '../../data/garage.dart';
import '../../data/providers.dart';
import '../../ui/vehicle_silhouette.dart';
import '../common/retry_view.dart';
import '../common/save_error.dart';
import 'backup.dart';
import 'picker_field.dart';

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

  static List<PickerItem<T>> _sorted<T>(List<PickerItem<T>> items) =>
      items..sort((a, b) => compareTr(a.label, b.label));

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
        PickerField<BrandNode>(
          key: const Key('dd-brand'),
          label: 'Marka',
          icon: Icons.directions_car_outlined,
          searchHint: 'Marka ara',
          items: _sorted([for (final b in catalog.brands) (value: b, label: b.name, detail: null)]),
          value: _brand,
          onSelected: (b) => setState(() {
            if (b == _brand) return;
            _brand = b;
            _model = null;
            _year = null;
            _engine = null;
          }),
        ),
        gap,
        PickerField<ModelNode>(
          key: const Key('dd-model'),
          label: 'Model',
          icon: Icons.category_outlined,
          searchHint: 'Model ara',
          items: _sorted([
            for (final m in _brand?.models ?? const <ModelNode>[]) (value: m, label: m.name, detail: null),
          ]),
          value: _model,
          enabled: _brand != null,
          onSelected: (m) => setState(() {
            if (m == _model) return;
            _model = m;
            _year = null;
            _engine = null;
          }),
        ),
        gap,
        PickerField<YearOption>(
          key: const Key('dd-year'),
          label: 'Yıl',
          icon: Icons.calendar_today_outlined,
          items: [for (final y in years) (value: y, label: y.label, detail: null)],
          value: _year,
          enabled: _model != null,
          onSelected: (y) => setState(() {
            // Aynı nesil içinde yıl değişirse motor seçimi geçerli kalır.
            if (y.generation != _year?.generation) _engine = null;
            _year = y;
          }),
        ),
        gap,
        PickerField<EngineRef>(
          key: const Key('dd-engine'),
          label: 'Motor',
          icon: Icons.settings_outlined,
          items: [
            for (final e in engines)
              (
                value: e,
                label: e.displayName,
                detail: [?fuelLabel(e.fuel), ?transmissionLabel(e.transmission)].join(' · '),
              ),
          ],
          value: _engine,
          enabled: _year != null,
          onSelected: (e) => setState(() => _engine = e),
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
            helperMaxLines: 2,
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

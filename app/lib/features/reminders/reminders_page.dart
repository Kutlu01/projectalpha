import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/km.dart';
import '../../core/models/vehicle_bundle.dart';
import '../../data/garage.dart';
import '../../data/providers.dart';
import 'reminder_calc.dart';
import 'reminder_scheduler.dart';
import 'reminder_service.dart';

String tarihYaz(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// `GG.AA.YYYY` → tarih. Biçim ya da gün/ay geçersizse `null`.
DateTime? tarihOku(String s) {
  final m = RegExp(r'^(\d{1,2})[./](\d{1,2})[./](\d{4})$').firstMatch(s.trim());
  if (m == null) return null;
  final g = int.parse(m[1]!), a = int.parse(m[2]!), y = int.parse(m[3]!);
  final d = DateTime(y, a, g);
  if (d.year != y || d.month != a || d.day != g || y < 1950) return null;
  return d;
}

const _specEtiketleri = {
  'yag_viskozite': 'Yağ viskozitesi',
  'yag_onay': 'Yağ onayı',
  'yag_miktari': 'Yağ miktarı (filtreyle)',
  'yag_filtresi': 'Yağ filtresi (eşdeğer)',
};

const _yapilacaklar = [
  'Motor yağı değişimi',
  'Yağ filtresi değişimi',
  'Hava filtresi kontrolü ya da değişimi',
  'Polen filtresi değişimi',
  'Fren, lastik ve sıvı seviyelerinin kontrolü',
];

/// Elektrikli araçta motor yağı ve filtresi yoktur; periyodik bakım bu kontrollerden oluşur.
const _evYapilacaklar = [
  'Polen filtresi değişimi',
  'Fren hidroliği ve balata kontrolü',
  'Lastik ve silecek kontrolü',
  'Batarya soğutma sıvısı kontrolü (yetkili serviste)',
  'Batarya ve yüksek voltaj sistemi kontrolü (yetkili serviste)',
];

bool _bakimRehberi(String slug) =>
    slug.startsWith('motor-yagi') || slug.startsWith('hava-filtresi') || slug.startsWith('polen-filtresi');

/// Aktif aracın bakım ve muayene hatırlatıcıları; bildirime dokununca da burası açılır.
class RemindersPage extends ConsumerStatefulWidget {
  const RemindersPage({super.key});

  @override
  ConsumerState<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends ConsumerState<RemindersPage> {
  bool? _izin;

  Future<void> _izinIste() async {
    var ok = false;
    try {
      ok = await ref.read(reminderSchedulerProvider).requestPermission();
    } on Object {
      ok = false;
    }
    if (mounted) setState(() => _izin = ok);
  }

  @override
  Widget build(BuildContext context) {
    final garage = ref.watch(garageProvider).value;
    final v = garage?.active;
    return Scaffold(
      appBar: AppBar(title: const Text('Hatırlatıcılar')),
      body: v == null
          ? const Center(child: Text('Önce bir araç ekleyin.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (garage!.vehicles.length > 1)
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final x in garage.vehicles)
                        ChoiceChip(
                          label: Text(x.plate ?? '${x.brand} ${x.generation}'),
                          selected: x.id == v.id,
                          onSelected: (_) => ref.read(garageProvider.notifier).setActive(x.id),
                        ),
                    ],
                  ),
                Text('${v.brand} ${v.generation} · ${v.engineName}', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Bilgileri düzenle'),
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => _BilgiFormu(v: v),
                      ),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Bildirimlere izin ver'),
                      onPressed: _izinIste,
                    ),
                  ],
                ),
                if (_izin == false) const Text('Bildirim izni verilmedi. Telefon ayarlarından açabilirsiniz.'),
                if (_izin == true) const Text('Bildirimler açık.'),
                const SizedBox(height: 12),
                _BakimKarti(v: v),
                const SizedBox(height: 12),
                _MuayeneKarti(v: v),
                const SizedBox(height: 16),
                _BakimIcerigi(v: v),
              ],
            ),
    );
  }
}

class _Kart extends StatelessWidget {
  const _Kart({required this.ikon, required this.baslik, required this.children});

  final IconData ikon;
  final String baslik;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon),
              const SizedBox(width: 8),
              Text(baslik, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}

List<Widget> _durum(BuildContext context, String ad, DateTime? due) {
  if (due == null) return [Text('$ad bilgisi eksik', style: const TextStyle(fontWeight: FontWeight.w700))];
  final n = DateTime.now();
  final kalan = due.difference(DateTime(n.year, n.month, n.day)).inDays;
  if (kalan <= 0) {
    return [
      Text(
        '$ad zamanı geldi',
        style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.error),
      ),
    ];
  }
  return [Text('Sonraki ${ad.toLowerCase()}: ${tarihYaz(due)} ($kalan gün kaldı)')];
}

class _BakimKarti extends ConsumerWidget {
  const _BakimKarti({required this.v});

  final VehicleProfile v;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = intervalFor(v, ref.watch(serviceIntervalProvider(v.engineSlug)).value ?? ServiceInterval.fallback);
    final due = serviceDue(v, i, DateTime.now());
    return _Kart(
      ikon: Icons.oil_barrel_outlined,
      baslik: 'Bakım',
      children: [
        ..._durum(context, 'Bakım', due),
        if (due == null) const Text('Son bakım tarihini ve km\'sini girin.'),
        Text('Aralık: ${i.months} ay ya da ${formatKm(i.km)}'),
        if (i.assumed)
          const Text(
            'Bu motorun bakım aralığı bilinmiyor; 12 ay / 15.000 km varsayım olarak kullanıldı. '
            'Kılavuzdaki aralığı "Bilgileri düzenle" ile girebilirsiniz.',
          )
        else if (i.custom)
          const Text('Bu aralığı siz girdiniz.'),
        Text('Yıllık km tahmini: ${formatKm(estimatedYearlyKm(v))}'),
        const SizedBox(height: 8),
        _TakvimKarti(
          key: const Key('service-date'),
          etiket: 'Son bakım tarihi',
          tarih: v.lastServiceDate,
          onSecildi: (d) => ref.read(garageProvider.notifier).markServiceDone(v.id, d, km: kmOnDate(v, d)),
        ),
      ],
    );
  }
}

/// Son yapılış tarihini takvimden seçtiren kart; seçilen güne göre sonraki tarih yeniden hesaplanır.
class _TakvimKarti extends StatelessWidget {
  const _TakvimKarti({super.key, required this.etiket, required this.tarih, required this.onSecildi});

  final String etiket;
  final DateTime? tarih;
  final void Function(DateTime) onSecildi;

  Future<void> _sec(BuildContext context) async {
    final n = DateTime.now();
    final bugun = DateTime(n.year, n.month, n.day);
    final d = await showDatePicker(
      context: context,
      initialDate: bugun,
      firstDate: DateTime(1990),
      lastDate: bugun,
      helpText: etiket,
      cancelText: 'Vazgeç',
      confirmText: 'Tamam',
    );
    if (d != null) onSecildi(d);
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: ListTile(
      leading: const Icon(Icons.calendar_month_outlined),
      title: Text(etiket),
      subtitle: Text(tarih == null ? 'Takvimden seçmek için dokunun' : tarihYaz(tarih!)),
      trailing: const Icon(Icons.edit_calendar_outlined),
      onTap: () => _sec(context),
    ),
  );
}

class _MuayeneKarti extends ConsumerWidget {
  const _MuayeneKarti({required this.v});

  final VehicleProfile v;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = inspectionDue(v);
    return _Kart(
      ikon: Icons.fact_check_outlined,
      baslik: 'Muayene',
      children: [
        ..._durum(context, 'Muayene', due),
        if (due == null) const Text('Son muayene tarihini ya da sıfır araçsa ilk tescil tarihini girin.'),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          key: const Key('inspection-type'),
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Hususi otomobil')),
            ButtonSegment(value: true, label: Text('Ticari / kamyonet')),
          ],
          selected: {v.commercial},
          onSelectionChanged: (s) => ref.read(garageProvider.notifier).setCommercial(v.id, s.first),
        ),
        const SizedBox(height: 8),
        Text(
          v.commercial
              ? 'Ticari araç ve kamyonet ilk yılın sonunda, sonra her yıl muayeneye girer.'
              : 'Hususi otomobil ilk muayeneye 3 yılda, sonra 2 yılda bir girer. Ruhsatında kamyonet ya da ticari '
                    'yazan araç için diğerini seçin.',
        ),
        const SizedBox(height: 8),
        _TakvimKarti(
          key: const Key('inspection-date'),
          etiket: 'Son muayene tarihi',
          tarih: v.lastInspectionDate,
          onSecildi: (d) => ref.read(garageProvider.notifier).markInspectionDone(v.id, d),
        ),
      ],
    );
  }
}

class _BakimIcerigi extends ConsumerWidget {
  const _BakimIcerigi({required this.v});

  final VehicleProfile v;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundle = ref.watch(bundleProvider).value;
    final specs = <String, SpecItem>{for (final s in bundle?.specs ?? const <SpecItem>[]) s.key: s};
    final rehberler = [
      for (final g in bundle?.guides ?? const <Guide>[])
        if (_bakimRehberi(g.slug)) g,
    ];
    final elektrikli = bundle?.vehicle.engine.fuel == 'elektrik';
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Bakımda yapılacaklar', style: t.titleMedium),
        for (final y in elektrikli ? _evYapilacaklar : _yapilacaklar)
          ListTile(dense: true, leading: const Icon(Icons.check_circle_outline), title: Text(y)),
        if (elektrikli)
          const Text(
            'Elektrikli araçta motor yağı ve yağ filtresi yoktur. Turuncu kablolu yüksek voltaj '
            'parçalarına dokunmayın; bu kontroller yetkili servisin işidir.',
          )
        else ...[
          const SizedBox(height: 8),
          Text('Aracınıza uygun yağ', style: t.titleMedium),
          for (final e in _specEtiketleri.entries)
            ListTile(
              dense: true,
              title: Text(e.value),
              trailing: Text(switch (specs[e.key]) {
                null => 'Kılavuzdaki değer',
                final s => s.unit == null ? s.value : '${s.value} ${s.unit}',
              }),
            ),
          const Text('Yağ, hava ve polen filtresini aracın şasi numarasıyla parçacıdan alın.'),
        ],
        if (rehberler.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('İlgili rehberler', style: t.titleMedium),
          for (final g in rehberler)
            ListTile(
              title: Text(g.title),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/guide/${g.slug}'),
            ),
        ],
      ],
    );
  }
}

class _BilgiFormu extends ConsumerStatefulWidget {
  const _BilgiFormu({required this.v});

  final VehicleProfile v;

  @override
  ConsumerState<_BilgiFormu> createState() => _BilgiFormuState();
}

class _BilgiFormuState extends ConsumerState<_BilgiFormu> {
  final _form = GlobalKey<FormState>();
  late final _bakimTarihi = TextEditingController(text: _t(widget.v.lastServiceDate));
  late final _bakimKm = TextEditingController(
    text: widget.v.lastServiceKm == null ? '' : formatKm(widget.v.lastServiceKm!).replaceAll(' km', ''),
  );
  late final _yillik = TextEditingController(
    text: widget.v.yearlyKm == null ? '' : formatKm(widget.v.yearlyKm!).replaceAll(' km', ''),
  );
  late final _aralikKm = TextEditingController(
    text: widget.v.serviceIntervalKm == null ? '' : formatKm(widget.v.serviceIntervalKm!).replaceAll(' km', ''),
  );
  late final _aralikAy = TextEditingController(text: widget.v.serviceIntervalMonths?.toString() ?? '');
  late final _muayene = TextEditingController(text: _t(widget.v.lastInspectionDate));
  late final _tescil = TextEditingController(text: _t(widget.v.registrationDate));

  static String _t(DateTime? d) => d == null ? '' : tarihYaz(d);

  @override
  void dispose() {
    for (final c in [_bakimTarihi, _bakimKm, _yillik, _aralikKm, _aralikAy, _muayene, _tescil]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _tarihDogrula(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    final d = tarihOku(s);
    if (d == null) return 'GG.AA.YYYY biçiminde geçerli bir tarih girin';
    if (d.isAfter(DateTime.now())) return 'Gelecekte bir tarih olamaz';
    return null;
  }

  String? _kmDogrula(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    return parseKm(s) == null ? 'Geçerli bir km girin' : null;
  }

  String? _aralikKmDogrula(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    final km = parseKm(s);
    return km == null || km < 1000 || km > 100000 ? '1.000 ile 100.000 arasında bir km girin' : null;
  }

  String? _aralikAyDogrula(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    final ay = int.tryParse(s.trim());
    return ay == null || ay < 1 || ay > 60 ? '1 ile 60 arasında bir ay sayısı girin' : null;
  }

  /// Etiket kutunun üstünde ayrı satırda durur; kutular arasında boşluk bırakılır.
  Widget _alan(TextEditingController c, String etiket, String? Function(String?) dogrula, {String? ipucu}) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiket, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 6),
        TextFormField(
          key: Key(etiket),
          controller: c,
          keyboardType: TextInputType.datetime,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          decoration: InputDecoration(
            hintText: ipucu,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            errorMaxLines: 2,
          ),
          validator: dogrula,
        ),
      ],
    ),
  );

  Future<void> _kaydet() async {
    if (!_form.currentState!.validate()) return;
    DateTime? d(TextEditingController c) => c.text.trim().isEmpty ? null : tarihOku(c.text);
    int? k(TextEditingController c) => c.text.trim().isEmpty ? null : parseKm(c.text);
    await ref
        .read(garageProvider.notifier)
        .updateReminderInfo(
          widget.v.id,
          yearlyKm: k(_yillik),
          lastServiceDate: d(_bakimTarihi),
          lastServiceKm: k(_bakimKm),
          lastInspectionDate: d(_muayene),
          registrationDate: d(_tescil),
          serviceIntervalKm: k(_aralikKm),
          serviceIntervalMonths: int.tryParse(_aralikAy.text.trim()),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Hatırlatıcı bilgileri'),
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    content: Form(
      key: _form,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _alan(_bakimTarihi, 'Son bakım tarihi', _tarihDogrula, ipucu: 'GG.AA.YYYY'),
            _alan(_bakimKm, 'Son bakımdaki km', _kmDogrula, ipucu: 'Örn. 45.000'),
            _alan(_yillik, 'Yılda yaklaşık kaç km?', _kmDogrula, ipucu: '15.000'),
            _alan(_aralikKm, 'Bakım aralığı (km)', _aralikKmDogrula, ipucu: 'Kılavuzda yazan, örn. 15.000'),
            _alan(_aralikAy, 'Bakım aralığı (ay)', _aralikAyDogrula, ipucu: 'Kılavuzda yazan, örn. 12'),
            _alan(_muayene, 'Son muayene tarihi', _tarihDogrula, ipucu: 'GG.AA.YYYY'),
            _alan(_tescil, 'İlk tescil tarihi', _tarihDogrula, ipucu: 'Sıfır araç için'),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
      FilledButton(onPressed: _kaydet, child: const Text('Kaydet')),
    ],
  );
}

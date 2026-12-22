import 'package:flutter_svg/flutter_svg.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models/vehicle_bundle.dart';
import 'vehicle_silhouette.dart';

/// Ortak bakım ve tamir adımları için yerel varlık görseli (`rehber-slug/adim-no` -> sahne adı).
const bundledStepVisuals = <String, String>{
  'motor-yagi-seviye-kontrolu/1': '01-park-el-freni',
  'motor-yagi-seviye-kontrolu/2': '02-motor-bekleme-soguma',
  'motor-yagi-seviye-kontrolu/3': '03-yag-cubugu-cek-sil',
  'motor-yagi-seviye-kontrolu/4': '04-yag-cubugu-min-max',
  'motor-yagi-seviye-kontrolu/5': '05-yag-kapagi-ekleme',
  'silecek-degisimi/1': '06-silecek-olcme',
  'silecek-degisimi/2': '07-silecek-kolu-kaldir',
  'silecek-degisimi/3': '08-silecek-eski-cikar',
  'silecek-degisimi/4': '09-silecek-yeni-tak',
  'silecek-degisimi/5': '10-silecek-cam-test',
  'lastik-basinci-ve-tpms/1': '11-kapi-basinc-etiketi',
  'lastik-basinci-ve-tpms/2': '12-lastik-soguk-park',
  'lastik-basinci-ve-tpms/3': '13-lastik-basinc-olcum',
  'lastik-basinci-ve-tpms/4': '14-lastik-dis-kontrol',
  'lastik-basinci-ve-tpms/5': '15-tpms-ekran-sifirla',
  'lastik-basinci-ve-tpms/6': '14-lastik-dis-kontrol',
  'polen-filtresi-degisimi/1': '16-torpido-polen-kapak',
  'polen-filtresi-degisimi/2': '16-torpido-polen-kapak',
  'polen-filtresi-degisimi/3': '17-polen-filtre-degisim',
  'polen-filtresi-degisimi/4': '17-polen-filtre-degisim',
  'polen-filtresi-degisimi/5': '18-kabin-fan-kontrol',
  'hava-filtresi-degisimi/1': '01-park-el-freni',
  'hava-filtresi-degisimi/2': '19-hava-filtre-kutusu',
  'hava-filtresi-degisimi/3': '19-hava-filtre-kutusu',
  'hava-filtresi-degisimi/4': '20-hava-filtre-eleman',
  'hava-filtresi-degisimi/5': '20-hava-filtre-eleman',
  'hava-filtresi-degisimi/6': '20-hava-filtre-eleman',
  'sogutma-suyu-ve-cam-suyu/1': '01-park-el-freni',
  'sogutma-suyu-ve-cam-suyu/2': '21-antifriz-genlesme-kabi',
  'sogutma-suyu-ve-cam-suyu/3': '21-antifriz-genlesme-kabi',
  'sogutma-suyu-ve-cam-suyu/4': '21-antifriz-genlesme-kabi',
  'sogutma-suyu-ve-cam-suyu/5': '23-hibrit-turuncu-voltaj',
  'sogutma-suyu-ve-cam-suyu/6': '22-cam-suyu-haznesi',
  'aku-kontrolu-ve-takviye/1': '24-aku-kutup-kontrol',
  'aku-kontrolu-ve-takviye/2': '25-akuler-takviye-baglanti',
  'aku-kontrolu-ve-takviye/3': '25-akuler-takviye-baglanti',
  'aku-kontrolu-ve-takviye/4': '25-akuler-takviye-baglanti',
  'aku-kontrolu-ve-takviye/5': '25-akuler-takviye-baglanti',
  'aku-kontrolu-ve-takviye/6': '25-akuler-takviye-baglanti',
  'aku-kontrolu-ve-takviye/7': '24-aku-kutup-kontrol',
  'aku-kontrolu-ve-takviye/8': '23-hibrit-turuncu-voltaj',
  'stepne-ve-tamir-kiti/1': '26-dortlu-ucgen-reflektor',
  'stepne-ve-tamir-kiti/2': '26-dortlu-ucgen-reflektor',
  'stepne-ve-tamir-kiti/3': '27-stepne-tamir-kiti-kriko',
  'stepne-ve-tamir-kiti/4': '27-stepne-tamir-kiti-kriko',
  'stepne-ve-tamir-kiti/5': '27-stepne-tamir-kiti-kriko',
  'stepne-ve-tamir-kiti/6': '27-stepne-tamir-kiti-kriko',
  'ampul-degisimi/1': '28-far-ampul-degisimi',
  'ampul-degisimi/2': '28-far-ampul-degisimi',
  'ampul-degisimi/3': '28-far-ampul-degisimi',
  'ampul-degisimi/4': '28-far-ampul-degisimi',
  'ampul-degisimi/5': '28-far-ampul-degisimi',
  'ampul-degisimi/6': '28-far-ampul-degisimi',
  'bakim-uyarisi-sifirlama/1': '29-gosterge-bakim-sifirla',
  'bakim-uyarisi-sifirlama/2': '29-gosterge-bakim-sifirla',
  'bakim-uyarisi-sifirlama/3': '29-gosterge-bakim-sifirla',
  'bakim-uyarisi-sifirlama/4': '29-gosterge-bakim-sifirla',
  'telefon-esleme-ve-saat/1': '01-park-el-freni',
  'telefon-esleme-ve-saat/2': '30-multimedya-bluetooth-usb',
  'telefon-esleme-ve-saat/3': '30-multimedya-bluetooth-usb',
  'telefon-esleme-ve-saat/4': '30-multimedya-bluetooth-usb',
  'telefon-esleme-ve-saat/5': '30-multimedya-bluetooth-usb',
  'telefon-esleme-ve-saat/6': '30-multimedya-bluetooth-usb',
  'telefon-esleme-ve-saat/7': '30-multimedya-bluetooth-usb',
  'motor-yagi-degisimi/1': '29-gosterge-bakim-sifirla',
  'motor-yagi-degisimi/2': '05-yag-kapagi-ekleme',
  'motor-yagi-degisimi/3': '31-usta-yag-filtresi',
  'motor-yagi-degisimi/4': '04-yag-cubugu-min-max',
  'motor-yagi-degisimi/5': '29-gosterge-bakim-sifirla',
  'motor-yagi-degisimi-benzin/1': '29-gosterge-bakim-sifirla',
  'motor-yagi-degisimi-benzin/2': '05-yag-kapagi-ekleme',
  'motor-yagi-degisimi-benzin/3': '31-usta-yag-filtresi',
  'motor-yagi-degisimi-benzin/4': '04-yag-cubugu-min-max',
  'motor-yagi-degisimi-benzin/5': '29-gosterge-bakim-sifirla',
  'motor-yagi-degisimi-benzin/6': '02-motor-bekleme-soguma',
  'buji-degisimi/1': '32-usta-buji-bobin-tork',
  'buji-degisimi/2': '29-gosterge-bakim-sifirla',
  'buji-degisimi/3': '32-usta-buji-bobin-tork',
  'buji-degisimi/4': '32-usta-buji-bobin-tork',
  'buji-degisimi/5': '32-usta-buji-bobin-tork',
};

/// `assets/steps/` altında gerçekten bulunan sahneler. Haritadaki diğer sahneler henüz çekilmedi; onlar için
/// asset hiç denenmez (yükleme hatası ve konsol gürültüsü olmaz). Yeni görsel eklenince adı buraya da yazılır;
/// test klasörle bu kümenin birebir aynı olduğunu denetler.
const availableStepScenes = <String>{
  '01-park-el-freni',
  '02-motor-bekleme-soguma',
  '05-yag-kapagi-ekleme',
  '06-silecek-olcme',
  '09-silecek-yeni-tak',
  '13-lastik-basinc-olcum',
  '17-polen-filtre-degisim',
  '18-kabin-fan-kontrol',
  '19-hava-filtre-kutusu',
  '21-antifriz-genlesme-kabi',
  '22-cam-suyu-haznesi',
  '25-akuler-takviye-baglanti',
  '29-gosterge-bakim-sifirla',
  '30-multimedya-bluetooth-usb',
};

/// Adım için hazır bir yerel asset fotoğrafı varsa yolunu döndürür; yoksa `null`.
String? stepVisualAsset(String? guideSlug, int? stepNo) {
  if (guideSlug == null || stepNo == null) return null;
  final scene = bundledStepVisuals['$guideSlug/$stepNo'];
  if (scene == null || !availableStepScenes.contains(scene)) return null;
  return 'assets/steps/$scene.webp';
}

/// Adım görseli: önce yerel asset fotoğrafı, yoksa Supabase Storage (Lottie/SVG/foto),
/// o da yoksa yavaşça nefes alan silüetli yer tutucu gösterilir.
class StepVisual extends StatelessWidget {
  const StepVisual({
    super.key,
    required this.media,
    required this.supabaseUrl,
    this.guideSlug,
    this.stepNo,
    this.height = 160,
  });

  final MediaRef? media;
  final String supabaseUrl;
  final String? guideSlug;
  final int? stepNo;
  final double height;

  @override
  Widget build(BuildContext context) {
    Widget fallback(BuildContext _, Object _, StackTrace? _) => PlaceholderAnimation(height: height);
    final asset = stepVisualAsset(guideSlug, stepNo);
    if (asset != null) {
      return Semantics(
        label: media?.altText ?? 'Adım görseli',
        image: true,
        child: ClipRRect(
          key: const Key('step-asset-visual'),
          borderRadius: BorderRadius.circular(16),
          child: Image.asset(
            asset,
            height: height,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: fallback,
          ),
        ),
      );
    }
    final m = media;
    if (m == null || supabaseUrl.isEmpty) return PlaceholderAnimation(height: height);
    final url = '$supabaseUrl/storage/v1/object/public/media/${m.path}';
    final child = switch (m.kind) {
      'lottie' => Lottie.network(url, height: height, errorBuilder: fallback),
      'svg' => SvgPicture.network(url, height: height, errorBuilder: fallback),
      _ => Image.network(url, height: height, fit: BoxFit.cover, errorBuilder: fallback),
    };
    return Semantics(
      label: m.altText,
      image: true,
      child: SizedBox(
        height: height,
        child: Center(child: child),
      ),
    );
  }
}

class PlaceholderAnimation extends StatefulWidget {
  const PlaceholderAnimation({super.key = const Key('step-placeholder'), this.height = 160});

  final double height;

  @override
  State<PlaceholderAnimation> createState() => _PlaceholderAnimationState();
}

class _PlaceholderAnimationState extends State<PlaceholderAnimation> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Erişilebilirlikte "animasyonları kapat" seçiliyse (ve testlerde) hareket etmez.
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.center,
      child: ScaleTransition(
        scale: Tween(begin: 0.97, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: Stack(
          alignment: Alignment.center,
          children: [
            VehicleSilhouette(
              bodyType: 'hatchback',
              height: widget.height * 0.55,
              color: scheme.outline,
              hero: false,
            ),
            CircleAvatar(
              radius: 20,
              backgroundColor: scheme.primaryContainer,
              child: Icon(Icons.build_rounded, color: scheme.onPrimaryContainer, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

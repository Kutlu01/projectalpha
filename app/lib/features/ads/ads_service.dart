import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

/// Reklam ve reklam onayı (UMP). Onay alınamazsa ya da hata olursa reklam gösterilmez,
/// uygulama normal çalışmaya devam eder.
abstract class AdsService extends ChangeNotifier {
  Future<void> init();
  bool get canShowAds;

  /// Kullanıcının onayını değiştirebilmesi için menüde "Reklam tercihleri" gösterilmeli mi?
  bool get privacyOptionsRequired;
  Future<void> showPrivacyOptions();
  Widget buildBanner();
}

/// Reklamsız varsayılan (testler, backend'siz derleme).
class NoAdsService extends AdsService {
  @override
  Future<void> init() async {}
  @override
  bool get canShowAds => false;
  @override
  bool get privacyOptionsRequired => false;
  @override
  Future<void> showPrivacyOptions() async {}
  @override
  Widget buildBanner() => const SizedBox.shrink();
}

final adsServiceProvider = Provider<AdsService>((ref) => NoAdsService());

/// Google AdMob. Reklam birimi şimdilik Google TEST kimliği; yayından önce gerçeğiyle değiştirilecek.
class GoogleAdsService extends AdsService {
  static const bannerUnitId = 'ca-app-pub-3940256099942544/6300978111';

  bool _canShowAds = false;
  bool _privacyOptionsRequired = false;

  @override
  bool get canShowAds => _canShowAds;

  @override
  bool get privacyOptionsRequired => _privacyOptionsRequired;

  @override
  Future<void> init() async {
    try {
      final updated = Completer<void>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => updated.complete(),
        (error) => updated.completeError(error.message),
      );
      await updated.future;
      final dismissed = Completer<void>();
      await ConsentForm.loadAndShowConsentFormIfRequired((_) => dismissed.complete());
      await dismissed.future;
      await _refresh();
    } catch (e) {
      debugPrint('Reklam onayı alınamadı: $e');
      // Önceki oturumdan kalan onay hâlâ geçerliyse reklam gösterilebilir.
      await _refresh();
    }
  }

  Future<void> _refresh() async {
    try {
      final can = await ConsentInformation.instance.canRequestAds();
      if (can && !_canShowAds) await MobileAds.instance.initialize();
      _canShowAds = can;
      _privacyOptionsRequired =
          await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (e) {
      debugPrint('Reklam başlatılamadı: $e');
      _canShowAds = false;
    }
    notifyListeners();
  }

  @override
  Future<void> showPrivacyOptions() async {
    final done = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((_) => done.complete());
    await done.future;
    await _refresh();
  }

  @override
  Widget buildBanner() => const _AdMobBanner(unitId: bannerUnitId);
}

class _AdMobBanner extends StatefulWidget {
  const _AdMobBanner({required this.unitId});

  final String unitId;

  @override
  State<_AdMobBanner> createState() => _AdMobBannerState();
}

/// Art arda [failures] kez yüklenemeyen reklam için bekleme süresi; `null` ise artık denenmez.
Duration? adRetryDelay(int failures) => failures > 5 ? null : Duration(seconds: 30 * (1 << (failures - 1)));

class _AdMobBannerState extends State<_AdMobBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  int _failures = 0;
  Timer? _retry;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _ad = BannerAd(
      size: AdSize.banner,
      adUnitId: widget.unitId,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (!mounted) return;
          _failures = 0;
          setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (!mounted) return;
          setState(() {
            _ad = null;
            _loaded = false;
          });
          final bekle = adRetryDelay(++_failures);
          if (bekle != null) _retry = Timer(bekle, _load);
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _retry?.cancel();
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _ad == null) return const SizedBox.shrink();
    return SizedBox(
      width: _ad!.size.width.toDouble(),
      height: _ad!.size.height.toDouble(),
      child: AdWidget(ad: _ad!),
    );
  }
}

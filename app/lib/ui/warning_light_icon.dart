import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models/vehicle_bundle.dart';

const bundledLightIcons = <String>{'abs', 'adblue', 'airbag', 'ampul-arizasi', 'anahtar-taninmadi', 'arka-sis-fari', 'buzlanma', 'cam-suyu', 'direksiyon-destegi', 'dpf', 'elektrikli-el-freni', 'emniyet-kemeri', 'esp', 'esp-kapali', 'fren-balatasi', 'fren-sistemi', 'frene-basin', 'genel-uyari', 'hiz-sabitleyici', 'kapi-acik', 'kisa-far', 'kizdirma-bujisi', 'lastik-basinci', 'motor-ariza', 'motor-sicakligi', 'on-sis-fari', 'ready', 'sanziman-arizasi', 'sarj-sistemi', 'servis-bakim', 'sinyal', 'start-stop', 'stop-uyarisi', 'surus-destek-sistemi', 'uzun-far', 'yag-basinci', 'yag-seviyesi', 'yakit-seviyesi', 'yakitta-su', 'yolcu-airbag-kapali'};

Color lightColor(String c) => switch (c) {
  'kirmizi' => const Color(0xFFDC2626),
  'sari' => const Color(0xFFEAB308),
  'yesil' => const Color(0xFF16A34A),
  _ => const Color(0xFF2563EB),
};

/// Yerel asset paketi içindeki uyarı ışığı SVG yolunu döndürür; yoksa `null`.
String? lightIconAsset(String? isoCode) =>
    isoCode != null && bundledLightIcons.contains(isoCode) ? 'assets/lights/$isoCode.svg' : null;

/// Uyarı ışığı rozeti: önce yerel SVG asset, yoksa Supabase ağı, o da yoksa standart yedek ikon.
class WarningLightIcon extends StatelessWidget {
  const WarningLightIcon({
    super.key,
    this.isoCode,
    required this.color,
    this.size = 40,
    this.media,
    this.supabaseUrl = '',
  });

  final String? isoCode;
  final String color;
  final double size;
  final MediaRef? media;
  final String supabaseUrl;

  @override
  Widget build(BuildContext context) {
    final c = lightColor(color);
    final asset = lightIconAsset(isoCode);
    final iconSize = size * 0.56;
    final fallback = Icon(Icons.emergency_outlined, color: c, size: size * 0.55);

    Widget inner;
    if (asset != null) {
      inner = SvgPicture.asset(
        asset,
        width: iconSize,
        height: iconSize,
        colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
      );
    } else if (media != null && media!.kind == 'svg' && supabaseUrl.isNotEmpty) {
      final url = '$supabaseUrl/storage/v1/object/public/media/${media!.path}';
      inner = SvgPicture.network(
        url,
        width: iconSize,
        height: iconSize,
        colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
        errorBuilder: (BuildContext _, Object _, StackTrace? _) => fallback,
      );
    } else {
      inner = fallback;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        shape: BoxShape.circle,
        border: Border.all(color: c, width: 2),
      ),
      alignment: Alignment.center,
      child: inner,
    );
  }
}

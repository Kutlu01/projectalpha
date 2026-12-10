import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

const bodyTypes = {'hatchback', 'sedan', 'suv', 'wagon'};

/// Gövde tipine göre silüet dosyası; `sw` -> `wagon`, bilinmeyen tip `hatchback` sayılır.
String silhouetteAsset(String bodyType) {
  final t = bodyType == 'sw' ? 'wagon' : bodyType;
  return 'assets/silhouettes/${bodyTypes.contains(t) ? t : 'hatchback'}.svg';
}

/// Özgün, tek renkli araç silüeti. Ekranlar arası geçişte Hero ile taşınır.
class VehicleSilhouette extends StatelessWidget {
  const VehicleSilhouette({
    super.key,
    required this.bodyType,
    this.height = 140,
    this.color,
    this.hero = true,
  });

  final String bodyType;
  final double height;
  final Color? color;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurface;
    final pic = Semantics(
      label: 'Araç silüeti',
      image: true,
      child: SvgPicture.asset(
        silhouetteAsset(bodyType),
        height: height,
        colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
      ),
    );
    return hero ? Hero(tag: 'vehicle-silhouette', child: pic) : pic;
  }
}

import 'package:material_ui/material_ui.dart';

const brandSeed = Color(0xFF2563EB);
const lightBackground = Color(0xFFF6F8FB);
const cardRadius = 20.0;
const bigButtonRadius = 28.0;

ThemeData _build(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: brandSeed,
    brightness: brightness,
    // Ana renk tohum maviye (#2563EB) sadık kalsın; varsayılan şema onu soldurur.
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );
  final light = brightness == Brightness.light;
  // Tuş yazısı temanın yazı tipini korusun diye temel tipografiden türetilir.
  final typography = ThemeData(brightness: brightness).textTheme;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: light ? lightBackground : scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: light ? lightBackground : scheme.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: light ? Colors.white : scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: typography.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? Colors.white : scheme.surfaceContainerHigh,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}

/// Uyarı kutularının açık ve koyu temadaki renkleri.
class NoticeColors {
  const NoticeColors._({required this.background, required this.border, required this.text});

  /// Sarı: genel güvenlik notu.
  factory NoticeColors.safety(Brightness b) => b == Brightness.light
      ? const NoticeColors._(background: Color(0xFFFEF9C3), border: Color(0xFFEAB308), text: Color(0xFF713F12))
      : const NoticeColors._(background: Color(0xFF3A2E08), border: Color(0xFFCA8A04), text: Color(0xFFFDE68A));

  /// Kırmızı: adımın kendi tehlike uyarısı.
  factory NoticeColors.danger(Brightness b) => b == Brightness.light
      ? const NoticeColors._(background: Color(0xFFFEE2E2), border: Color(0xFFDC2626), text: Color(0xFF7F1D1D))
      : const NoticeColors._(background: Color(0xFF450A0A), border: Color(0xFFEF4444), text: Color(0xFFFECACA));

  final Color background;
  final Color border;
  final Color text;
}

/// Açık ve ferah tema: mavi tohum, yumuşak gri-beyaz zemin, kenarlıklı düz kartlar.
ThemeData buildLightTheme() => _build(Brightness.light);

ThemeData buildDarkTheme() => _build(Brightness.dark);

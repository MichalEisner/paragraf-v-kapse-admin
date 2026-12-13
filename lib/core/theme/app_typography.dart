import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Typografie podle DESIGN.md:
/// - Plus Jakarta Sans pro uživatelské rozhraní a čitelné texty,
/// - Space Grotesk pro citace paragrafů (§ 34 ZP) a technická metadata,
/// - tabulární číslice (tnum) pro částky a sazby.
class AppTypography {
  const AppTypography._();

  static TextTheme buildTextTheme({
    required Color primaryTextColor,
    required Color secondaryTextColor,
    bool useGoogleFonts = true,
  }) {
    final jakarta = useGoogleFonts ? GoogleFonts.plusJakartaSans() : null;
    final family = jakarta?.fontFamily;
    final fallback = jakarta?.fontFamilyFallback;

    TextStyle style({
      required double fontSize,
      required FontWeight fontWeight,
      required double height,
      required Color color,
      double? letterSpacing,
    }) {
      return TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallback,
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
      );
    }

    return TextTheme(
      displaySmall: style(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        height: 1.25,
        letterSpacing: -0.6,
        color: primaryTextColor,
      ),
      headlineMedium: style(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.28,
        letterSpacing: -0.25,
        color: primaryTextColor,
      ),
      headlineSmall: style(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.33,
        color: primaryTextColor,
      ),
      titleMedium: style(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.4,
        color: primaryTextColor,
      ),
      titleSmall: style(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.4,
        color: primaryTextColor,
      ),
      bodyLarge: style(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: primaryTextColor,
      ),
      bodyMedium: style(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: primaryTextColor,
      ),
      bodySmall: style(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: secondaryTextColor,
      ),
      labelLarge: style(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: primaryTextColor,
      ),
      labelMedium: style(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: 0.3,
        color: secondaryTextColor,
      ),
      labelSmall: style(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: 0.25,
        color: secondaryTextColor,
      ),
    );
  }

  /// Styl pro právní citace (např. `§ 34 odst. 1 písm. b)`).
  static TextStyle statuteLabel({
    required Color color,
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w600,
    bool useGoogleFonts = true,
  }) {
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: 0.45,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (!useGoogleFonts) return base;
    return GoogleFonts.spaceGrotesk(textStyle: base);
  }

  /// Tabulární číselný styl pro mzdy, odvody a počty tiketů.
  static TextStyle tabularNumber(TextStyle base) {
    return base.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

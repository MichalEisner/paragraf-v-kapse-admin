import 'package:material_ui/material_ui.dart';

/// Barevné tokeny sladěné s design systémem „Paragraf v kapse“ (DESIGN.md).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.card,
    required this.surfaceSubtle,
    required this.surfaceTintSoft,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.primaryDeep,
    required this.primarySoft,
    required this.secondary,
    required this.secondarySoft,
    required this.tertiary,
    required this.tertiarySoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
  });

  final Color canvas;
  final Color card;
  final Color surfaceSubtle;
  final Color surfaceTintSoft;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color primary;
  final Color primaryDeep;
  final Color primarySoft;
  final Color secondary;
  final Color secondarySoft;
  final Color tertiary;
  final Color tertiarySoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;

  static const light = AppPalette(
    canvas: Color(0xFFF8FAFC),
    card: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF1F5F9),
    surfaceTintSoft: Color(0xFFEFF4FF),
    border: Color(0xFFE2E8F0),
    borderStrong: Color(0xFFCBD5E1),
    textPrimary: Color(0xFF0B1C30),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF64748B),
    primary: Color(0xFF1E3A8A),
    primaryDeep: Color(0xFF00236F),
    primarySoft: Color(0xFFDCE1FF),
    secondary: Color(0xFF0D9488),
    secondarySoft: Color(0xFFE6FAF6),
    tertiary: Color(0xFFE11D48),
    tertiarySoft: Color(0xFFFFE4E6),
    warning: Color(0xFFD97706),
    warningSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0xFFFEE2E2),
  );

  static const dark = AppPalette(
    canvas: Color(0xFF0B1220),
    card: Color(0xFF131C2E),
    surfaceSubtle: Color(0xFF19243A),
    surfaceTintSoft: Color(0xFF1A2847),
    border: Color(0xFF1E293B),
    borderStrong: Color(0xFF334155),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFFCBD5E1),
    textMuted: Color(0xFF94A3B8),
    primary: Color(0xFF60A5FA),
    primaryDeep: Color(0xFF1E3A8A),
    primarySoft: Color(0xFF1E2E52),
    secondary: Color(0xFF2DD4BF),
    secondarySoft: Color(0xFF0E3330),
    tertiary: Color(0xFFFB7185),
    tertiarySoft: Color(0xFF3E1622),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF38290C),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF3F171B),
  );

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? card,
    Color? surfaceSubtle,
    Color? surfaceTintSoft,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? primary,
    Color? primaryDeep,
    Color? primarySoft,
    Color? secondary,
    Color? secondarySoft,
    Color? tertiary,
    Color? tertiarySoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
  }) {
    return AppPalette(
      canvas: canvas ?? this.canvas,
      card: card ?? this.card,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      surfaceTintSoft: surfaceTintSoft ?? this.surfaceTintSoft,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      primary: primary ?? this.primary,
      primaryDeep: primaryDeep ?? this.primaryDeep,
      primarySoft: primarySoft ?? this.primarySoft,
      secondary: secondary ?? this.secondary,
      secondarySoft: secondarySoft ?? this.secondarySoft,
      tertiary: tertiary ?? this.tertiary,
      tertiarySoft: tertiarySoft ?? this.tertiarySoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      card: Color.lerp(card, other.card, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      surfaceTintSoft: Color.lerp(surfaceTintSoft, other.surfaceTintSoft, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDeep: Color.lerp(primaryDeep, other.primaryDeep, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondarySoft: Color.lerp(secondarySoft, other.secondarySoft, t)!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      tertiarySoft: Color.lerp(tertiarySoft, other.tertiarySoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

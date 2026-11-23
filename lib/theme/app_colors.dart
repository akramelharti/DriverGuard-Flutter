import 'package:flutter/material.dart';

import '../models/enums.dart';

/// Design tokens for the DriverGuard look: a monochrome canvas (true black on
/// OLED in dark mode, soft grey with white cards in light mode), one vivid
/// accent, and semantic status colours used only to communicate driver state.
///
/// Every token exists in both palettes, so widgets switch at runtime through
/// `context.colors` without conditionals.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.card,
    required this.fill,
    required this.glass,
    required this.glassBorder,
    required this.separator,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.danger,
    required this.dangerSoft,
    required this.warning,
    required this.warningSoft,
    required this.safe,
    required this.safeSoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.shadow,
  });

  /// Page background.
  final Color background;

  /// Grouped containers (cards, list groups, nav bar).
  final Color card;

  /// Controls inside cards: segmented tracks, text fields, chips, icon wells.
  final Color fill;

  /// Translucent surfaces floating over the camera (used with a blur).
  final Color glass;

  /// Hairline around glass surfaces.
  final Color glassBorder;

  /// Hairline dividers between rows.
  final Color separator;

  /// The single brand colour (Xiaomi-style orange).
  final Color accent;
  final Color accentSoft;
  final Color onAccent;

  final Color danger;
  final Color dangerSoft;
  final Color warning;
  final Color warningSoft;
  final Color safe;
  final Color safeSoft;

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  /// Base colour for soft drop shadows (apply your own alpha).
  final Color shadow;

  static const AppColors dark = AppColors(
    background: Color(0xFF000000),
    card: Color(0xFF141416),
    fill: Color(0xFF222226),
    glass: Color.fromRGBO(22, 22, 24, 0.58),
    glassBorder: Color.fromRGBO(255, 255, 255, 0.10),
    separator: Color(0xFF232327),
    accent: Color(0xFFFF7419),
    accentSoft: Color.fromRGBO(255, 116, 25, 0.16),
    onAccent: Color(0xFFFFFFFF),
    danger: Color(0xFFFF4D4F),
    dangerSoft: Color.fromRGBO(255, 77, 79, 0.16),
    warning: Color(0xFFFFBF2E),
    warningSoft: Color.fromRGBO(255, 191, 46, 0.16),
    safe: Color(0xFF34D27B),
    safeSoft: Color.fromRGBO(52, 210, 123, 0.15),
    textPrimary: Color(0xFFF5F5F7),
    textSecondary: Color(0xFF9E9EA5),
    textMuted: Color(0xFF616168),
    shadow: Color(0xFF000000),
  );

  static const AppColors light = AppColors(
    background: Color(0xFFF2F2F5),
    card: Color(0xFFFFFFFF),
    fill: Color(0xFFF0F0F3),
    glass: Color.fromRGBO(255, 255, 255, 0.72),
    glassBorder: Color.fromRGBO(0, 0, 0, 0.06),
    separator: Color(0xFFEDEDF0),
    accent: Color(0xFFFF6900),
    accentSoft: Color.fromRGBO(255, 105, 0, 0.10),
    onAccent: Color(0xFFFFFFFF),
    danger: Color(0xFFE5383B),
    dangerSoft: Color.fromRGBO(229, 56, 59, 0.10),
    warning: Color(0xFFE3A008),
    warningSoft: Color.fromRGBO(227, 160, 8, 0.13),
    safe: Color(0xFF12B06A),
    safeSoft: Color.fromRGBO(18, 176, 106, 0.11),
    textPrimary: Color(0xFF0B0B0D),
    textSecondary: Color(0xFF6C6C73),
    textMuted: Color(0xFFA4A4AA),
    shadow: Color(0xFF0B0B14),
  );

  /// Status colour for an alert level.
  Color alert(AlertLevel level) => switch (level) {
        AlertLevel.danger => danger,
        AlertLevel.warning => warning,
        AlertLevel.safe => safe,
      };

  /// Soft tinted background for an alert level.
  Color alertSoft(AlertLevel level) => switch (level) {
        AlertLevel.danger => dangerSoft,
        AlertLevel.warning => warningSoft,
        AlertLevel.safe => safeSoft,
      };

  @override
  AppColors copyWith({
    Color? background,
    Color? card,
    Color? fill,
    Color? glass,
    Color? glassBorder,
    Color? separator,
    Color? accent,
    Color? accentSoft,
    Color? onAccent,
    Color? danger,
    Color? dangerSoft,
    Color? warning,
    Color? warningSoft,
    Color? safe,
    Color? safeSoft,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? shadow,
  }) =>
      AppColors(
        background: background ?? this.background,
        card: card ?? this.card,
        fill: fill ?? this.fill,
        glass: glass ?? this.glass,
        glassBorder: glassBorder ?? this.glassBorder,
        separator: separator ?? this.separator,
        accent: accent ?? this.accent,
        accentSoft: accentSoft ?? this.accentSoft,
        onAccent: onAccent ?? this.onAccent,
        danger: danger ?? this.danger,
        dangerSoft: dangerSoft ?? this.dangerSoft,
        warning: warning ?? this.warning,
        warningSoft: warningSoft ?? this.warningSoft,
        safe: safe ?? this.safe,
        safeSoft: safeSoft ?? this.safeSoft,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        textMuted: textMuted ?? this.textMuted,
        shadow: shadow ?? this.shadow,
      );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: mix(background, other.background),
      card: mix(card, other.card),
      fill: mix(fill, other.fill),
      glass: mix(glass, other.glass),
      glassBorder: mix(glassBorder, other.glassBorder),
      separator: mix(separator, other.separator),
      accent: mix(accent, other.accent),
      accentSoft: mix(accentSoft, other.accentSoft),
      onAccent: mix(onAccent, other.onAccent),
      danger: mix(danger, other.danger),
      dangerSoft: mix(dangerSoft, other.dangerSoft),
      warning: mix(warning, other.warning),
      warningSoft: mix(warningSoft, other.warningSoft),
      safe: mix(safe, other.safe),
      safeSoft: mix(safeSoft, other.safeSoft),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      shadow: mix(shadow, other.shadow),
    );
  }
}

/// `context.colors` / `context.isDark`.
extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

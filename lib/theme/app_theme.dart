import 'package:flutter/material.dart';

import 'app_colors.dart';

/// 4-pt spacing scale.
class Spacing {
  Spacing._();
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Horizontal page margin.
  static const double page = 20;
}

/// Corner radii — generous and soft, One UI style.
class Radii {
  Radii._();
  static const double sm = 12;
  static const double md = 18;
  static const double lg = 26;
  static const double xl = 32;
  static const double pill = 999;
}

/// Type scale. Headlines and large numbers use Inter Display (the cut drawn for
/// big sizes, with tighter spacing); everything else uses Inter. Colours are
/// applied at the call site: `AppText.h1.copyWith(color: ...)`.
class AppText {
  AppText._();

  static const String _text = 'Inter';
  static const String _display = 'InterDisplay';
  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  /// Hero headline (onboarding, home title).
  static const TextStyle display = TextStyle(
    fontFamily: _display,
    fontSize: 40,
    fontWeight: FontWeight.w600,
    letterSpacing: -1.3,
    height: 1.08,
  );

  /// Large page title.
  static const TextStyle h1 = TextStyle(
    fontFamily: _display,
    fontSize: 32,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.9,
    height: 1.1,
  );

  static const TextStyle h2 = TextStyle(
    fontFamily: _display,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.45,
    height: 1.2,
  );

  static const TextStyle h3 = TextStyle(
    fontFamily: _text,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.25,
    height: 1.3,
  );

  static const TextStyle body = TextStyle(
    fontFamily: _text,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.15,
    height: 1.4,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: _text,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.15,
    height: 1.35,
  );

  /// Supporting text, hints, metadata.
  static const TextStyle caption = TextStyle(
    fontFamily: _text,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.05,
    height: 1.4,
  );

  /// Small section headers and metric labels.
  static const TextStyle label = TextStyle(
    fontFamily: _text,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.05,
    height: 1.3,
  );

  /// Metric values (tabular figures so digits never jitter).
  static const TextStyle data = TextStyle(
    fontFamily: _display,
    fontSize: 28,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.8,
    height: 1.1,
    fontFeatures: _tabular,
  );

  /// Very large, light numerals (risk score, live readouts).
  static const TextStyle numeral = TextStyle(
    fontFamily: _display,
    fontSize: 52,
    fontWeight: FontWeight.w300,
    letterSpacing: -2,
    height: 1,
    fontFeatures: _tabular,
  );
}

/// Soft elevation used under floating controls.
List<BoxShadow> softShadow(AppColors c, {double strength = 1}) => [
      BoxShadow(
        color: c.shadow.withValues(alpha: 0.08 * strength),
        blurRadius: 24,
        offset: const Offset(0, 8),
      ),
      BoxShadow(
        color: c.shadow.withValues(alpha: 0.04 * strength),
        blurRadius: 4,
        offset: const Offset(0, 1),
      ),
    ];

/// Builds the Material theme for one palette; the palette rides along as a
/// [ThemeExtension] so `context.colors` works everywhere.
ThemeData buildAppTheme(AppColors c, Brightness brightness) {
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.accent,
    onSecondary: c.onAccent,
    error: c.danger,
    onError: Colors.white,
    surface: c.card,
    onSurface: c.textPrimary,
    onSurfaceVariant: c.textSecondary,
    outline: c.separator,
    outlineVariant: c.separator,
    surfaceContainerHighest: c.fill,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: c.background,
    canvasColor: c.background,
    dividerColor: c.separator,
    splashFactory: InkSparkle.splashFactory,
    highlightColor: Colors.transparent,
  );

  return base.copyWith(
    extensions: <ThemeExtension<dynamic>>[c],
    textTheme: base.textTheme.apply(
      fontFamily: 'Inter',
      bodyColor: c.textPrimary,
      displayColor: c.textPrimary,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
      titleTextStyle: AppText.h2.copyWith(color: c.textPrimary),
      contentTextStyle: AppText.body.copyWith(color: c.textSecondary),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.accent,
        textStyle: AppText.bodyMedium,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? c.accent : c.fill,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbIcon: const WidgetStatePropertyAll(null),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.accent,
      strokeCap: StrokeCap.round,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.accent,
      selectionColor: c.accentSoft,
      selectionHandleColor: c.accent,
    ),
  );
}

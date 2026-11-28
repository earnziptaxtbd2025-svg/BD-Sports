import 'package:flutter/material.dart';

/// Centralised design tokens for the Home Page. If the host project already
/// has a theme system, map these constants onto it (one file to change); no
/// widget in the feature hardcodes a colour.
abstract final class HomeColors {
  static const Color background = Color(0xFF0B0F14);
  static const Color backgroundSecondary = Color(0xFF111821);
  static const Color card = Color(0xFF151F2B);
  static const Color elevated = Color(0xFF1B2735);
  static const Color accent = Color(0xFF20D67B);
  static const Color accentSecondary = Color(0xFF27A7F5);
  static const Color textPrimary = Color(0xFFF5F7FA);
  static const Color textSecondary = Color(0xFFA5B0BE);

  /// Lower contrast: use only for non-essential decoration, never for content.
  static const Color textMuted = Color(0xFF718096);
  static const Color border = Color(0xFF263443);
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  /// Text/icon colour on top of [accent] surfaces.
  static const Color onAccent = Color(0xFF06140D);
  static const Color scrim = Color(0xFF05080C);
}

abstract final class HomeSpacing {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 20;
  static const double xxl = 28;
}

abstract final class HomeRadius {
  static const double s = 10;
  static const double m = 16;
  static const double l = 22;
  static const double pill = 999;
}

/// Type scale. Line heights are generous (>= 1.3) so Bangla conjuncts and
/// matras are never clipped.
abstract final class HomeText {
  static const TextStyle section = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.35,
    color: HomeColors.textPrimary,
  );
  static const TextStyle featuredTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    height: 1.3,
    color: HomeColors.textPrimary,
  );
  static const TextStyle cardTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.35,
    color: HomeColors.textPrimary,
  );
  static const TextStyle body = TextStyle(
    fontSize: 14,
    height: 1.45,
    color: HomeColors.textSecondary,
  );
  static const TextStyle meta = TextStyle(
    fontSize: 13,
    height: 1.4,
    color: HomeColors.textSecondary,
  );
  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: HomeColors.textSecondary,
  );
  static const TextStyle pill = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.35,
  );
  static const TextStyle button = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.35,
  );
}

abstract final class HomeTheme {
  /// Extends the app's existing theme with the dark Home palette so Material
  /// widgets (ripples, bottom sheets, refresh indicator) match, while keeping
  /// the app's font family.
  static ThemeData extend(ThemeData base) {
    return base.copyWith(
      scaffoldBackgroundColor: HomeColors.background,
      colorScheme: base.colorScheme.copyWith(
        brightness: Brightness.dark,
        primary: HomeColors.accent,
        onPrimary: HomeColors.onAccent,
        secondary: HomeColors.accentSecondary,
        surface: HomeColors.card,
        onSurface: HomeColors.textPrimary,
        error: HomeColors.error,
      ),
      dividerColor: HomeColors.border,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: HomeColors.card,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}

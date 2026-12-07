import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palette from DESIGN.md ("product shelf").
class AppColors {
  /// Page background.
  static const limestone = Color(0xFFE7EBE8);

  /// Raised surfaces.
  static const paper = Color(0xFFF5F7F5);

  /// Ink, inverted sections, device frames.
  static const basalt = Color(0xFF10221F);

  /// Accent for text >= 18px, graphics and fills.
  static const rose = Color(0xFFC2415D);

  /// Accent for small text.
  static const roseDeep = Color(0xFFA3304A);

  /// Secondary: links, status.
  static const wadi = Color(0xFF0E6B63);

  /// Secondary text.
  static const mute = Color(0xFF53625E);

  /// Hairlines.
  static const line = Color(0xFFC9D2CE);
}

/// Type scale 14/17/22/32/56/96. Larger steps shrink on narrow screens.
class AppType {
  static const double _minWidth = 360;
  static const double _maxWidth = 1280;

  /// Interpolates between [min] at 360px wide and [max] at 1280px wide.
  static double fluid(double width, double min, double max) {
    final t = ((width - _minWidth) / (_maxWidth - _minWidth)).clamp(0.0, 1.0);
    return min + (max - min) * t;
  }

  static TextStyle display(double size,
          {FontWeight weight = FontWeight.w800}) =>
      GoogleFonts.bricolageGrotesque(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: size * -0.02,
        height: size >= 48 ? 1.0 : 1.05,
        color: AppColors.basalt,
      );

  static TextStyle body(double size, {Color color = AppColors.basalt}) =>
      GoogleFonts.newsreader(
        fontSize: size,
        height: 1.55,
        color: color,
      );

  static TextStyle label(double size, {Color color = AppColors.basalt}) =>
      GoogleFonts.bricolageGrotesque(
        fontSize: size,
        fontWeight: FontWeight.w600,
        height: 1.2,
        color: color,
      );

  /// The name in the top bar.
  static TextStyle get wordmark =>
      display(17, weight: FontWeight.w700).copyWith(height: 1.2);

  /// Full TextTheme for a given viewport width.
  static TextTheme textTheme(double width) {
    double f(double min, double max) => fluid(width, min, max);
    return TextTheme(
      displayLarge: display(f(52, 96)),
      displayMedium: display(f(36, 56)),
      displaySmall: display(f(26, 32), weight: FontWeight.w700),
      headlineLarge: display(f(26, 32), weight: FontWeight.w700),
      headlineMedium: display(f(20, 22), weight: FontWeight.w700),
      headlineSmall: display(f(20, 22), weight: FontWeight.w700),
      titleLarge: display(f(20, 22), weight: FontWeight.w700),
      titleMedium: label(17),
      titleSmall: label(15),
      bodyLarge: body(18),
      bodyMedium: body(17),
      bodySmall: body(14, color: AppColors.mute),
      labelLarge: label(15),
      labelMedium: label(14),
      labelSmall: label(14, color: AppColors.mute),
    );
  }

  /// Body text should not run wider than about 62 characters.
  static const double measure = 560;
}

class AppTheme {
  static ThemeData get theme => themeFor(1280);

  /// Theme whose type scale matches [width].
  static ThemeData themeFor(double width) {
    final textTheme = AppType.textTheme(width);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.limestone,
      canvasColor: AppColors.limestone,
      primaryColor: AppColors.rose,
      colorScheme: const ColorScheme.light(
        primary: AppColors.rose,
        onPrimary: AppColors.paper,
        secondary: AppColors.wadi,
        onSecondary: AppColors.paper,
        surface: AppColors.paper,
        onSurface: AppColors.basalt,
        onSurfaceVariant: AppColors.mute,
        outline: AppColors.line,
        outlineVariant: AppColors.line,
        inverseSurface: AppColors.basalt,
        onInverseSurface: AppColors.limestone,
      ),
      textTheme: textTheme,
      dividerColor: AppColors.line,
      dividerTheme: const DividerThemeData(
        color: AppColors.line,
        thickness: 1,
        space: 1,
      ),
      focusColor: AppColors.rose.withValues(alpha: 0.12),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.rose,
        selectionColor: AppColors.rose.withValues(alpha: 0.22),
      ),
      splashFactory: NoSplash.splashFactory,
    );
  }
}

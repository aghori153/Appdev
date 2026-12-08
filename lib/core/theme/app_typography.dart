import 'package:flutter/material.dart';

/// Type scale. Inter is bundled in assets/fonts so text renders the same
/// offline and in tests.
abstract final class AppTypography {
  static const fontFamily = 'Inter';

  static TextTheme textTheme(Color text, Color muted) {
    return TextTheme(
      displaySmall: _style(
        32,
        FontWeight.w700,
        text,
        height: 1.15,
        spacing: -0.5,
      ),
      headlineMedium: _style(
        28,
        FontWeight.w700,
        text,
        height: 1.2,
        spacing: -0.4,
      ),
      headlineSmall: _style(
        24,
        FontWeight.w700,
        text,
        height: 1.25,
        spacing: -0.3,
      ),
      titleLarge: _style(20, FontWeight.w600, text, height: 1.3),
      titleMedium: _style(16, FontWeight.w600, text, height: 1.35),
      titleSmall: _style(14, FontWeight.w600, text, height: 1.35),
      bodyLarge: _style(16, FontWeight.w400, text, height: 1.5),
      bodyMedium: _style(14, FontWeight.w400, text, height: 1.5),
      bodySmall: _style(12, FontWeight.w400, muted, height: 1.4),
      labelLarge: _style(14, FontWeight.w600, text, height: 1.2),
      labelMedium: _style(12, FontWeight.w600, text, height: 1.2),
      labelSmall: _style(11, FontWeight.w500, muted, height: 1.2, spacing: 0.3),
    );
  }

  /// Large price figures on cards and the listing screen.
  static const price = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static TextStyle _style(
    double size,
    FontWeight weight,
    Color color, {
    double? height,
    double spacing = 0,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: spacing,
    );
  }
}

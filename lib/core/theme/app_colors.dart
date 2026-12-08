import 'package:flutter/material.dart';

/// Raw colour tokens. Widgets should not use these directly: read colours from
/// `Theme.of(context).colorScheme` or the [AppPalette] theme extension, so
/// light and dark mode both work.
abstract final class AppColors {
  // Brand
  static const primary = Color(0xFF2453FF); // BidCar blue
  static const accent = Color(0xFFFF8A00); // bid amber: live and highest offers

  // Status
  static const success = Color(0xFF12B76A);
  static const warning = Color(0xFFF79009);
  static const danger = Color(0xFFE5484D);

  // Neutrals, light
  static const ink = Color(0xFF0E1726);
  static const inkMuted = Color(0xFF5B6475);
  static const surfaceLight = Color(0xFFF6F7F9);
  static const cardLight = Color(0xFFFFFFFF);
  static const borderLight = Color(0xFFE3E6EC);

  // Neutrals, dark
  static const paper = Color(0xFFF2F4F8);
  static const paperMuted = Color(0xFF9AA3B5);
  static const surfaceDark = Color(0xFF0B1220);
  static const cardDark = Color(0xFF141C2E);
  static const borderDark = Color(0xFF243049);
}

/// Colours that Material's [ColorScheme] has no slot for.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.success,
    required this.warning,
    required this.bid,
    required this.mutedText,
    required this.skeletonBase,
    required this.skeletonHighlight,
  });

  final Color success;
  final Color warning;

  /// Highlight colour for live offers and the current highest bid.
  final Color bid;
  final Color mutedText;
  final Color skeletonBase;
  final Color skeletonHighlight;

  static const light = AppPalette(
    success: AppColors.success,
    warning: AppColors.warning,
    bid: AppColors.accent,
    mutedText: AppColors.inkMuted,
    skeletonBase: Color(0xFFE6E9EF),
    skeletonHighlight: Color(0xFFF5F6F9),
  );

  static const dark = AppPalette(
    success: AppColors.success,
    warning: AppColors.warning,
    bid: AppColors.accent,
    mutedText: AppColors.paperMuted,
    skeletonBase: Color(0xFF1C263B),
    skeletonHighlight: Color(0xFF27324A),
  );

  /// Shortcut: `AppPalette.of(context).bid`.
  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? light;

  @override
  AppPalette copyWith({
    Color? success,
    Color? warning,
    Color? bid,
    Color? mutedText,
    Color? skeletonBase,
    Color? skeletonHighlight,
  }) {
    return AppPalette(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      bid: bid ?? this.bid,
      mutedText: mutedText ?? this.mutedText,
      skeletonBase: skeletonBase ?? this.skeletonBase,
      skeletonHighlight: skeletonHighlight ?? this.skeletonHighlight,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      bid: Color.lerp(bid, other.bid, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      skeletonBase: Color.lerp(skeletonBase, other.skeletonBase, t)!,
      skeletonHighlight: Color.lerp(
        skeletonHighlight,
        other.skeletonHighlight,
        t,
      )!,
    );
  }
}

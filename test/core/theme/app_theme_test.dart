import 'package:bidcar/core/theme/app_colors.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (name, theme, palette) in [
    ('light', AppTheme.light, AppPalette.light),
    ('dark', AppTheme.dark, AppPalette.dark),
  ]) {
    group('$name theme', () {
      test('uses the brand colours', () {
        expect(theme.colorScheme.primary, AppColors.primary);
        expect(theme.colorScheme.secondary, AppColors.accent);
        expect(theme.colorScheme.error, AppColors.danger);
      });

      test('uses Inter for all text', () {
        expect(theme.textTheme.bodyMedium?.fontFamily, 'Inter');
        expect(theme.textTheme.titleLarge?.fontFamily, 'Inter');
      });

      test('carries the AppPalette extension', () {
        expect(theme.extension<AppPalette>(), palette);
      });
    });
  }

  test('light and dark use different brightness', () {
    expect(AppTheme.light.brightness, Brightness.light);
    expect(AppTheme.dark.brightness, Brightness.dark);
  });
}

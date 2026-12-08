import 'package:bidcar/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

extension PumpApp on WidgetTester {
  /// Pumps [child] inside a MaterialApp with the BidCar theme and a Scaffold,
  /// the way it appears in the real app.
  Future<void> pumpThemed(Widget child, {ThemeData? theme}) {
    return pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(body: child),
      ),
    );
  }
}

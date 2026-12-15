import 'package:alchemist/alchemist.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:bidcar/features/listings/presentation/spin/spin_viewer.dart';
import 'package:flutter/material.dart';

import '../helpers/test_images.dart';

const _hotspots = [
  DamageHotspot(
    id: 'bumper',
    frame: 0,
    x: 0.3,
    y: 0.7,
    title: 'Scratches',
    note: '',
    severity: DamageSeverity.minor,
  ),
  DamageHotspot(
    id: 'door',
    frame: 1,
    x: 0.55,
    y: 0.45,
    title: 'Dent',
    note: '',
    severity: DamageSeverity.moderate,
  ),
  DamageHotspot(
    id: 'lamp',
    frame: 35,
    x: 0.8,
    y: 0.35,
    title: 'Cracked lamp',
    note: '',
    severity: DamageSeverity.major,
  ),
];

Widget _viewer(ThemeData theme, {bool preload = false}) {
  return Theme(
    data: theme,
    // Fixed width and height: the golden table asks for natural sizes,
    // which a LayoutBuilder can't report, and a fixed box answers itself.
    child: SizedBox(
      width: 360,
      height: 225,
      child: SpinViewer(
        frames: TestImages.frames(36),
        hotspots: _hotspots,
        preload: preload,
        autoRotate: false,
      ),
    ),
  );
}

void main() {
  goldenTest(
    'spin viewer',
    fileName: 'spin_viewer',
    pumpBeforeTest: precacheImages,
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        GoldenTestScenario(
          name: 'light, three severities',
          child: _viewer(AppTheme.light),
        ),
        GoldenTestScenario(
          name: 'dark, three severities',
          child: _viewer(AppTheme.dark),
        ),
        GoldenTestScenario(
          name: 'loading',
          child: _viewer(AppTheme.light, preload: true),
        ),
      ],
    ),
  );
}

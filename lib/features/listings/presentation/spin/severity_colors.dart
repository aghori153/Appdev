import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/damage_hotspot.dart';

/// Yellow for minor damage, kept clearly apart from moderate's orange.
const _minorYellow = Color(0xFFEAB308);

/// Minor damage is yellow, moderate is orange, major is red: a scale a buyer
/// reads at a glance on the car.
Color severityColor(BuildContext context, DamageSeverity severity) {
  return switch (severity) {
    DamageSeverity.minor => _minorYellow,
    DamageSeverity.moderate => AppColors.accent,
    DamageSeverity.major => Theme.of(context).colorScheme.error,
  };
}

import 'package:equatable/equatable.dart';

/// How bad a damage point is. Drives the dot colour on the spin.
enum DamageSeverity {
  minor('Minor'),
  moderate('Moderate'),
  major('Major');

  const DamageSeverity(this.label);

  final String label;

  static DamageSeverity fromName(String? value) => DamageSeverity.values
      .firstWhere((s) => s.name == value, orElse: () => DamageSeverity.minor);
}

/// A damage point the inspector marked on one photo of the 360° spin.
class DamageHotspot extends Equatable {
  const DamageHotspot({
    required this.id,
    required this.frame,
    required this.x,
    required this.y,
    required this.title,
    required this.note,
    required this.severity,
    this.closeUpUrl,
  }) : assert(x >= 0 && x <= 1 && y >= 0 && y <= 1, 'x and y are 0..1');

  final String id;

  /// Index of the spin photo the damage was marked on.
  final int frame;

  /// Position on that photo, as a fraction of its width and height (0..1),
  /// so it works at any screen size.
  final double x;
  final double y;

  final String title;
  final String note;
  final DamageSeverity severity;

  /// Close-up photo of the damage. Null when the inspector took none.
  final String? closeUpUrl;

  @override
  List<Object?> get props => [
    id,
    frame,
    x,
    y,
    title,
    note,
    severity,
    closeUpUrl,
  ];
}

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

/// Which 360° spin a damage point sits on: walking around the car, or
/// looking around the cabin from the driver's seat.
enum SpinView {
  exterior,
  interior;

  static SpinView fromName(String? value) =>
      value == interior.name ? interior : exterior;
}

/// A damage point the inspector marked on one photo of a 360° spin.
class DamageHotspot extends Equatable {
  const DamageHotspot({
    required this.id,
    required this.frame,
    required this.x,
    required this.y,
    required this.title,
    required this.note,
    required this.severity,
    this.view = SpinView.exterior,
    this.closeUpUrl,
  }) : assert(x >= 0 && x <= 1 && y >= 0 && y <= 1, 'x and y are 0..1');

  final String id;

  /// The spin the damage was marked on.
  final SpinView view;

  /// Index of the photo in that spin the damage was marked on.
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
    view,
    frame,
    x,
    y,
    title,
    note,
    severity,
    closeUpUrl,
  ];
}

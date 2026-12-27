import '../../domain/entities/damage_hotspot.dart';

/// Bundled demo spin, rendered by `tool/render_demo_spin.py`: 36 photos of
/// a car 10° apart, and three damage points with their exact positions.
/// Lets the viewer be tried before real listings exist; seeded listings use
/// the same files.
abstract final class DemoSpin {
  static const frameCount = 36;

  static final frames = [
    for (var i = 0; i < frameCount; i++)
      'assets/demo/exterior/red/frame_${i.toString().padLeft(2, '0')}.jpg',
  ];

  static const hotspots = [
    DamageHotspot(
      id: 'rear-bumper',
      frame: 22,
      x: 0.4891,
      y: 0.8029,
      title: 'Scratches on rear bumper',
      note: 'Surface scratches about 12 cm long on the right of the rear bumper. Clear coat only; polishes out.',
      severity: DamageSeverity.minor,
      closeUpUrl: 'assets/demo/exterior/red/closeup_rear-bumper.jpg',
    ),
    DamageHotspot(
      id: 'front-door',
      frame: 33,
      x: 0.4386,
      y: 0.6274,
      title: 'Dent in front-left door',
      note: 'Shallow dent about 4 cm across below the handle. Paint intact; suitable for paintless dent repair.',
      severity: DamageSeverity.moderate,
      closeUpUrl: 'assets/demo/exterior/red/closeup_front-door.jpg',
    ),
    DamageHotspot(
      id: 'headlight',
      frame: 7,
      x: 0.5008,
      y: 0.7445,
      title: 'Cracked right headlight',
      note: 'Crack across the right headlight lens with some moisture inside. Lens replacement recommended.',
      severity: DamageSeverity.major,
      closeUpUrl: 'assets/demo/exterior/red/closeup_headlight.jpg',
    ),
  ];
}

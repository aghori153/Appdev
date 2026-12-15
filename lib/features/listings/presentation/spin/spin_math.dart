import '../../domain/entities/damage_hotspot.dart';

/// The arithmetic behind the 360° viewer, kept as pure functions so every
/// rule is unit-tested without building a widget.
///
/// The viewer tracks a continuous *position* measured in frames (12.4 means
/// "a bit past photo 12"). Dragging and flinging change the position; the
/// photo shown is the position rounded and wrapped into 0..frameCount-1.
abstract final class SpinMath {
  /// Wraps any whole number into 0..[frameCount]-1.
  ///
  /// Dart's `%` always returns a non-negative result for a positive divisor
  /// (`-1 % 36 == 35`), unlike C++ or `int.remainder` (`-1`). So no `+ n`
  /// trick is needed.
  static int wrap(int index, int frameCount) => index % frameCount;

  /// The photo to show for a continuous [position].
  static int frameAt(double position, int frameCount) =>
      wrap(position.round(), frameCount);

  /// How many pixels of finger movement advance one photo. One full turn
  /// takes [turnsPerWidth] widths of the viewer, so it feels the same on a
  /// phone and a tablet.
  static double pixelsPerFrame(
    double viewerWidth,
    int frameCount, {
    double turnsPerWidth = 1.2,
  }) {
    return viewerWidth * turnsPerWidth / frameCount;
  }

  /// New position after the finger moves [dx] pixels. Dragging left
  /// (negative dx) turns the car forward, like spinning a turntable.
  static double positionAfterDrag(
    double position,
    double dx,
    double pixelsPerFrame,
  ) {
    return position - dx / pixelsPerFrame;
  }

  /// Fling speed in frames per second from the finger's release speed.
  static double flingVelocity(double pixelsPerSecond, double pixelsPerFrame) {
    return -pixelsPerSecond / pixelsPerFrame;
  }

  /// Steps between two photos going the short way round:
  /// photos 1 and 35 of 36 are 2 apart, not 34.
  static int circularDistance(int a, int b, int frameCount) {
    final d = (wrap(a, frameCount) - wrap(b, frameCount)).abs();
    return d < frameCount - d ? d : frameCount - d;
  }

  /// Hotspots to draw on [frame]. A dot stays visible for [window] photos on
  /// each side of where it was marked, so it doesn't flicker while spinning.
  static List<DamageHotspot> visibleHotspots(
    List<DamageHotspot> hotspots,
    int frame,
    int frameCount, {
    int window = 1,
  }) {
    return [
      for (final h in hotspots)
        if (circularDistance(h.frame, frame, frameCount) <= window) h,
    ];
  }

  /// Keeps a zoomed photo's pan offset inside its edges. At [scale] 2 the
  /// photo is twice as big, so it can move half its size each way.
  static double clampPan(double offset, double size, double scale) {
    final limit = (scale - 1) * size / 2;
    return offset.clamp(-limit, limit);
  }
}

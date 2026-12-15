import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:bidcar/features/listings/presentation/spin/spin_math.dart';
import 'package:flutter_test/flutter_test.dart';

DamageHotspot hotspot(String id, int frame) => DamageHotspot(
  id: id,
  frame: frame,
  x: 0.5,
  y: 0.5,
  title: id,
  note: '',
  severity: DamageSeverity.minor,
);

void main() {
  group('wrap', () {
    test('keeps indexes inside 0..n-1', () {
      expect(SpinMath.wrap(0, 36), 0);
      expect(SpinMath.wrap(35, 36), 35);
    });

    test('wraps past the last photo back to 0', () {
      expect(SpinMath.wrap(36, 36), 0);
      expect(SpinMath.wrap(37, 36), 1);
      expect(SpinMath.wrap(72, 36), 0);
    });

    test('wraps below 0 to the last photo', () {
      expect(SpinMath.wrap(-1, 36), 35);
      expect(SpinMath.wrap(-37, 36), 35);
    });
  });

  group('frameAt', () {
    test('rounds a continuous position to the nearest photo', () {
      expect(SpinMath.frameAt(12.4, 36), 12);
      expect(SpinMath.frameAt(12.6, 36), 13);
    });

    test('wraps after rounding', () {
      expect(SpinMath.frameAt(35.6, 36), 0);
      expect(SpinMath.frameAt(-0.6, 36), 35);
    });
  });

  group('dragging', () {
    test('one full turn takes 1.2 viewer widths', () {
      // 360 px wide, 36 photos: 12 px per photo.
      expect(SpinMath.pixelsPerFrame(360, 36), 12);
    });

    test('dragging left advances, dragging right goes back', () {
      expect(SpinMath.positionAfterDrag(10, -24, 12), 12);
      expect(SpinMath.positionAfterDrag(10, 24, 12), 8);
    });

    test('a long drag left goes all the way round', () {
      final position = SpinMath.positionAfterDrag(0, -12.0 * 37, 12);
      expect(SpinMath.frameAt(position, 36), 1);
    });

    test('fling velocity follows the drag direction', () {
      expect(SpinMath.flingVelocity(-120, 12), 10);
      expect(SpinMath.flingVelocity(120, 12), -10);
    });
  });

  group('circularDistance', () {
    test('goes the short way round', () {
      expect(SpinMath.circularDistance(1, 35, 36), 2);
      expect(SpinMath.circularDistance(35, 1, 36), 2);
      expect(SpinMath.circularDistance(0, 18, 36), 18);
      expect(SpinMath.circularDistance(5, 5, 36), 0);
    });
  });

  group('visibleHotspots', () {
    final hotspots = [hotspot('bumper', 0), hotspot('door', 10)];

    test('shows a dot on its own photo and one photo either side', () {
      expect(SpinMath.visibleHotspots(hotspots, 10, 36), [hotspots[1]]);
      expect(SpinMath.visibleHotspots(hotspots, 11, 36), [hotspots[1]]);
      expect(SpinMath.visibleHotspots(hotspots, 12, 36), isEmpty);
    });

    test('works across the wrap-around', () {
      expect(SpinMath.visibleHotspots(hotspots, 35, 36), [hotspots[0]]);
    });

    test('a wider window shows dots for longer', () {
      expect(SpinMath.visibleHotspots(hotspots, 13, 36, window: 3), [
        hotspots[1],
      ]);
    });
  });

  group('clampPan', () {
    test('no movement allowed at normal size', () {
      expect(SpinMath.clampPan(50, 300, 1), 0);
    });

    test('at 2x the photo can move half its size each way', () {
      expect(SpinMath.clampPan(500, 300, 2), 150);
      expect(SpinMath.clampPan(-500, 300, 2), -150);
      expect(SpinMath.clampPan(40, 300, 2), 40);
    });
  });
}

import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:bidcar/features/listings/presentation/spin/spin_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_images.dart';

const _door = DamageHotspot(
  id: 'door',
  frame: 3,
  x: 0.5,
  y: 0.5,
  title: 'Dent in front-left door',
  note: 'Shallow dent below the handle.',
  severity: DamageSeverity.moderate,
);

/// 360 px wide viewer with 36 frames: exactly 12 px of drag per frame.
Future<void> pumpViewer(
  WidgetTester tester, {
  List<DamageHotspot> hotspots = const [],
  bool preload = false,
  bool autoRotate = false,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 360,
            child: SpinViewer(
              frames: TestImages.frames(36),
              hotspots: hotspots,
              preload: preload,
              autoRotate: autoRotate,
            ),
          ),
        ),
      ),
    ),
  );
}

String counter(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('spin-frame-counter'))).data!;

Finder get surface => find.byKey(const Key('spin-surface'));

/// Starts a one-finger drag and moves past the touch slop, so later moves
/// map exactly to frames.
Future<TestGesture> startDrag(WidgetTester tester) async {
  final gesture = await tester.startGesture(tester.getCenter(surface));
  await gesture.moveBy(const Offset(-30, 0));
  await tester.pump();
  return gesture;
}

int frameNumber(WidgetTester tester) =>
    int.parse(counter(tester).split(' / ').first);

/// Lifts the finger and waits out the double-tap window (300ms), which
/// otherwise leaves a timer running when the test ends.
Future<void> release(WidgetTester tester, TestGesture gesture) async {
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('starts on the first photo with the drag hint', (tester) async {
    await pumpViewer(tester);

    expect(counter(tester), '1 / 36');
    expect(find.text('Drag to rotate'), findsOneWidget);
    expect(find.text('360°'), findsOneWidget);
  });

  testWidgets('dragging left advances one photo per 12 px', (tester) async {
    await pumpViewer(tester);
    final gesture = await startDrag(tester);
    final before = frameNumber(tester);

    await gesture.moveBy(const Offset(-36, 0));
    await tester.pump();

    expect(frameNumber(tester), before + 3);
    expect(find.text('Drag to rotate'), findsNothing);
    await release(tester, gesture);
  });

  testWidgets('dragging right from the first photo wraps to the last', (
    tester,
  ) async {
    await pumpViewer(tester);
    final gesture = await tester.startGesture(tester.getCenter(surface));
    // Go right past the slop, then right again by exactly one more photo.
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    final afterSlop = frameNumber(tester);
    await gesture.moveBy(const Offset(12, 0));
    await tester.pump();

    final expected = afterSlop == 1 ? 36 : afterSlop - 1;
    expect(frameNumber(tester), expected);
    expect(frameNumber(tester), greaterThan(30));
    await release(tester, gesture);
  });

  testWidgets('a flick keeps turning after release, then stops', (
    tester,
  ) async {
    await pumpViewer(tester);

    await tester.fling(surface, const Offset(-120, 0), 1200);
    addTearDown(() => tester.pump(const Duration(milliseconds: 400)));
    final atRelease = frameNumber(tester);
    await tester.pump(const Duration(milliseconds: 200));
    final shortlyAfter = frameNumber(tester);
    expect(shortlyAfter, isNot(atRelease));

    await tester.pumpAndSettle();
    final stopped = frameNumber(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(frameNumber(tester), stopped);
  });

  testWidgets('a damage dot shows only on and next to its photo', (
    tester,
  ) async {
    await pumpViewer(tester, hotspots: [_door]);
    final dot = find.byKey(const Key('hotspot-door'));
    expect(dot, findsNothing); // photo 1 is 3 photos away

    final gesture = await startDrag(tester);
    final start = frameNumber(tester);
    // Move to photo 4 (index 3), where the dent was marked.
    await gesture.moveBy(Offset(-12.0 * (4 - start), 0));
    await tester.pump();
    expect(counter(tester), '4 / 36');
    expect(dot, findsOneWidget);
    await release(tester, gesture);
  });

  testWidgets('tapping a damage dot opens the inspector note', (tester) async {
    await pumpViewer(
      tester,
      hotspots: [
        const DamageHotspot(
          id: 'door',
          frame: 0,
          x: 0.5,
          y: 0.5,
          title: 'Dent in front-left door',
          note: 'Shallow dent below the handle.',
          severity: DamageSeverity.moderate,
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('hotspot-door')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('damage-sheet')), findsOneWidget);
    expect(find.text('Dent in front-left door'), findsOneWidget);
    expect(find.text('Moderate'), findsOneWidget);
    expect(find.text('Shallow dent below the handle.'), findsOneWidget);
  });

  testWidgets('after a double-tap zoom, dragging pans instead of turning', (
    tester,
  ) async {
    await pumpViewer(tester);

    await tester.tap(surface);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(surface);
    await tester.pumpAndSettle();

    final gesture = await startDrag(tester);
    await gesture.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(counter(tester), '1 / 36');
    await release(tester, gesture);
  });

  testWidgets('auto-rotates once around the car on open', (tester) async {
    await pumpViewer(tester, autoRotate: true);
    await tester.pump(); // post-frame callback starts the turn

    await tester.pump(const Duration(milliseconds: 1200));
    expect(counter(tester), isNot('1 / 36'));

    await tester.pumpAndSettle();
    expect(counter(tester), '1 / 36'); // a full turn ends where it started
  });

  testWidgets('shows load progress and blocks dragging until loaded', (
    tester,
  ) async {
    await pumpViewer(tester, preload: true);

    expect(find.byKey(const Key('spin-progress')), findsOneWidget);
    expect(find.textContaining('Loading 360° view'), findsOneWidget);
    expect(find.text('Drag to rotate'), findsNothing);

    // The loading overlay sits on top of the photo, so the drag lands on
    // it rather than the spin surface: that is exactly what's being tested.
    await tester.drag(surface, const Offset(-100, 0), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(counter(tester), '1 / 36');
  });
}

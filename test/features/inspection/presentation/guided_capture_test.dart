import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/inspection/presentation/camera/capture_service.dart';
import 'package:bidcar/features/inspection/presentation/widgets/angle_ring.dart';
import 'package:bidcar/features/inspection/presentation/widgets/guided_spin_capture.dart';
import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/inspection_fakes.dart';

void main() {
  late FakeCaptureService camera;

  setUp(() {
    camera = FakeCaptureService();
    sl.registerFactory<CaptureService>(() => camera);
  });
  tearDown(sl.reset);

  Future<List<String>> pumpCapture(
    WidgetTester tester, {
    SpinView view = SpinView.exterior,
    List<String> start = const [],
    VoidCallback? onDone,
  }) async {
    tester.view.physicalSize = const Size(844, 390); // Phone, sideways.
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final photos = [...start];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: GuidedSpinCapture(
              view: view,
              photos: List.of(photos),
              onPhotoTaken: (path) async => setState(() => photos.add(path)),
              onUndo: () => setState(photos.removeLast),
              onDone: onDone ?? () {},
              onClose: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump(); // Let the fake camera start.
    return photos;
  }

  testWidgets('shows the live preview, counter and first hint', (tester) async {
    await pumpCapture(tester);

    expect(find.byKey(const Key('fake-preview')), findsOneWidget);
    expect(find.text('Exterior spin · photo 1 of 36'), findsOneWidget);
    expect(find.textContaining('front-left corner'), findsOneWidget);
    expect(find.text('0/36'), findsOneWidget);
  });

  testWidgets('the shutter adds a photo and moves the guide on', (
    tester,
  ) async {
    final photos = await pumpCapture(tester);

    await tester.tap(find.byKey(const Key('shutter')));
    await tester.pump();

    expect(photos, ['/tmp/shot_0.jpg']);
    expect(find.text('Exterior spin · photo 2 of 36'), findsOneWidget);
    expect(find.text('1/36'), findsOneWidget);
    expect(find.byKey(const Key('onion-skin')), findsOneWidget);
  });

  testWidgets('undo is off until a photo is taken', (tester) async {
    final photos = await pumpCapture(tester);
    final undo = find.descendant(
      of: find.byKey(const Key('spin-undo')),
      matching: find.byType(IconButton),
    );

    expect(tester.widget<IconButton>(undo).onPressed, isNull);

    await tester.tap(find.byKey(const Key('shutter')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('spin-undo')));
    await tester.pump();

    expect(photos, isEmpty);
  });

  testWidgets('a full spin offers Continue instead of the shutter', (
    tester,
  ) async {
    var done = false;
    await pumpCapture(
      tester,
      view: SpinView.interior,
      start: fakePhotos('int', 12),
      onDone: () => done = true,
    );

    expect(find.text('All 12 photos taken'), findsOneWidget);
    expect(find.byKey(const Key('shutter')), findsNothing);

    await tester.tap(find.byKey(const Key('spin-continue')));
    expect(done, isTrue);
  });

  testWidgets('the camera is released in the background and reopened', (
    tester,
  ) async {
    await pumpCapture(tester);
    expect(camera.starts, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(camera.running, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(camera.starts, 2);
    expect(camera.running, isTrue);
    expect(find.byKey(const Key('fake-preview')), findsOneWidget);
  });

  testWidgets('a refused camera explains how to turn it on', (tester) async {
    camera.failWith = const CameraUnavailable(
      'Camera access is off. Turn it on in Settings, Apps, BidCar, '
      'Permissions.',
      permissionDenied: true,
    );
    await pumpCapture(tester);

    expect(find.textContaining('Camera access is off'), findsOneWidget);
    expect(find.byIcon(Icons.no_photography_outlined), findsOneWidget);

    camera.failWith = null;
    await tester.tap(find.byKey(const Key('camera-retry')));
    await tester.pump();

    expect(find.byKey(const Key('fake-preview')), findsOneWidget);
  });

  group('spinHint', () {
    test('names the key angles on the walk round', () {
      expect(spinHint(SpinView.exterior, 9), contains('front right'));
      expect(spinHint(SpinView.exterior, 18), contains('rear'));
      expect(spinHint(SpinView.exterior, 1), contains('small step'));
    });

    test('interior turns 30° at a time', () {
      expect(spinHint(SpinView.interior, 0), contains("driver's seat"));
      expect(spinHint(SpinView.interior, 3), contains('30°'));
    });
  });

  testWidgets('AngleRing announces progress to screen readers', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AngleRing(taken: 7, total: 36)),
    );
    expect(find.bySemanticsLabel('7 of 36 photos taken'), findsOneWidget);
  });
}

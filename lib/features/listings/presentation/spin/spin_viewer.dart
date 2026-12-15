import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/damage_hotspot.dart';
import 'damage_sheet.dart';
import 'severity_colors.dart';
import 'spin_image.dart';
import 'spin_math.dart';

/// 360° viewer: about 36 photos taken around a car. Drag to turn it, flick
/// to let it spin and slow down, pinch or double-tap to zoom, tap a damage
/// dot to see the inspector's note.
class SpinViewer extends StatefulWidget {
  const SpinViewer({
    super.key,
    required this.frames,
    this.hotspots = const [],
    this.aspectRatio = 16 / 10,
    this.preload = true,
    this.autoRotate = true,
    this.onHotspotTap,
  });

  /// The spin photos, in order around the car.
  final List<ImageProvider> frames;
  final List<DamageHotspot> hotspots;
  final double aspectRatio;

  /// Load every photo before allowing a spin, so it never flickers. Tests
  /// turn this off because images don't decode in widget tests.
  final bool preload;

  /// Turn once around the car when it has loaded, to show it's a 360° view.
  final bool autoRotate;

  /// Defaults to opening the damage sheet.
  final ValueChanged<DamageHotspot>? onHotspotTap;

  @override
  State<SpinViewer> createState() => _SpinViewerState();
}

class _SpinViewerState extends State<SpinViewer>
    with SingleTickerProviderStateMixin {
  static const _maxZoom = 4.0;
  static const _doubleTapZoom = 2.5;
  static const _maxFlingFramesPerSecond = 40.0;

  /// Drives both the fling and the auto-rotate. Unbounded because the
  /// position keeps growing as the car goes round.
  late final AnimationController _motion = AnimationController.unbounded(
    vsync: this,
  )..addListener(_onMotion);

  double _position = 0;
  double _width = 1;
  int _loaded = 0;
  bool _preloadStarted = false;
  bool _interacted = false;

  double _scale = 1;
  double _baseScale = 1;
  Offset _pan = Offset.zero;
  bool _spinGesture = false;

  int get _frameCount => widget.frames.length;
  int get _frame => SpinMath.frameAt(_position, _frameCount);
  bool get _ready => !widget.preload || _loaded >= _frameCount;
  bool get _zoomed => _scale > 1.01;
  double get _pixelsPerFrame => SpinMath.pixelsPerFrame(_width, _frameCount);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // precacheImage needs a context with MediaQuery, so this runs here rather
    // than in initState. The flag makes sure it only starts once.
    if (_preloadStarted) return;
    _preloadStarted = true;
    if (widget.preload) {
      for (final frame in widget.frames) {
        precacheImage(frame, context, onError: (_, _) {}).whenComplete(() {
          if (!mounted) return;
          setState(() => _loaded++);
          if (_ready) _startAutoRotate();
        });
      }
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startAutoRotate());
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _onMotion() => setState(() => _position = _motion.value);

  void _startAutoRotate() {
    if (!mounted || !widget.autoRotate || _interacted) return;
    _motion.value = _position;
    _motion.animateTo(
      _position + _frameCount,
      duration: const Duration(milliseconds: 2400),
      curve: Curves.easeInOut,
    );
  }

  void _onScaleStart(ScaleStartDetails details) {
    _motion.stop();
    _baseScale = _scale;
    _spinGesture = false;
    setState(() => _interacted = true);
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      if (details.pointerCount >= 2) {
        // Two fingers: pinch zoom, and move with the fingers.
        _scale = (_baseScale * details.scale).clamp(1.0, _maxZoom);
        _movePan(details.focalPointDelta);
      } else if (_zoomed) {
        // One finger while zoomed: look around the photo instead of turning.
        _movePan(details.focalPointDelta);
      } else {
        // One finger at normal size: turn the car.
        _spinGesture = true;
        _position = SpinMath.positionAfterDrag(
          _position,
          details.focalPointDelta.dx,
          _pixelsPerFrame,
        );
      }
    });
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (!_zoomed) {
      setState(() {
        _scale = 1;
        _pan = Offset.zero;
      });
    }
    if (!_spinGesture) return;

    final velocity = SpinMath.flingVelocity(
      details.velocity.pixelsPerSecond.dx,
      _pixelsPerFrame,
    ).clamp(-_maxFlingFramesPerSecond, _maxFlingFramesPerSecond);
    if (velocity.abs() < 1) return;

    // Keep spinning at the release speed and slow down like a turntable:
    // the speed drops to 15% of its value each second.
    _motion.value = _position;
    _motion.animateWith(FrictionSimulation(0.15, _position, velocity));
  }

  void _onDoubleTap() {
    _motion.stop();
    setState(() {
      _interacted = true;
      _scale = _zoomed ? 1 : _doubleTapZoom;
      _pan = Offset.zero;
    });
  }

  void _movePan(Offset delta) {
    final height = _width / widget.aspectRatio;
    final next = _pan + delta;
    _pan = Offset(
      SpinMath.clampPan(next.dx, _width, _scale),
      SpinMath.clampPan(next.dy, height, _scale),
    );
  }

  void _openHotspot(DamageHotspot hotspot) {
    if (widget.onHotspotTap != null) {
      widget.onHotspotTap!(hotspot);
      return;
    }
    final closeUp = hotspot.closeUpUrl;
    showDamageSheet(
      context,
      hotspot,
      closeUp: closeUp == null ? null : spinImage(closeUp),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth;
        final height = _width / widget.aspectRatio;
        final visible = _ready
            ? SpinMath.visibleHotspots(widget.hotspots, _frame, _frameCount)
            : const <DamageHotspot>[];
        final zoom = Matrix4.identity()
          ..translateByDouble(_pan.dx, _pan.dy, 0, 1)
          ..scaleByDouble(_scale, _scale, 1, 1);

        return AspectRatio(
          aspectRatio: widget.aspectRatio,
          child: ClipRRect(
            borderRadius: AppRadius.card,
            child: ColoredBox(
              color: theme.colorScheme.surfaceContainerHighest,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    key: const Key('spin-surface'),
                    behavior: HitTestBehavior.opaque,
                    onScaleStart: _ready ? _onScaleStart : null,
                    onScaleUpdate: _ready ? _onScaleUpdate : null,
                    onScaleEnd: _ready ? _onScaleEnd : null,
                    onDoubleTap: _ready ? _onDoubleTap : null,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: zoom,
                      child: Image(
                        image: widget.frames[_frame],
                        fit: BoxFit.cover,
                        // Keep the old photo on screen until the next one is
                        // ready: no blank flashes while turning.
                        gaplessPlayback: true,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                  // Damage dots sit in their own layer above the photo, with
                  // the same zoom. Outside the double-tap detector, a tap on a
                  // dot opens at once instead of waiting 300ms to rule out a
                  // double-tap. Taps between dots fall through to the photo.
                  Transform(
                    alignment: Alignment.center,
                    transform: zoom,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        for (final hotspot in visible)
                          Positioned(
                            left: hotspot.x * _width - _HotspotDot.size / 2,
                            top: hotspot.y * height - _HotspotDot.size / 2,
                            child: _HotspotDot(
                              hotspot: hotspot,
                              onTap: () => _openHotspot(hotspot),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Positioned(
                    left: AppSpacing.md,
                    top: AppSpacing.md,
                    child: _Badge(child: Text('360°')),
                  ),
                  Positioned(
                    right: AppSpacing.md,
                    bottom: AppSpacing.md,
                    child: _Badge(
                      child: Text(
                        '${_frame + 1} / $_frameCount',
                        key: const Key('spin-frame-counter'),
                      ),
                    ),
                  ),
                  if (_ready && !_interacted)
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: AppSpacing.md,
                      child: Center(
                        child: _Badge(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.swipe_rounded, size: 16),
                              SizedBox(width: AppSpacing.xs),
                              Text('Drag to rotate'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (!_ready)
                    _LoadingOverlay(loaded: _loaded, total: _frameCount),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A tappable damage marker. The visible dot is 18px; the tap area is 36px,
/// big enough for a thumb.
class _HotspotDot extends StatelessWidget {
  const _HotspotDot({required this.hotspot, required this.onTap});

  static const double size = 36;

  final DamageHotspot hotspot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(context, hotspot.severity);
    return Semantics(
      button: true,
      label: '${hotspot.severity.label} damage: ${hotspot.title}',
      child: GestureDetector(
        key: Key('hotspot-${hotspot.id}'),
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.45),
                    blurRadius: 8,
                    spreadRadius: 3,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small dark pill used for the 360° badge, counter and hint.
class _Badge extends StatelessWidget {
  const _Badge({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: DefaultTextStyle.merge(
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: Colors.white),
          child: IconTheme.merge(
            data: const IconThemeData(color: Colors.white),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _LoadingOverlay extends StatelessWidget {
  const _LoadingOverlay({required this.loaded, required this.total});

  final int loaded;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 160,
              child: LinearProgressIndicator(
                key: const Key('spin-progress'),
                value: total == 0 ? null : loaded / total,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            AppSpacing.gapSm,
            Text(
              'Loading 360° view  $loaded/$total',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

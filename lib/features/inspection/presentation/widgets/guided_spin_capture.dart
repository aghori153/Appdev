import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../listings/domain/entities/damage_hotspot.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../domain/entities/inspection_capture.dart';
import '../camera/camera_host.dart';
import 'angle_ring.dart';

/// Full-screen guided capture of one 360° spin.
///
/// Held sideways, because the spin viewer shows wide photos. The last photo
/// is laid faintly over the live camera ("onion skin"), so each new photo
/// lines up with the one before and the spin turns smoothly.
class GuidedSpinCapture extends StatefulWidget {
  const GuidedSpinCapture({
    super.key,
    required this.view,
    required this.photos,
    required this.onPhotoTaken,
    required this.onUndo,
    required this.onDone,
    required this.onClose,
    this.extraAction,
  });

  final SpinView view;
  final List<String> photos;
  final Future<void> Function(String tempPath) onPhotoTaken;
  final VoidCallback onUndo;

  /// "Continue" once every photo is taken.
  final VoidCallback onDone;
  final VoidCallback onClose;

  /// An extra button under the shutter ("Skip" for the interior spin).
  final Widget? extraAction;

  int get total => view == SpinView.exterior
      ? CaptureSpec.exteriorFrames
      : CaptureSpec.interiorFrames;

  @override
  State<GuidedSpinCapture> createState() => _GuidedSpinCaptureState();
}

class _GuidedSpinCaptureState extends State<GuidedSpinCapture> {
  bool _onionSkin = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    // An empty list gives the orientation choice back to the phone.
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _shoot(CameraHandle camera) async {
    if (_saving) return;
    final path = await camera.takePicture();
    if (path == null || !mounted) return;
    unawaited(HapticFeedback.lightImpact());
    setState(() => _saving = true);
    try {
      await widget.onPhotoTaken(path);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final taken = widget.photos.length;
    final complete = taken >= widget.total;
    final title = widget.view == SpinView.exterior
        ? 'Exterior spin'
        : 'Interior spin';

    return CameraHost(
      builder: (context, camera) {
        return ColoredBox(
          color: Colors.black,
          child: Stack(
            children: [
              Center(
                child: Stack(
                  children: [
                    camera.preview,
                    if (_onionSkin && taken > 0 && camera.ready && !complete)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: 0.35,
                            child: Image.file(
                              File(widget.photos.last),
                              key: const Key('onion-skin'),
                              fit: BoxFit.cover,
                              cacheWidth: 640,
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              // Top bar: close, title, hint.
              Positioned(
                left: AppSpacing.lg,
                top: AppSpacing.lg,
                right: 140,
                child: Row(
                  children: [
                    _RoundButton(
                      key: const Key('spin-close'),
                      icon: Icons.close,
                      tooltip: 'Back',
                      onPressed: widget.onClose,
                    ),
                    AppSpacing.gapMd,
                    Flexible(
                      child: _Pill(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              complete
                                  ? '$title · done'
                                  : '$title · photo ${taken + 1} of '
                                        '${widget.total}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (!complete)
                              Text(
                                spinHint(widget.view, taken),
                                key: const Key('spin-hint'),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Right column: progress ring, shutter, undo.
              Positioned(
                right: AppSpacing.lg,
                top: 0,
                bottom: 0,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AngleRing(taken: taken, total: widget.total, size: 72),
                    AppSpacing.gapLg,
                    _Shutter(
                      enabled: camera.ready && !camera.busy && !_saving,
                      busy: camera.busy || _saving,
                      visible: !complete,
                      onPressed: () => _shoot(camera),
                    ),
                    AppSpacing.gapLg,
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _RoundButton(
                          key: const Key('spin-undo'),
                          icon: Icons.undo,
                          tooltip: 'Retake last photo',
                          onPressed: taken == 0 || _saving
                              ? null
                              : widget.onUndo,
                        ),
                        AppSpacing.gapSm,
                        _RoundButton(
                          key: const Key('spin-onion'),
                          icon: _onionSkin
                              ? Icons.layers
                              : Icons.layers_clear_outlined,
                          tooltip: 'Show last photo as a guide',
                          onPressed: () =>
                              setState(() => _onionSkin = !_onionSkin),
                        ),
                      ],
                    ),
                    if (widget.extraAction != null) ...[
                      AppSpacing.gapSm,
                      widget.extraAction!,
                    ],
                  ],
                ),
              ),
              if (complete)
                Center(
                  child: _Pill(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle,
                          color: Colors.white,
                          size: 40,
                        ),
                        AppSpacing.gapSm,
                        Text(
                          'All ${widget.total} photos taken',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        AppSpacing.gapLg,
                        FilledButton(
                          key: const Key('spin-continue'),
                          style: AppTheme.compactButton,
                          onPressed: widget.onDone,
                          child: const Text('Continue'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// What to do for the next photo of a spin.
String spinHint(SpinView view, int index) {
  if (view == SpinView.interior) {
    return index == 0
        ? "Sit in the driver's seat and face the windscreen"
        : 'Turn about 30° to your right';
  }
  if (index == 0) {
    return 'Stand at the front-left corner with the whole car in frame';
  }
  const total = CaptureSpec.exteriorFrames;
  const labels = Listing.keyAngleLabels;
  for (var k = 1; k < labels.length; k++) {
    if ((k * total / labels.length).round() == index) {
      return 'Key angle: ${labels[k].toLowerCase()} view';
    }
  }
  return 'Take a small step to your right, car in the middle';
}

class _Shutter extends StatelessWidget {
  const _Shutter({
    required this.enabled,
    required this.busy,
    required this.visible,
    required this.onPressed,
  });

  final bool enabled;
  final bool busy;
  final bool visible;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.square(dimension: 72);
    return Semantics(
      button: true,
      label: 'Take photo',
      child: GestureDetector(
        key: const Key('shutter'),
        onTap: enabled ? onPressed : null,
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          padding: const EdgeInsets.all(5),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: enabled ? Colors.white : Colors.white38,
            ),
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(strokeWidth: 3),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.black54,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.black26,
        disabledForegroundColor: Colors.white38,
      ),
      icon: Icon(icon),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.black54,
        borderRadius: AppRadius.card,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

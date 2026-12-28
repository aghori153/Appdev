import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import 'capture_service.dart';

/// What [CameraHost] hands to its builder.
class CameraHandle {
  const CameraHandle({
    required this.ready,
    required this.busy,
    required this.preview,
    required this.takePicture,
  });

  /// The camera is open and can take a photo.
  final bool ready;

  /// A photo is being taken; the shutter should ignore taps.
  final bool busy;
  final Widget preview;

  /// Takes a photo and returns its temporary path, or null if it failed
  /// (the error is shown to the user).
  final Future<String?> Function() takePicture;
}

/// Owns the camera for as long as it's on screen.
///
/// Android and iOS take the camera away when the app goes into the
/// background, and the old controller stays dead even though it isn't null.
/// So the camera is closed when the app is paused and opened again, as a
/// new controller, when the app comes back.
class CameraHost extends StatefulWidget {
  const CameraHost({super.key, required this.builder});

  final Widget Function(BuildContext context, CameraHandle camera) builder;

  @override
  State<CameraHost> createState() => _CameraHostState();
}

class _CameraHostState extends State<CameraHost> with WidgetsBindingObserver {
  final CaptureService _service = sl<CaptureService>();
  bool _ready = false;
  bool _busy = false;

  /// True while opening. The permission prompt itself pauses and resumes
  /// the app, which must not start a second camera on top of the first.
  bool _starting = false;
  CameraUnavailable? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _stop();
      case AppLifecycleState.resumed:
        // Also after a "denied" error: the user may have just turned the
        // permission on in Settings.
        if (!_ready) _start();
      case AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    if (mounted && _error != null) setState(() => _error = null);
    try {
      await _service.start();
      if (mounted) setState(() => _ready = true);
    } on CameraUnavailable catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      _starting = false;
    }
  }

  Future<void> _stop() async {
    if (!_ready || _starting) return;
    if (mounted) setState(() => _ready = false);
    await _service.stop();
  }

  Future<String?> _takePicture() async {
    if (!_ready || _busy) return null;
    setState(() => _busy = true);
    try {
      return await _service.takePicture();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("That photo didn't save. Try again.")),
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _service.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    if (error != null) {
      return _CameraError(error: error, onRetry: _start);
    }
    return widget.builder(
      context,
      CameraHandle(
        ready: _ready,
        busy: _busy,
        preview: _ready
            ? _service.buildPreview()
            : const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
        takePicture: _takePicture,
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error, required this.onRetry});

  final CameraUnavailable error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: AppSpacing.screen,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                error.permissionDenied
                    ? Icons.no_photography_outlined
                    : Icons.videocam_off_outlined,
                color: Colors.white,
                size: 48,
              ),
              AppSpacing.gapMd,
              Text(
                error.message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              AppSpacing.gapLg,
              FilledButton(
                key: const Key('camera-retry'),
                onPressed: onRetry,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

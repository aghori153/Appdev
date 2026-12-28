import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

import 'capture_service.dart';

/// [CaptureService] on the real camera, through the `camera` plugin.
class CameraCaptureService implements CaptureService {
  CameraController? _controller;

  @override
  Future<void> start() async {
    if (_controller?.value.isInitialized ?? false) return;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw const CameraUnavailable('This device has no camera.');
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        // 1920x1080 is plenty: photos are shrunk to 1280 or 1600 wide
        // before upload, and higher presets are slower to save.
        ResolutionPreset.veryHigh,
        enableAudio: false,
      );
      _controller = controller;
      await controller.initialize();
      // Flash off: reflections on paint hide scratches.
      await controller.setFlashMode(FlashMode.off);
    } on CameraException catch (e) {
      _controller = null;
      final denied =
          e.code.contains('AccessDenied') || e.code.contains('Restricted');
      throw CameraUnavailable(
        denied
            ? 'Camera access is off. Turn it on in Settings, Apps, BidCar, '
                  'Permissions.'
            : 'The camera could not start (${e.code}).',
        permissionDenied: denied,
      );
    }
  }

  @override
  Future<void> stop() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }

  @override
  Future<String> takePicture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      throw const CameraUnavailable('The camera is not ready.');
    }
    final file = await controller.takePicture();
    return file.path;
  }

  @override
  Widget buildPreview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return CameraPreview(controller);
  }
}

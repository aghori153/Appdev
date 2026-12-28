import 'package:flutter/widgets.dart';

/// The camera couldn't be opened. [permissionDenied] means the user said
/// no to camera access, which only Settings can undo.
class CameraUnavailable implements Exception {
  const CameraUnavailable(this.message, {this.permissionDenied = false});

  final String message;
  final bool permissionDenied;

  @override
  String toString() => 'CameraUnavailable: $message';
}

/// The phone's back camera, hidden behind an interface so widget tests can
/// use a fake: tests have no camera hardware.
abstract interface class CaptureService {
  /// Opens the camera. Throws [CameraUnavailable].
  Future<void> start();

  /// Releases the camera so other apps (or the next screen) can use it.
  Future<void> stop();

  /// Takes a photo and returns the path of the file, in a temporary folder.
  Future<String> takePicture();

  /// The live preview, sized to the camera's shape. Only valid between
  /// [start] and [stop].
  Widget buildPreview();
}

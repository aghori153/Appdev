import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_spacing.dart';
import '../camera/camera_host.dart';

/// Takes one photo and returns its temporary path (or null if the inspector
/// backs out). Used for the labelled interior shots and damage close-ups.
class SingleShotCameraPage extends StatelessWidget {
  const SingleShotCameraPage({super.key, required this.title, this.hint});

  final String title;
  final String? hint;

  /// Opens the camera and waits for the photo.
  static Future<String?> open(
    BuildContext context, {
    required String title,
    String? hint,
  }) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => SingleShotCameraPage(title: title, hint: hint),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title),
      ),
      body: CameraHost(
        builder: (context, camera) => Column(
          children: [
            Expanded(child: Center(child: camera.preview)),
            if (hint != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Text(
                  hint!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: IconButton.filled(
                key: const Key('single-shutter'),
                iconSize: 36,
                tooltip: 'Take photo',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                ),
                onPressed: camera.ready && !camera.busy
                    ? () async {
                        final navigator = Navigator.of(context);
                        final path = await camera.takePicture();
                        if (path == null) return;
                        unawaited(HapticFeedback.lightImpact());
                        navigator.pop(path);
                      }
                    : null,
                icon: const Icon(Icons.camera_alt),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:typed_data';

import '../entities/inspection_capture.dart';

/// Stores photos somewhere public and returns their URL. Supabase Storage
/// in the app, an in-memory fake in tests.
abstract interface class PhotoStorage {
  /// Uploads [bytes] as `cars/<listingId>/<key>.jpg` and returns its
  /// public URL. Uploading the same key twice returns the same URL.
  Future<String> upload({
    required String listingId,
    required String key,
    required Uint8List bytes,
  });
}

/// How hard to squeeze a photo. The photo is scaled down until it just
/// covers [minWidth] x [minHeight], keeping its shape.
enum PhotoKind {
  /// Spin frames: many of them, shown at screen size.
  spinFrame(minWidth: 1280, minHeight: 720, quality: 78),

  /// Interior shots and damage close-ups: zoomable, so sharper.
  still(minWidth: 1600, minHeight: 900, quality: 82);

  const PhotoKind({
    required this.minWidth,
    required this.minHeight,
    required this.quality,
  });

  final int minWidth;
  final int minHeight;
  final int quality;
}

/// Shrinks a camera photo (about 4 MB) to a JPEG of about 150 KB.
abstract interface class ImageCompressor {
  Future<Uint8List> compress(String path, PhotoKind kind);
}

/// Keeps an in-progress capture on the phone, so closing the app or a
/// failed upload never loses the photos.
abstract interface class CaptureDraftStore {
  /// Moves a photo the camera just took ([sourcePath], in a temporary
  /// folder the phone may clear) into the draft, and returns its new path.
  /// [prefix] starts its name (`ext`, `int`, `shot_dashboard`...); the name
  /// is unique every time.
  Future<String> keepPhoto(String requestId, String prefix, String sourcePath);

  Future<InspectionCapture?> load(String requestId);
  Future<void> save(InspectionCapture capture);

  /// Deletes a photo file that is no longer used (retaken or undone).
  Future<void> deletePhoto(String path);

  /// Deletes the draft and its photos once the listing is published.
  Future<void> clear(String requestId);
}

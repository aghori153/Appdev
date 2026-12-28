import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

import '../../domain/services/photo_services.dart';

/// Compresses photos with the phone's own image code (Android's Bitmap,
/// iOS's UIImage). It runs outside Dart, so the UI keeps drawing frames
/// while 60 photos are squeezed.
class NativeImageCompressor implements ImageCompressor {
  const NativeImageCompressor();

  @override
  Future<Uint8List> compress(String path, PhotoKind kind) async {
    final bytes = await FlutterImageCompress.compressWithFile(
      path,
      minWidth: kind.minWidth,
      minHeight: kind.minHeight,
      quality: kind.quality,
    );
    if (bytes == null || bytes.isEmpty) {
      throw Exception('Could not read the photo at $path');
    }
    return bytes;
  }
}

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Golden comparator that ignores invisible colour noise but still catches
/// real visual changes.
///
/// Windows, macOS and Linux decode and scale photos with slightly different
/// rounding, so the same screen can differ by a few colour steps (e.g.
/// 5/255) in many pixels. A plain comparison fails on any difference; one
/// that only counts differing pixels can't tell noise from a real change.
/// This one does both checks:
///
/// * a pixel only counts as different if some channel differs by more than
///   [colorTolerance] (out of 255);
/// * the test fails if more than [maxDiffRatio] of pixels count as different.
class TolerantGoldenComparator extends LocalFileComparator {
  TolerantGoldenComparator(
    super.testFile, {
    this.colorTolerance = 16,
    this.maxDiffRatio = 0.001,
  });

  /// Keeps the folder of the comparator flutter_test created for this file.
  factory TolerantGoldenComparator.fromExisting(LocalFileComparator existing) =>
      TolerantGoldenComparator(existing.basedir.resolve('_tolerant.dart'));

  final int colorTolerance;
  final double maxDiffRatio;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final goldenBytes = Uint8List.fromList(await getGoldenBytes(golden));
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      goldenBytes,
    );
    if (result.passed || await closeEnough(imageBytes, goldenBytes)) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }

  /// True when the images have the same size and few enough pixels differ
  /// by more than [colorTolerance].
  @visibleForTesting
  Future<bool> closeEnough(Uint8List a, Uint8List b) async {
    final first = await _decode(a);
    final second = await _decode(b);
    try {
      if (first.width != second.width || first.height != second.height) {
        return false;
      }
      final pa = (await first.toByteData())!;
      final pb = (await second.toByteData())!;
      var different = 0;
      for (var i = 0; i < pa.lengthInBytes; i += 4) {
        for (var c = 0; c < 4; c++) {
          if ((pa.getUint8(i + c) - pb.getUint8(i + c)).abs() >
              colorTolerance) {
            different++;
            break;
          }
        }
      }
      return different / (first.width * first.height) <= maxDiffRatio;
    } finally {
      first.dispose();
      second.dispose();
    }
  }

  static Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }
}

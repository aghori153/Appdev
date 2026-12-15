import 'dart:convert';

import 'package:flutter/widgets.dart';

/// Tiny solid-colour PNGs (16x10). Real photos can't decode in widget tests
/// and would make goldens depend on JPEG decoders, which differ per OS.
abstract final class TestImages {
  static final grey = MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAABAAAAAKCAIAAAAy3EnLAAAAG0lEQVR4XmM8cfYaAy'
      'mAiRTFIDCqgRhA+1ACALE0An/LIcl7AAAAAElFTkSuQmCC',
    ),
  );

  static final red = MemoryImage(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAABAAAAAKCAIAAAAy3EnLAAAAGklEQVR4XmPcomHEQA'
      'pgIkUxCIxqIAbQPpQAGF4BItPEty0AAAAASUVORK5CYII=',
    ),
  );

  /// [count] spin frames, alternating colours so goldens show a change.
  static List<ImageProvider> frames(int count) => [
    for (var i = 0; i < count; i++) i.isEven ? grey : red,
  ];
}

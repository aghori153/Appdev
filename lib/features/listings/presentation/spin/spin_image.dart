import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

/// Turns a stored photo address into an [ImageProvider]. Bundled demo photos
/// start with `assets/`; everything else is a URL, cached on the device so
/// a spin downloads its 36 photos only once.
ImageProvider spinImage(String source) {
  if (source.startsWith('assets/')) return AssetImage(source);
  return CachedNetworkImageProvider(source);
}

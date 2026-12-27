import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/listing.dart';
import '../spin/spin_image.dart';

/// Opens the full-screen gallery on [photos], starting at [index].
Future<void> openPhotoGallery(
  BuildContext context,
  List<ListingPhoto> photos,
  int index,
) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, _, _) =>
          PhotoGalleryPage(photos: photos, initialIndex: index),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// Full-screen photos: swipe between them, pinch or double-tap to zoom.
class PhotoGalleryPage extends StatefulWidget {
  const PhotoGalleryPage({
    super.key,
    required this.photos,
    required this.initialIndex,
  });

  final List<ListingPhoto> photos;
  final int initialIndex;

  @override
  State<PhotoGalleryPage> createState() => _PhotoGalleryPageState();
}

class _PhotoGalleryPageState extends State<PhotoGalleryPage> {
  late int _index = widget.initialIndex;
  late final _controller = PageController(initialPage: widget.initialIndex);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photos[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PhotoViewGallery.builder(
            pageController: _controller,
            itemCount: widget.photos.length,
            onPageChanged: (i) => setState(() => _index = i),
            backgroundDecoration: const BoxDecoration(color: Colors.black),
            builder: (_, i) => PhotoViewGalleryPageOptions(
              imageProvider: spinImage(widget.photos[i].url),
              // Same tag as the grid tile, so the photo flies into place.
              heroAttributes: PhotoViewHeroAttributes(
                tag: photoHeroTag(widget.photos[i]),
              ),
              minScale: PhotoViewComputedScale.contained,
              maxScale: PhotoViewComputedScale.covered * 4,
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: IconButton(
                key: const Key('gallery-close'),
                tooltip: 'Close',
                color: Colors.white,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  '${photo.label}  ·  ${_index + 1} / ${widget.photos.length}',
                  key: const Key('gallery-caption'),
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hero tag shared by a grid tile and its full-screen page.
String photoHeroTag(ListingPhoto photo) =>
    'photo-${photo.section.name}-${photo.url}';

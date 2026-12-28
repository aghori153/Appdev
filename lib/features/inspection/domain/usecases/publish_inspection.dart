import 'dart:collection';

import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../listings/domain/bidding_window.dart';
import '../../../listings/domain/entities/damage_hotspot.dart';
import '../../../listings/domain/entities/listing.dart';
import '../entities/inspection_capture.dart';
import '../entities/inspection_request.dart';
import '../repositories/inspection_repository.dart';
import '../services/photo_services.dart';

/// Thrown by a [PhotoStorage] when the server refuses an upload outright
/// (not signed in, or the storage rule says no). Retrying won't help.
class PhotoUploadDenied implements Exception {
  const PhotoUploadDenied([this.message = 'Upload refused']);

  final String message;

  @override
  String toString() => 'PhotoUploadDenied: $message';
}

/// Uploads every photo of a capture and publishes the listing.
///
/// Photos go up [parallel] at a time: one at a time is slow, all 60 at once
/// floods a phone connection. Each photo is tried [attempts] times. Photos
/// already in `capture.uploaded` are skipped, so after a failure the retry
/// only sends what's missing; [onUploaded] reports each new upload so the
/// caller can save it in the draft straight away.
class PublishInspection {
  PublishInspection({
    required this._storage,
    required this._compressor,
    required this._repository,
    this.parallel = 4,
    this.attempts = 3,
    this.retryDelay = const Duration(milliseconds: 600),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final PhotoStorage _storage;
  final ImageCompressor _compressor;
  final InspectionRepository _repository;
  final int parallel;
  final int attempts;
  final Duration retryDelay;
  final DateTime Function() _clock;

  Future<Either<Failure, Listing>> call({
    required InspectionRequest request,
    required InspectionCapture capture,
    void Function(int done, int total)? onProgress,
    void Function(String key, String url)? onUploaded,
  }) async {
    if (!capture.exteriorComplete) {
      return const Left(
        ValidationFailure('Take all 36 exterior photos before publishing.'),
      );
    }
    if (!capture.readyToPublish) {
      return const Left(
        ValidationFailure(
          'Finish the interior spin (12 photos) or clear it before publishing.',
        ),
      );
    }

    final uploaded = Map<String, String>.of(capture.uploaded);
    final photos = capture.photos;
    final spinPaths = {...capture.exterior, ...capture.interior};
    final queue = Queue.of(photos.where((p) => !uploaded.containsKey(p.key)));
    final total = photos.length;
    var done = total - queue.length;
    onProgress?.call(done, total);

    Failure? failure;

    // A worker takes the next photo off the shared queue until it's empty.
    // Dart runs one thing at a time, so two workers never take the same
    // photo: removeFirst() can't be interrupted halfway.
    Future<void> worker() async {
      while (queue.isNotEmpty && failure == null) {
        final photo = queue.removeFirst();
        final kind = spinPaths.contains(photo.path)
            ? PhotoKind.spinFrame
            : PhotoKind.still;
        try {
          final url = await _uploadWithRetry(request.listingId, photo, kind);
          uploaded[photo.key] = url;
          onUploaded?.call(photo.key, url);
          done++;
          onProgress?.call(done, total);
        } on PhotoUploadDenied {
          failure ??= const PermissionFailure(
            'Photo storage refused the upload. Sign out, sign back in and '
            'try again.',
          );
        } catch (_) {
          failure ??= NetworkFailure(
            'Upload stopped at $done of $total photos. Check your connection '
            "and retry: photos already sent won't be sent again.",
          );
        }
      }
    }

    await Future.wait([for (var i = 0; i < parallel; i++) worker()]);
    if (failure != null) return Left(failure!);

    final listing = _buildListing(request, capture, uploaded);
    final result = await _repository.publish(
      requestId: request.id,
      listing: listing,
    );
    return result.map((_) => listing);
  }

  Future<String> _uploadWithRetry(
    String listingId,
    PendingPhoto photo,
    PhotoKind kind,
  ) async {
    for (var attempt = 1; ; attempt++) {
      try {
        final bytes = await _compressor.compress(photo.path, kind);
        return await _storage.upload(
          listingId: listingId,
          key: photo.key,
          bytes: bytes,
        );
      } on PhotoUploadDenied {
        rethrow;
      } catch (_) {
        if (attempt >= attempts) rethrow;
        // Wait a little longer each time: 0.6 s, then 1.2 s.
        await Future<void>.delayed(retryDelay * attempt);
      }
    }
  }

  Listing _buildListing(
    InspectionRequest request,
    InspectionCapture capture,
    Map<String, String> uploaded,
  ) {
    String url(String path) => uploaded[InspectionCapture.keyOf(path)]!;
    final car = request.car;
    final now = _clock();
    return Listing(
      id: request.listingId,
      sellerId: request.sellerId,
      make: car.make,
      model: car.model,
      year: car.year,
      mileageKm: car.mileageKm,
      city: car.city,
      askingPrice: car.askingPrice,
      transmission: car.transmission,
      fuel: car.fuel,
      publishedAt: now,
      // The first bidding window opens the moment the car goes live.
      windowEndsAt: now.add(BiddingWindow.length),
      exteriorFrames: [for (final p in capture.exterior) url(p)],
      interiorFrames: [for (final p in capture.interior) url(p)],
      interiorPhotos: [
        for (final shot in InteriorShot.values)
          if (capture.shots[shot] case final path?)
            ListingPhoto(
              url: url(path),
              label: shot.label,
              section: PhotoSection.interior,
            ),
      ],
      hotspots: [
        for (final d in capture.damage)
          DamageHotspot(
            id: d.id,
            view: d.view,
            frame: d.frame,
            x: d.x,
            y: d.y,
            title: d.title,
            note: d.note,
            severity: d.severity,
            closeUpUrl: d.closeUpPath == null ? null : url(d.closeUpPath!),
          ),
      ],
    );
  }
}

import 'dart:async';
import 'dart:typed_data';

import 'package:bidcar/features/inspection/domain/entities/inspection_capture.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_request.dart';
import 'package:bidcar/features/inspection/domain/services/photo_services.dart';
import 'package:bidcar/features/inspection/domain/usecases/publish_inspection.dart';
import 'package:bidcar/features/inspection/presentation/camera/capture_service.dart';
import 'package:flutter/material.dart';

const testCar = CarDetails(
  make: 'Honda',
  model: 'Civic',
  year: 2019,
  mileageKm: 62000,
  city: 'Karachi',
  askingPrice: 5200000,
  transmission: 'Automatic',
  fuel: 'Petrol',
  address: 'House 12, Block 7, Gulshan',
  phone: '0300 1234567',
  notes: 'New tyres',
);

InspectionRequest testRequest({
  String id = 'req-1',
  InspectionStatus status = InspectionStatus.pending,
  String? inspectorId,
  String? inspectorName,
  DateTime? createdAt,
  String sellerId = 'member-1',
}) {
  return InspectionRequest(
    id: id,
    sellerId: sellerId,
    sellerName: 'Ali Khan',
    car: testCar,
    status: status,
    inspectorId: inspectorId,
    inspectorName: inspectorName,
    createdAt: createdAt ?? DateTime(2026, 12, 20, 10),
  );
}

/// Fake photo paths named the way the draft store names them.
List<String> fakePhotos(String prefix, int count) => [
  for (var i = 0; i < count; i++) 'draft/${prefix}_$i.jpg',
];

/// A capture ready to publish: full exterior, no interior spin.
InspectionCapture readyCapture({
  String requestId = 'req-1',
  bool withInterior = false,
  Map<InteriorShot, String> shots = const {},
}) {
  return InspectionCapture(
    requestId: requestId,
    exterior: fakePhotos('ext', CaptureSpec.exteriorFrames),
    interior: withInterior
        ? fakePhotos('int', CaptureSpec.interiorFrames)
        : const [],
    shots: shots,
  );
}

/// Photo storage in memory. Can be told to fail.
class FakePhotoStorage implements PhotoStorage {
  final uploads = <String>[];

  /// How many times each key should fail before succeeding.
  final failuresLeft = <String, int>{};

  /// Every upload fails, as if offline.
  bool offline = false;

  /// Every upload is refused, as if the token were rejected.
  bool denied = false;

  /// Uploads take this long, so overlapping ones can be counted.
  Duration delay = Duration.zero;

  int _inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<String> upload({
    required String listingId,
    required String key,
    required Uint8List bytes,
  }) async {
    _inFlight++;
    if (_inFlight > maxInFlight) maxInFlight = _inFlight;
    try {
      await Future<void>.delayed(delay);
      if (denied) throw const PhotoUploadDenied();
      if (offline) throw Exception('offline');
      final left = failuresLeft[key] ?? 0;
      if (left > 0) {
        failuresLeft[key] = left - 1;
        throw Exception('flaky');
      }
      uploads.add(key);
      return 'https://cdn.test/cars/$listingId/$key.jpg';
    } finally {
      _inFlight--;
    }
  }
}

/// Returns three bytes per photo and remembers what it was asked.
class FakeCompressor implements ImageCompressor {
  final kinds = <String, PhotoKind>{};

  @override
  Future<Uint8List> compress(String path, PhotoKind kind) async {
    kinds[path] = kind;
    return Uint8List.fromList([1, 2, 3]);
  }
}

/// A draft store in memory: "moving" a photo just renames the path.
class InMemoryDraftStore implements CaptureDraftStore {
  final drafts = <String, InspectionCapture>{};
  final deleted = <String>[];
  final cleared = <String>[];
  int _n = 0;

  @override
  Future<String> keepPhoto(
    String requestId,
    String prefix,
    String sourcePath,
  ) async => 'draft/$requestId/${prefix}_${_n++}.jpg';

  @override
  Future<InspectionCapture?> load(String requestId) async => drafts[requestId];

  @override
  Future<void> save(InspectionCapture capture) async =>
      drafts[capture.requestId] = capture;

  @override
  Future<void> deletePhoto(String path) async => deleted.add(path);

  @override
  Future<void> clear(String requestId) async {
    cleared.add(requestId);
    drafts.remove(requestId);
  }
}

/// A camera for widget tests: no hardware, a grey box for a preview.
class FakeCaptureService implements CaptureService {
  FakeCaptureService({this.failWith});

  CameraUnavailable? failWith;
  int starts = 0;
  int stops = 0;
  int shots = 0;
  bool running = false;

  @override
  Future<void> start() async {
    starts++;
    final error = failWith;
    if (error != null) throw error;
    running = true;
  }

  @override
  Future<void> stop() async {
    stops++;
    running = false;
  }

  @override
  Future<String> takePicture() async => '/tmp/shot_${shots++}.jpg';

  @override
  Widget buildPreview() => const SizedBox(
    key: Key('fake-preview'),
    width: 320,
    height: 180,
    child: ColoredBox(color: Colors.grey),
  );
}

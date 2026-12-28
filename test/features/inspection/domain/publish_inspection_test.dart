import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_capture.dart';
import 'package:bidcar/features/inspection/domain/services/photo_services.dart';
import 'package:bidcar/features/inspection/domain/usecases/publish_inspection.dart';
import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/inspection_fakes.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_listings.dart';

void main() {
  late FakePhotoStorage storage;
  late FakeCompressor compressor;
  late MockInspectionRepository repository;
  late PublishInspection publish;
  final now = DateTime(2026, 12, 28, 12);

  setUpAll(() => registerFallbackValue(testListing()));

  setUp(() {
    storage = FakePhotoStorage();
    compressor = FakeCompressor();
    repository = MockInspectionRepository();
    when(
      () => repository.publish(
        requestId: any(named: 'requestId'),
        listing: any(named: 'listing'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    publish = PublishInspection(
      storage: storage,
      compressor: compressor,
      repository: repository,
      retryDelay: Duration.zero,
      clock: () => now,
    );
  });

  test('refuses to publish without the full exterior spin', () async {
    final capture = InspectionCapture(
      requestId: 'req-1',
      exterior: fakePhotos('ext', 20),
    );
    final result = await publish(request: testRequest(), capture: capture);

    expect(result.getLeft().toNullable(), isA<ValidationFailure>());
    expect(storage.uploads, isEmpty);
  });

  test('refuses a half interior spin', () async {
    final capture = readyCapture().copyWith(interior: fakePhotos('int', 4));
    final result = await publish(request: testRequest(), capture: capture);

    expect(result.getLeft().toNullable()?.message, contains('interior'));
  });

  test('uploads every photo and builds the listing in spin order', () async {
    final capture =
        readyCapture(
          withInterior: true,
          shots: const {
            InteriorShot.odometer: 'draft/shot_odometer_1.jpg',
            InteriorShot.dashboard: 'draft/shot_dashboard_1.jpg',
          },
        ).copyWith(
          damage: const [
            DamageNote(
              id: 'd1',
              view: SpinView.exterior,
              frame: 3,
              x: .4,
              y: .6,
              title: 'Dent',
              note: 'Rear door',
              severity: DamageSeverity.moderate,
              closeUpPath: 'draft/damage_1.jpg',
            ),
          ],
        );

    final result = await publish(request: testRequest(), capture: capture);
    final listing = result.getRight().toNullable()!;

    expect(storage.uploads, hasLength(36 + 12 + 2 + 1));
    expect(listing.id, 'req-1');
    expect(listing.title, '2019 Honda Civic');
    expect(listing.sellerId, 'member-1');
    expect(listing.askingPrice, 5200000);
    expect(listing.publishedAt, now);
    expect(listing.status, ListingStatus.live);
    expect(listing.exteriorFrames.first, endsWith('/ext_0.jpg'));
    expect(listing.exteriorFrames.last, endsWith('/ext_35.jpg'));
    expect(listing.interiorFrames, hasLength(12));
    // Shots follow the fixed order, not the order they were taken.
    expect(listing.interiorPhotos.map((p) => p.label), [
      'Dashboard',
      'Odometer',
    ]);
    expect(listing.hotspots.single.closeUpUrl, endsWith('/damage_1.jpg'));
    expect(listing.hotspots.single.frame, 3);
    verify(() => repository.publish(requestId: 'req-1', listing: listing))
        .called(1);
  });

  test('squeezes spin frames harder than stills', () async {
    final capture = readyCapture(
      shots: const {InteriorShot.boot: 'draft/shot_boot_1.jpg'},
    );
    await publish(request: testRequest(), capture: capture);

    expect(compressor.kinds['draft/ext_0.jpg'], PhotoKind.spinFrame);
    expect(compressor.kinds['draft/shot_boot_1.jpg'], PhotoKind.still);
  });

  test('never has more than four uploads going at once', () async {
    storage.delay = const Duration(milliseconds: 2);
    await publish(request: testRequest(), capture: readyCapture());

    expect(storage.uploads, hasLength(36));
    expect(storage.maxInFlight, 4);
  });

  test('reports progress up to the total', () async {
    final progress = <int>[];
    await publish(
      request: testRequest(),
      capture: readyCapture(),
      onProgress: (done, total) {
        expect(total, 36);
        progress.add(done);
      },
    );

    expect(progress.first, 0);
    expect(progress.last, 36);
  });

  test('skips photos uploaded by an earlier attempt', () async {
    final capture = readyCapture().copyWith(
      uploaded: {
        for (var i = 0; i < 30; i++)
          'ext_$i': 'https://cdn.test/cars/req-1/ext_$i.jpg',
      },
    );
    final progress = <int>[];
    final result = await publish(
      request: testRequest(),
      capture: capture,
      onProgress: (done, _) => progress.add(done),
    );

    expect(storage.uploads, hasLength(6));
    expect(progress.first, 30);
    expect(result.getRight().toNullable()!.exteriorFrames, hasLength(36));
  });

  test('retries a flaky upload', () async {
    storage.failuresLeft['ext_5'] = 2;
    final result = await publish(
      request: testRequest(),
      capture: readyCapture(),
    );

    expect(result.isRight(), isTrue);
    expect(storage.uploads, contains('ext_5'));
  });

  test('gives up after three tries and keeps what got through', () async {
    storage.failuresLeft['ext_0'] = 3;
    final uploaded = <String>[];
    final result = await publish(
      request: testRequest(),
      capture: readyCapture(),
      onUploaded: (key, _) => uploaded.add(key),
    );

    final failure = result.getLeft().toNullable();
    expect(failure, isA<NetworkFailure>());
    expect(failure!.message, contains('retry'));
    expect(uploaded, isNotEmpty);
    expect(uploaded, isNot(contains('ext_0')));
    verifyNever(
      () => repository.publish(
        requestId: any(named: 'requestId'),
        listing: any(named: 'listing'),
      ),
    );
  });

  test('a refused upload is not retried', () async {
    storage.denied = true;
    final result = await publish(
      request: testRequest(),
      capture: readyCapture(),
    );

    expect(result.getLeft().toNullable(), isA<PermissionFailure>());
    expect(storage.maxInFlight, lessThanOrEqualTo(4));
  });

  test('passes on a Firestore failure when publishing', () async {
    when(
      () => repository.publish(
        requestId: any(named: 'requestId'),
        listing: any(named: 'listing'),
      ),
    ).thenAnswer((_) async => const Left(PermissionFailure()));

    final result = await publish(
      request: testRequest(),
      capture: readyCapture(),
    );

    expect(result.getLeft().toNullable(), const PermissionFailure());
  });
}

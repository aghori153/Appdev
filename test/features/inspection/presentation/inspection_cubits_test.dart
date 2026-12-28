import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_capture.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_request.dart';
import 'package:bidcar/features/inspection/domain/usecases/inspection_usecases.dart';
import 'package:bidcar/features/inspection/domain/usecases/publish_inspection.dart';
import 'package:bidcar/features/inspection/presentation/cubit/inspection_capture_cubit.dart';
import 'package:bidcar/features/inspection/presentation/cubit/request_actions_cubits.dart';
import 'package:bidcar/features/inspection/presentation/cubit/requests_cubit.dart';
import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/inspection_fakes.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_listings.dart';

void main() {
  late MockInspectionRepository repository;

  setUpAll(() {
    registerFallbackValue(testCar);
    registerFallbackValue(testListing());
  });

  setUp(() => repository = MockInspectionRepository());

  group('RequestsCubit', () {
    blocTest<RequestsCubit, RequestsState>(
      "loads the member's requests",
      setUp: () =>
          when(() => repository.watchMyRequests('member-1'))
              .thenAnswer((_) => Stream.value(Right([testRequest()]))),
      build: () => RequestsCubit.mine(WatchMyRequests(repository), 'member-1'),
      act: (cubit) => cubit.start(),
      expect: () => [
        const RequestsLoading(),
        RequestsLoaded([testRequest()]),
      ],
    );

    blocTest<RequestsCubit, RequestsState>(
      'shows a failure from the queue',
      setUp: () =>
          when(repository.watchQueue)
              .thenAnswer((_) => Stream.value(const Left(PermissionFailure()))),
      build: () => RequestsCubit.queue(WatchInspectionQueue(repository)),
      act: (cubit) => cubit.start(),
      expect: () => [
        const RequestsLoading(),
        RequestsFailure(const PermissionFailure().message),
      ],
    );
  });

  group('RequestInspectionCubit', () {
    void stubRequest(Either<Failure, String> result) {
      when(
        () => repository.requestInspection(
          sellerId: any(named: 'sellerId'),
          sellerName: any(named: 'sellerName'),
          car: any(named: 'car'),
        ),
      ).thenAnswer((_) async => result);
    }

    blocTest<RequestInspectionCubit, RequestFormState>(
      'sends the request in the seller name',
      setUp: () => stubRequest(const Right('req-9')),
      build: () => RequestInspectionCubit(
        requestInspection: RequestInspection(repository),
      ),
      act: (cubit) => cubit.submit(seller: TestUsers.member, car: testCar),
      expect: () => const [RequestFormSending(), RequestFormSent('req-9')],
      verify: (_) => verify(
        () => repository.requestInspection(
          sellerId: 'member-1',
          sellerName: 'Ali Khan',
          car: testCar,
        ),
      ).called(1),
    );

    blocTest<RequestInspectionCubit, RequestFormState>(
      'shows why sending failed',
      setUp: () => stubRequest(const Left(NetworkFailure())),
      build: () => RequestInspectionCubit(
        requestInspection: RequestInspection(repository),
      ),
      act: (cubit) => cubit.submit(seller: TestUsers.member, car: testCar),
      expect: () => [
        const RequestFormSending(),
        RequestFormFailure(const NetworkFailure().message),
      ],
    );
  });

  group('ClaimCubit', () {
    void stubClaim(Either<Failure, InspectionRequest> result) {
      when(
        () => repository.claim(
          requestId: any(named: 'requestId'),
          inspectorId: any(named: 'inspectorId'),
          inspectorName: any(named: 'inspectorName'),
        ),
      ).thenAnswer((_) async => result);
    }

    final claimed = testRequest(
      status: InspectionStatus.inProgress,
      inspectorId: 'inspector-1',
    );

    blocTest<ClaimCubit, ClaimState>(
      'claims the request, then clears once acknowledged',
      setUp: () => stubClaim(Right(claimed)),
      build: () => ClaimCubit(claimInspection: ClaimInspection(repository)),
      act: (cubit) async {
        await cubit.claim(
          request: testRequest(),
          inspector: TestUsers.inspector,
        );
        cubit.acknowledge();
      },
      expect: () => [
        const ClaimState(claimingId: 'req-1'),
        ClaimState(claimed: claimed),
        const ClaimState(),
      ],
    );

    blocTest<ClaimCubit, ClaimState>(
      'shows who got there first',
      setUp: () => stubClaim(
        const Left(ValidationFailure('Bilal is already inspecting this car.')),
      ),
      build: () => ClaimCubit(claimInspection: ClaimInspection(repository)),
      act: (cubit) =>
          cubit.claim(request: testRequest(), inspector: TestUsers.inspector),
      expect: () => const [
        ClaimState(claimingId: 'req-1'),
        ClaimState(error: 'Bilal is already inspecting this car.'),
      ],
    );
  });

  group('InspectionCaptureCubit', () {
    late InMemoryDraftStore drafts;
    late FakePhotoStorage storage;

    setUp(() {
      drafts = InMemoryDraftStore();
      storage = FakePhotoStorage();
      when(() => repository.getRequest('req-1'))
          .thenAnswer((_) async => Right(testRequest()));
      when(
        () => repository.publish(
          requestId: any(named: 'requestId'),
          listing: any(named: 'listing'),
        ),
      ).thenAnswer((_) async => const Right(unit));
    });

    InspectionCaptureCubit build() => InspectionCaptureCubit(
      getRequest: GetInspectionRequest(repository),
      drafts: drafts,
      publish: PublishInspection(
        storage: storage,
        compressor: FakeCompressor(),
        repository: repository,
        retryDelay: Duration.zero,
      ),
    );

    test('a new inspection starts on the exterior spin', () async {
      final cubit = build();
      await cubit.load('req-1');

      expect(cubit.state.status, CaptureStatus.ready);
      expect(cubit.state.step, CaptureStep.exterior);
      expect(cubit.state.request, testRequest());
      await cubit.close();
    });

    test('a saved draft resumes where the inspector stopped', () async {
      drafts.drafts['req-1'] = readyCapture().copyWith(
        interior: fakePhotos('int', 5),
      );
      final cubit = build();
      await cubit.load('req-1');

      expect(cubit.state.capture.exterior, hasLength(36));
      expect(cubit.state.step, CaptureStep.interior);
      await cubit.close();
    });

    test('a missing request shows the load failure', () async {
      when(() => repository.getRequest('gone')).thenAnswer(
        (_) async =>
            const Left(NotFoundFailure('This request no longer exists.')),
      );
      final cubit = build();
      await cubit.load('gone');

      expect(cubit.state.status, CaptureStatus.loadFailure);
      expect(cubit.state.message, 'This request no longer exists.');
      await cubit.close();
    });

    test('each photo is kept in the draft and saved', () async {
      final cubit = build();
      await cubit.load('req-1');

      await cubit.exteriorPhotoTaken('/tmp/a.jpg');
      await cubit.exteriorPhotoTaken('/tmp/b.jpg');

      expect(cubit.state.capture.exterior, [
        'draft/req-1/ext_0.jpg',
        'draft/req-1/ext_1.jpg',
      ]);
      expect(drafts.drafts['req-1']!.exterior, hasLength(2));
      await cubit.close();
    });

    test('the spin stops at 36 photos', () async {
      drafts.drafts['req-1'] = readyCapture();
      final cubit = build();
      await cubit.load('req-1');

      await cubit.exteriorPhotoTaken('/tmp/extra.jpg');

      expect(cubit.state.capture.exterior, hasLength(36));
      await cubit.close();
    });

    test('undo deletes the last photo and the damage marked on it', () async {
      drafts.drafts['req-1'] = InspectionCapture(
        requestId: 'req-1',
        exterior: fakePhotos('ext', 3),
        damage: const [
          DamageNote(
            id: 'on-last',
            view: SpinView.exterior,
            frame: 2,
            x: .5,
            y: .5,
            title: 'Dent',
            note: '',
            severity: DamageSeverity.minor,
          ),
          DamageNote(
            id: 'on-first',
            view: SpinView.exterior,
            frame: 0,
            x: .5,
            y: .5,
            title: 'Scratch',
            note: '',
            severity: DamageSeverity.minor,
          ),
        ],
      );
      final cubit = build();
      await cubit.load('req-1');

      await cubit.undoExterior();

      expect(cubit.state.capture.exterior, fakePhotos('ext', 2));
      expect(cubit.state.capture.damage.map((d) => d.id), ['on-first']);
      expect(drafts.deleted, ['draft/ext_2.jpg']);
      await cubit.close();
    });

    test('retaking a shot replaces it and deletes the old file', () async {
      final cubit = build();
      await cubit.load('req-1');

      await cubit.shotTaken(InteriorShot.boot, '/tmp/1.jpg');
      final first = cubit.state.capture.shots[InteriorShot.boot];
      await cubit.shotTaken(InteriorShot.boot, '/tmp/2.jpg');

      expect(cubit.state.capture.shots[InteriorShot.boot], isNot(first));
      expect(drafts.deleted, [first]);
      await cubit.close();
    });

    test('damage is added with its close-up, and removed again', () async {
      drafts.drafts['req-1'] = readyCapture();
      final cubit = build();
      await cubit.load('req-1');

      await cubit.addDamage(
        view: SpinView.exterior,
        frame: 4,
        x: 1.4, // Outside the photo: clamped.
        y: .3,
        title: '  Dent ',
        note: 'Rear door',
        severity: DamageSeverity.moderate,
        closeUpTempPath: '/tmp/close.jpg',
      );
      final note = cubit.state.capture.damage.single;
      expect(note.title, 'Dent');
      expect(note.x, 1.0);
      expect(note.closeUpPath, startsWith('draft/req-1/damage_'));

      await cubit.removeDamage(note.id);
      expect(cubit.state.capture.damage, isEmpty);
      expect(drafts.deleted, [note.closeUpPath]);
      await cubit.close();
    });

    test('skipping the interior clears it and its damage', () async {
      drafts.drafts['req-1'] = readyCapture().copyWith(
        interior: fakePhotos('int', 3),
      );
      final cubit = build();
      await cubit.load('req-1');

      await cubit.clearInterior();

      expect(cubit.state.capture.interior, isEmpty);
      expect(drafts.deleted, fakePhotos('int', 3));
      await cubit.close();
    });

    test('publishing uploads, goes live and clears the draft', () async {
      drafts.drafts['req-1'] = readyCapture();
      final cubit = build();
      await cubit.load('req-1');
      final statuses = <CaptureStatus>[];
      final sub = cubit.stream.listen((s) => statuses.add(s.status));

      await cubit.publish();

      expect(statuses.first, CaptureStatus.publishing);
      expect(cubit.state.status, CaptureStatus.published);
      expect(cubit.state.uploadedCount, 36);
      expect(drafts.cleared, ['req-1']);
      await sub.cancel();
      await cubit.close();
    });

    test(
      'a failed upload goes back to review and keeps what got through',
      () async {
        drafts.drafts['req-1'] = readyCapture();
        storage.failuresLeft['ext_35'] = 99;
        final cubit = build();
        await cubit.load('req-1');

        await cubit.publish();

        expect(cubit.state.status, CaptureStatus.ready);
        expect(cubit.state.step, CaptureStep.review);
        expect(cubit.state.message, contains('Upload stopped'));
        expect(cubit.state.capture.uploaded, hasLength(35));
        // Saved, so a retry after closing the app skips them too.
        expect(drafts.drafts['req-1']!.uploaded, hasLength(35));
        await cubit.close();
      },
    );

    test('steps move forward and back', () async {
      final cubit = build();
      await cubit.load('req-1');

      cubit.next();
      expect(cubit.state.step, CaptureStep.interior);
      cubit.goTo(CaptureStep.review);
      cubit.back();
      expect(cubit.state.step, CaptureStep.damage);
      await cubit.close();
    });
  });
}

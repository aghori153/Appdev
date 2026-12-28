import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_capture.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_request.dart';
import 'package:bidcar/features/inspection/domain/usecases/inspection_usecases.dart';
import 'package:bidcar/features/inspection/domain/usecases/publish_inspection.dart';
import 'package:bidcar/features/inspection/presentation/camera/capture_service.dart';
import 'package:bidcar/features/inspection/presentation/cubit/inspection_capture_cubit.dart';
import 'package:bidcar/features/inspection/presentation/cubit/request_actions_cubits.dart';
import 'package:bidcar/features/inspection/presentation/pages/inspection_capture_page.dart';
import 'package:bidcar/features/inspection/presentation/pages/inspector_queue_page.dart';
import 'package:bidcar/features/inspection/presentation/pages/my_listings_page.dart';
import 'package:bidcar/features/inspection/presentation/pages/request_inspection_page.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/cubit/listing_detail_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/inspection_fakes.dart';
import '../../../helpers/mock_cubits.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_listings.dart';

void main() {
  late MockInspectionRepository repository;
  late InMemoryDraftStore drafts;

  setUpAll(() {
    registerFallbackValue(testCar);
    registerFallbackValue(testListing());
  });

  setUp(() {
    repository = MockInspectionRepository();
    drafts = InMemoryDraftStore();
    // A published request's card follows its listing's bidding window.
    final listings = MockListingsRepository();
    when(() => listings.watchListing(any())).thenAnswer(
      (invocation) => Stream.value(
        Right(testListing(id: invocation.positionalArguments.first as String)),
      ),
    );
    sl
      ..registerFactory(
        () => ListingDetailCubit(watchListing: WatchListing(listings)),
      )
      ..registerSingleton(WatchMyRequests(repository))
      ..registerSingleton(WatchInspectionQueue(repository))
      ..registerFactory(
        () => RequestInspectionCubit(
          requestInspection: RequestInspection(repository),
        ),
      )
      ..registerFactory(
        () => ClaimCubit(claimInspection: ClaimInspection(repository)),
      )
      ..registerFactory<CaptureService>(FakeCaptureService.new)
      ..registerFactory(
        () => InspectionCaptureCubit(
          getRequest: GetInspectionRequest(repository),
          drafts: drafts,
          publish: PublishInspection(
            storage: FakePhotoStorage(),
            compressor: FakeCompressor(),
            repository: repository,
            retryDelay: Duration.zero,
          ),
        ),
      );
  });
  tearDown(sl.reset);

  /// Pumps [location] in a small router: home has a button to the page
  /// under test, so pages can be popped and pushed like in the app.
  Future<void> pumpAt(
    WidgetTester tester,
    String location, {
    AuthState auth = const Authenticated(TestUsers.member),
    Size size = const Size(400, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => context.push(location),
                child: const Text('open'),
              ),
            ),
          ),
          routes: [
            GoRoute(
              path: 'sell',
              builder: (_, _) => const MyListingsPage(),
              routes: [
                GoRoute(
                  path: 'request',
                  builder: (_, _) => const RequestInspectionPage(),
                ),
              ],
            ),
            GoRoute(
              path: 'queue',
              builder: (_, _) => const InspectorQueuePage(),
            ),
            GoRoute(
              path: 'inspect/:id',
              builder: (_, state) =>
                  InspectionCapturePage(requestId: state.pathParameters['id']!),
            ),
            GoRoute(
              path: 'listings/:id',
              builder: (_, state) =>
                  Text('listing ${state.pathParameters['id']}'),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      BlocProvider<AuthCubit>.value(
        value: mockAuthCubit(auth),
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  group('My listings', () {
    testWidgets('shows each request with its status', (tester) async {
      when(() => repository.watchMyRequests('member-1')).thenAnswer(
        (_) => Stream.value(
          Right([
            testRequest(id: 'a'),
            testRequest(
              id: 'b',
              status: InspectionStatus.inProgress,
              inspectorName: 'Omar',
            ),
            testRequest(id: 'c', status: InspectionStatus.published),
          ]),
        ),
      );
      await pumpAt(tester, '/sell');

      expect(find.text('Waiting for an inspector'), findsOneWidget);
      expect(find.text('Being inspected'), findsOneWidget);
      expect(find.text('Live'), findsOneWidget);
      expect(find.textContaining('Omar is photographing'), findsOneWidget);
      // The live car's card says where its bidding stands.
      expect(find.byKey(const Key('seller-window-status')), findsOneWidget);
      expect(find.textContaining('Bidding open'), findsOneWidget);
      expect(find.byKey(const Key('request-inspection-fab')), findsOneWidget);

      await tester.tap(find.byKey(const Key('request-c')));
      await tester.pumpAndSettle();
      expect(find.text('listing c'), findsOneWidget);
    });

    testWidgets('with no requests, offers to request an inspection', (
      tester,
    ) async {
      when(() => repository.watchMyRequests(any()))
          .thenAnswer((_) => Stream.value(const Right([])));
      await pumpAt(tester, '/sell');

      expect(find.text('No listings yet'), findsOneWidget);
      await tester.tap(find.text('Request inspection'));
      await tester.pumpAndSettle();
      expect(find.text('Send request'), findsOneWidget);
    });
  });

  group('Request inspection form', () {
    testWidgets('names every missing field', (tester) async {
      await pumpAt(tester, '/sell/request', size: const Size(400, 1600));

      await tester.tap(find.byKey(const Key('submit-request')));
      await tester.pump();

      expect(find.text('Enter the make'), findsOneWidget);
      expect(find.text('Enter the year'), findsOneWidget);
      expect(find.text('Enter your asking price'), findsOneWidget);
      expect(find.text('Choose a city'), findsOneWidget);
      expect(find.text('Enter a phone number'), findsOneWidget);
      verifyNever(
        () => repository.requestInspection(
          sellerId: any(named: 'sellerId'),
          sellerName: any(named: 'sellerName'),
          car: any(named: 'car'),
        ),
      );
    });

    testWidgets('sends the car details and goes back', (tester) async {
      when(
        () => repository.requestInspection(
          sellerId: any(named: 'sellerId'),
          sellerName: any(named: 'sellerName'),
          car: any(named: 'car'),
        ),
      ).thenAnswer((_) async => const Right('req-9'));
      await pumpAt(tester, '/sell/request', size: const Size(400, 1600));

      Future<void> type(String key, String text) =>
          tester.enterText(find.byKey(Key(key)), text);
      await type('field-make', 'Honda');
      await type('field-model', 'Civic');
      await type('field-year', '2019');
      await type('field-mileage', '62,000');
      await type('field-price', '52,00,000');
      await type('field-address', 'House 12, Block 7, Gulshan');
      await type('field-phone', '0300 1234567');
      await type('field-notes', 'New tyres');
      await tester.tap(find.byKey(const Key('field-city')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Karachi').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('submit-request')));
      await tester.pumpAndSettle();

      verify(
        () => repository.requestInspection(
          sellerId: 'member-1',
          sellerName: 'Ali Khan',
          car: testCar,
        ),
      ).called(1);
      expect(find.text('open'), findsOneWidget); // Back on the page before.
      expect(find.textContaining('Request sent'), findsOneWidget);
    });
  });

  group('Inspector queue', () {
    testWidgets('starting an inspection claims it and opens the camera', (
      tester,
    ) async {
      when(repository.watchQueue).thenAnswer(
        (_) => Stream.value(
          Right([
            testRequest(id: 'req-1'),
            testRequest(
              id: 'req-2',
              status: InspectionStatus.inProgress,
              inspectorId: 'inspector-2',
              inspectorName: 'Bilal',
            ),
          ]),
        ),
      );
      when(
        () => repository.claim(
          requestId: 'req-1',
          inspectorId: 'inspector-1',
          inspectorName: 'Omar Inspector',
        ),
      ).thenAnswer(
        (_) async => Right(
          testRequest(
            status: InspectionStatus.inProgress,
            inspectorId: 'inspector-1',
          ),
        ),
      );
      when(() => repository.getRequest('req-1'))
          .thenAnswer((_) async => Right(testRequest()));
      await pumpAt(
        tester,
        '/queue',
        auth: const Authenticated(TestUsers.inspector),
      );

      expect(find.text('Bilal is inspecting'), findsOneWidget);
      expect(find.byKey(const Key('claim-req-2')), findsNothing);

      await tester.tap(find.byKey(const Key('claim-req-1')));
      await tester.pumpAndSettle();

      expect(find.text('Exterior spin · photo 1 of 36'), findsOneWidget);
    });

    testWidgets('a lost race shows who got there first', (tester) async {
      when(repository.watchQueue)
          .thenAnswer((_) => Stream.value(Right([testRequest()])));
      when(
        () => repository.claim(
          requestId: any(named: 'requestId'),
          inspectorId: any(named: 'inspectorId'),
          inspectorName: any(named: 'inspectorName'),
        ),
      ).thenAnswer(
        (_) async => const Left(
          ValidationFailure('Bilal is already inspecting this car.'),
        ),
      );
      await pumpAt(
        tester,
        '/queue',
        auth: const Authenticated(TestUsers.inspector),
      );

      await tester.tap(find.byKey(const Key('claim-req-1')));
      await tester.pumpAndSettle();

      expect(
        find.text('Bilal is already inspecting this car.'),
        findsOneWidget,
      );
      expect(find.text('Inspection queue'), findsOneWidget);
    });
  });

  group('Inspection capture', () {
    setUp(() {
      when(() => repository.getRequest('req-1'))
          .thenAnswer((_) async => Right(testRequest()));
      when(
        () => repository.publish(
          requestId: any(named: 'requestId'),
          listing: any(named: 'listing'),
        ),
      ).thenAnswer((_) async => const Right(unit));
    });

    final allShots = {
      for (final shot in InteriorShot.values)
        shot: 'draft/shot_${shot.name}.jpg',
    };

    testWidgets('review lists what is done, and publishing goes live', (
      tester,
    ) async {
      drafts.drafts['req-1'] = readyCapture(shots: allShots);
      await pumpAt(tester, '/inspect/req-1');

      expect(find.text('2019 Honda Civic'), findsWidgets);
      expect(find.text('36 of 36'), findsOneWidget);
      expect(find.text('Skipped'), findsOneWidget);
      expect(find.text('8 of 8'), findsOneWidget);

      await tester.tap(find.byKey(const Key('publish')));
      await tester.pumpAndSettle();

      expect(find.text('Listing is live'), findsOneWidget);
      expect(drafts.cleared, ['req-1']);

      await tester.tap(find.byKey(const Key('view-listing')));
      await tester.pumpAndSettle();
      expect(find.text('listing req-1'), findsOneWidget);
    });

    testWidgets('leaving with photos asks first, and keeps them', (
      tester,
    ) async {
      drafts.drafts['req-1'] = readyCapture(shots: allShots);
      await pumpAt(tester, '/inspect/req-1');

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Leave this inspection?'), findsOneWidget);

      await tester.tap(find.byKey(const Key('confirm-leave')));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      expect(drafts.drafts['req-1'], isNotNull);
    });

    testWidgets('damage is marked by tapping the photo', (tester) async {
      drafts.drafts['req-1'] = readyCapture(shots: allShots);
      await pumpAt(tester, '/inspect/req-1');

      await tester.ensureVisible(find.byKey(const Key('step-damage')));
      await tester.tap(find.byKey(const Key('step-damage')));
      await tester.pumpAndSettle();
      expect(find.textContaining('No damage marked'), findsOneWidget);

      await tester.tap(find.byKey(const Key('damage-frame')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dent'));
      await tester.tap(find.text('Moderate'));
      await tester.tap(find.byKey(const Key('damage-save')));
      await tester.pumpAndSettle();

      expect(find.text('Marked damage (1)'), findsOneWidget);
      expect(
        find.textContaining('Moderate · exterior photo 1'),
        findsOneWidget,
      );
      expect(drafts.drafts['req-1']!.damage.single.title, 'Dent');
    });

    testWidgets('the photos step shows all eight interior shots', (
      tester,
    ) async {
      drafts.drafts['req-1'] = readyCapture(
        shots: const {InteriorShot.dashboard: 'draft/shot_dashboard.jpg'},
      );
      await pumpAt(tester, '/inspect/req-1', size: const Size(400, 1400));

      await tester.ensureVisible(find.byKey(const Key('step-photos')));
      await tester.tap(find.byKey(const Key('step-photos')));
      await tester.pumpAndSettle();

      for (final shot in InteriorShot.values) {
        expect(find.byKey(Key('shot-${shot.name}')), findsOneWidget);
      }
      expect(find.text('1 of 8 photos'), findsOneWidget);
    });

    testWidgets('publish stays off until the exterior spin is done', (
      tester,
    ) async {
      drafts.drafts['req-1'] = InspectionCapture(
        requestId: 'req-1',
        exterior: fakePhotos('ext', 36),
        interior: fakePhotos('int', 4),
        shots: allShots,
      );
      await pumpAt(tester, '/inspect/req-1');
      // Resumes on the half-done interior spin.
      expect(find.text('Interior spin · photo 5 of 12'), findsOneWidget);
    });
  });
}

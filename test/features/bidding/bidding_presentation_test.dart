import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/core/utils/clock.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/bidding/domain/entities/bidding.dart';
import 'package:bidcar/features/bidding/presentation/cubit/bidding_cubits.dart';
import 'package:bidcar/features/bidding/presentation/cubit/group_builder_cubit.dart';
import 'package:bidcar/features/bidding/presentation/pages/activity_page.dart';
import 'package:bidcar/features/bidding/presentation/pages/group_builder_page.dart';
import 'package:bidcar/features/bidding/presentation/pages/my_offers_page.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
import 'package:bidcar/features/listings/presentation/cubit/listing_detail_cubit.dart';
import 'package:bidcar/features/listings/presentation/pages/listing_detail_page.dart';
import 'package:bidcar/features/offers/domain/usecases/offer_usecases.dart';
import 'package:bidcar/features/offers/presentation/cubit/offers_cubits.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/bidding_fakes.dart';
import '../../helpers/mock_cubits.dart';
import '../../helpers/mocks.dart';
import '../../helpers/test_listings.dart';

void main() {
  final now = DateTime(2026, 12, 20, 12);
  late MockListingsRepository listings;
  late MockOffersRepository offers;
  late MockBiddingRepository bidding;

  final civic = testListing(id: 'civic', askingPrice: 5200000, model: 'Civic');
  final city = testListing(id: 'city', askingPrice: 2700000, model: 'City');
  final corolla = testListing(
    id: 'corolla',
    make: 'Toyota',
    model: 'Corolla',
    askingPrice: 6100000,
  );
  final byId = {
    for (final l in [civic, city, corolla]) l.id: l,
  };

  setUp(() {
    listings = MockListingsRepository();
    offers = MockOffersRepository();
    bidding = MockBiddingRepository();
    when(() => listings.watchListing(any())).thenAnswer(
      (i) => Stream.value(Right(byId[i.positionalArguments.first as String])),
    );
    when(listings.watchLiveListings)
        .thenAnswer((_) => Stream.value(Right([civic, city, corolla])));
    when(() => offers.watchOffers(any()))
        .thenAnswer((_) => Stream.value(const Right([])));
    sl
      ..registerSingleton<Clock>(Clock.fixed(now))
      ..registerFactory(
        () => ListingDetailCubit(watchListing: WatchListing(listings)),
      )
      ..registerFactory(() => OffersCubit(watchOffers: WatchOffers(offers)))
      ..registerFactory(() => PlaceOfferCubit(placeOffer: PlaceOffer(offers)))
      ..registerFactory(
        () => GroupBuilderCubit(
          watchLiveListings: WatchLiveListings(listings),
          clock: Clock.fixed(now),
        ),
      );
  });

  tearDown(sl.reset);

  Future<void> pumpRouter(
    WidgetTester tester,
    String location, {
    Set<String> saved = const {},
  }) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/listings/:id',
          builder: (_, s) => ListingDetailPage(
            listingId: s.pathParameters['id']!,
            preloadSpin: false,
          ),
        ),
        GoRoute(
          path: '/my-offers',
          builder: (_, _) => const MyOffersPage(),
          routes: [
            GoRoute(
              path: 'new-group',
              builder: (_, s) =>
                  GroupBuilderPage(startId: s.uri.queryParameters['car']!),
            ),
          ],
        ),
        GoRoute(path: '/activity', builder: (_, _) => const ActivityPage()),
        GoRoute(
          path: '/listings',
          builder: (_, _) => const Text('search page'),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthCubit>.value(
            value: mockAuthCubit(const Authenticated(TestUsers.member)),
          ),
          BlocProvider<FavouritesCubit>.value(
            value: mockFavouritesCubit(saved),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  group('first offer: how to bid', () {
    testWidgets('with no bid on the car, the sheet asks how to bid first', (
      tester,
    ) async {
      registerBidding(repository: bidding);
      when(
        () => bidding.createBid(
          buyerId: any(named: 'buyerId'),
          listingIds: any(named: 'listingIds'),
        ),
      ).thenAnswer((_) async => Right(testBid(listingIds: ['city'])));
      await pumpRouter(tester, '/listings/city');

      await tester.tap(find.byKey(const Key('make-offer')));
      await tester.pumpAndSettle();

      expect(find.text('How do you want to bid?'), findsOneWidget);
      expect(
        find.textContaining('Its own deposit of Rs 25,000'),
        findsOneWidget,
      );
      expect(find.text('Wallet: Rs 1,00,000'), findsOneWidget);
      expect(find.byKey(const Key('bid-new-group')), findsOneWidget);

      await tester.tap(find.byKey(const Key('bid-single')));
      await tester.pumpAndSettle();
      verify(() => bidding.createBid(buyerId: 'member-1', listingIds: ['city']))
          .called(1);
    });

    testWidgets('a member with a group can add the car to it', (tester) async {
      registerBidding(
        repository: bidding,
        bids: [
          testBid(listingIds: ['civic', 'corolla'], deposit: 50000),
        ],
      );
      when(
        () => bidding.addToGroup(
          bidId: any(named: 'bidId'),
          buyerId: any(named: 'buyerId'),
          listingId: any(named: 'listingId'),
        ),
      ).thenAnswer((_) async => Right(testBid()));
      await pumpRouter(tester, '/listings/city');

      await tester.tap(find.byKey(const Key('make-offer')));
      await tester.pumpAndSettle();

      expect(find.text('Add to my group (2 of 3)'), findsOneWidget);
      expect(find.textContaining('deposit stays Rs 50,000'), findsOneWidget);
      await tester.tap(find.byKey(const Key('bid-add-group')));
      await tester.pumpAndSettle();
      verify(
        () => bidding.addToGroup(
          bidId: 'bid-1',
          buyerId: 'member-1',
          listingId: 'city',
        ),
      ).called(1);
    });

    testWidgets('once the car is in a bid, the sheet shows which one', (
      tester,
    ) async {
      registerBidding(
        repository: bidding,
        bids: [
          testBid(listingIds: ['civic', 'city']),
        ],
      );
      await pumpRouter(tester, '/listings/city');

      await tester.tap(find.byKey(const Key('make-offer')));
      await tester.pumpAndSettle();

      expect(find.text('In your group · priority 2'), findsOneWidget);
      expect(find.byKey(const Key('offer-amount')), findsOneWidget);
    });
  });

  group('group builder', () {
    testWidgets('one car turns into a single offer, after asking', (
      tester,
    ) async {
      registerBidding(repository: bidding);
      when(
        () => bidding.createBid(
          buyerId: any(named: 'buyerId'),
          listingIds: any(named: 'listingIds'),
        ),
      ).thenAnswer((_) async => Right(testBid()));
      await pumpRouter(tester, '/my-offers/new-group?car=city');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('create-group')));
      await tester.pumpAndSettle();
      expect(find.text('Groups are for 2–3 cars'), findsOneWidget);

      await tester.tap(find.byKey(const Key('make-single')));
      await tester.pumpAndSettle();
      verify(() => bidding.createBid(buyerId: 'member-1', listingIds: ['city']))
          .called(1);
    });

    testWidgets('saved cars can be added; the deposit follows the dearest', (
      tester,
    ) async {
      registerBidding(repository: bidding);
      when(
        () => bidding.createBid(
          buyerId: any(named: 'buyerId'),
          listingIds: any(named: 'listingIds'),
        ),
      ).thenAnswer((_) async => Right(testBid()));
      await pumpRouter(
        tester,
        '/my-offers/new-group?car=city',
        saved: {'corolla', 'civic'},
      );
      await tester.pumpAndSettle();
      expect(find.text('Deposit Rs 25,000'), findsOneWidget);

      await tester.tap(find.byKey(const Key('candidate-corolla')));
      await tester.pump();

      expect(find.text('Deposit Rs 50,000'), findsOneWidget);
      expect(find.text('2 of 3 cars'), findsOneWidget);
      await tester.tap(find.byKey(const Key('create-group')));
      await tester.pumpAndSettle();
      verify(
        () => bidding.createBid(
          buyerId: 'member-1',
          listingIds: ['city', 'corolla'],
        ),
      ).called(1);
    });

    test('the cubit keeps at most 3 cars and reorders them', () async {
      final cubit = GroupBuilderCubit(
        watchLiveListings: WatchLiveListings(listings),
        clock: Clock.fixed(now),
      );
      await cubit.load(
        startId: 'city',
        buyerId: 'member-1',
        favouriteIds: {'civic', 'corolla'},
        activeBids: const [],
      );
      cubit
        ..toggle('civic')
        ..toggle('corolla');
      expect(cubit.state.selected, ['city', 'civic', 'corolla']);

      cubit.reorder(2, 0); // Corolla to the top.
      expect(cubit.state.selected, ['corolla', 'city', 'civic']);

      cubit.toggle('civic');
      cubit.toggle('civic');
      expect(cubit.state.selected.length, 3);
      await cubit.close();
    });

    test('cars already in a bid or your own are left out', () async {
      final cubit = GroupBuilderCubit(
        watchLiveListings: WatchLiveListings(listings),
        clock: Clock.fixed(now),
      );
      await cubit.load(
        startId: 'city',
        buyerId: 'seller-civic',
        favouriteIds: {'civic', 'corolla'},
        activeBids: [
          testBid(buyerId: 'seller-civic', listingIds: ['corolla']),
        ],
      );
      expect(cubit.state.candidates.map((c) => c.id), ['city']);
      await cubit.close();
    });
  });

  group('My offers', () {
    testWidgets('shows the wallet, the group and how each car is going', (
      tester,
    ) async {
      registerBidding(
        repository: bidding,
        wallet: const Wallet(balance: 50000, held: 50000),
        bids: [
          testBid(listingIds: ['civic', 'city'], deposit: 50000),
        ],
      );
      await pumpRouter(tester, '/my-offers');

      expect(
        tester.widget<Text>(find.byKey(const Key('wallet-available'))).data,
        'Rs 50,000',
      );
      expect(find.textContaining('Rs 50,000 held as deposits'), findsOneWidget);
      expect(find.text('Your group · 2 of 3'), findsOneWidget);
      expect(find.byKey(const Key('bid-car-civic')), findsOneWidget);
      expect(find.text('No offers yet: make one'), findsNWidgets(2));
      // Opening the page settles the bid in case something finished.
      verify(() => bidding.settle(bidId: 'bid-1', buyerId: 'member-1'))
          .called(1);
    });

    testWidgets('a car held for you: take it, after confirming', (
      tester,
    ) async {
      registerBidding(
        repository: bidding,
        bids: [
          testBid(
            listingIds: ['civic', 'city'],
            pendingChoice: PendingChoice(
              listingId: 'city',
              offerId: 'o1',
              deadline: now.add(const Duration(hours: 20)),
            ),
          ),
        ],
      );
      when(
        () => bidding.chooseTake(
          bidId: any(named: 'bidId'),
          buyerId: any(named: 'buyerId'),
        ),
      ).thenAnswer((_) async => const Right(unit));
      await pumpRouter(tester, '/my-offers');

      expect(find.byKey(const Key('choice-card')), findsOneWidget);
      expect(find.text('20h 0m left'), findsOneWidget);
      await tester.tap(find.byKey(const Key('take-it')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-choice')));
      await tester.pumpAndSettle();

      verify(() => bidding.chooseTake(bidId: 'bid-1', buyerId: 'member-1'))
          .called(1);
      expect(find.textContaining("It's yours"), findsOneWidget);
    });

    testWidgets('backing out of a win spells out the deposit first', (
      tester,
    ) async {
      registerBidding(
        repository: bidding,
        bids: [
          testBid(
            status: BidStatus.won,
            wonListingId: 'city',
            listingIds: ['city'],
          ),
        ],
      );
      when(
        () => bidding.backOut(
          bidId: any(named: 'bidId'),
          buyerId: any(named: 'buyerId'),
        ),
      ).thenAnswer((_) async => const Right(unit));
      await pumpRouter(tester, '/my-offers');

      expect(find.byKey(const Key('won-card')), findsOneWidget);
      await tester.tap(find.byKey(const Key('back-out')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Rs 17,500 goes to the seller'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('confirm-back-out')));
      await tester.pumpAndSettle();
      verify(() => bidding.backOut(bidId: 'bid-1', buyerId: 'member-1'))
          .called(1);
    });

    testWidgets('with nothing yet, points to search', (tester) async {
      registerBidding(repository: bidding);
      await pumpRouter(tester, '/my-offers');

      expect(find.text('No offers yet'), findsOneWidget);
      await tester.tap(find.text('Find a car'));
      await tester.pumpAndSettle();
      expect(find.text('search page'), findsOneWidget);
    });
  });

  group('Activity', () {
    final items = [
      ActivityItem(
        id: 'a1',
        type: ActivityType.outbid,
        title: "You've been outbid",
        body: 'The 2019 Honda City now has a top offer of Rs 26,00,000.',
        listingId: 'city',
        createdAt: DateTime(2026, 12, 20, 11),
      ),
      ActivityItem(
        id: 'a2',
        type: ActivityType.depositReleased,
        title: 'Deposit back: Rs 25,000',
        body: 'Bidding ended.',
        read: true,
        createdAt: DateTime(2026, 12, 19),
      ),
    ];

    testWidgets('unread notes are marked, and tapping one opens its car', (
      tester,
    ) async {
      registerBidding(repository: bidding, activity: items);
      await pumpRouter(tester, '/activity');

      expect(find.byKey(const Key('unread-dot')), findsOneWidget);
      expect(find.byKey(const Key('mark-all-read')), findsOneWidget);

      await tester.tap(find.text("You've been outbid"));
      await tester.pumpAndSettle();

      verify(() => bidding.markRead('member-1', 'a1')).called(1);
      expect(find.text('2019 Honda City'), findsWidgets);
    });

    testWidgets('the bell shows how many are unread', (tester) async {
      registerBidding(repository: bidding, activity: items);
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: mockAuthCubit(const Authenticated(TestUsers.member)),
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(appBar: AppBar(actions: const [ActivityBell()])),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('1'), findsOneWidget);
      expect(find.byTooltip('Activity, 1 new'), findsOneWidget);
    });
  });

  test('ActivityCubit counts unread notes', () async {
    registerBidding(
      repository: bidding,
      activity: [
        ActivityItem(
          id: 'x',
          type: ActivityType.won,
          title: 't',
          body: 'b',
          createdAt: DateTime(2026),
        ),
      ],
    );
    final cubit = sl<ActivityCubit>()..start('member-1');
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.unread, 1);
    await cubit.close();
  });

  test('MyBidsCubit shows why an action failed', () async {
    registerBidding(repository: bidding);
    when(
      () => bidding.createBid(
        buyerId: any(named: 'buyerId'),
        listingIds: any(named: 'listingIds'),
      ),
    ).thenAnswer((_) async => const Left(ValidationFailure('Top up first.')));
    final cubit = sl<MyBidsCubit>()..start('member-1');

    final ok = await cubit.createBid(['city']);

    expect(ok, isFalse);
    expect(cubit.state.error, 'Top up first.');
    expect(cubit.state.busy, isFalse);
    await cubit.close();
  });
}

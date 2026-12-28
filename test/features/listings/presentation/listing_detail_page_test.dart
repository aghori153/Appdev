import 'dart:async';

import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/listings/data/demo_listings.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
import 'package:bidcar/features/listings/presentation/cubit/listing_detail_cubit.dart';
import 'package:bidcar/features/listings/presentation/pages/listing_detail_page.dart';
import 'package:bidcar/features/offers/domain/entities/offer.dart';
import 'package:bidcar/features/offers/domain/usecases/offer_usecases.dart';
import 'package:bidcar/features/offers/presentation/cubit/offers_cubits.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/bidding_fakes.dart';
import '../../../helpers/mock_cubits.dart';
import '../../../helpers/mocks.dart';

void main() {
  late MockListingsRepository repository;
  late MockOffersRepository offers;
  late StreamController<Either<Failure, Listing?>> listing;
  late StreamController<Either<Failure, List<Offer>>> offerList;

  final civic = DemoListings.all.first; // 4 findings, top offer
  final yaris = DemoListings.all.firstWhere((l) => l.model.contains('Yaris'));

  setUp(() {
    repository = MockListingsRepository();
    offers = MockOffersRepository();
    listing = StreamController.broadcast();
    offerList = StreamController.broadcast();
    when(() => repository.watchListing(any()))
        .thenAnswer((_) => listing.stream);
    when(() => offers.watchOffers(any())).thenAnswer((_) => offerList.stream);
    sl
      ..registerFactory(() => OffersCubit(watchOffers: WatchOffers(offers)))
      ..registerFactory(() => PlaceOfferCubit(placeOffer: PlaceOffer(offers)));
    // The member already bids on the Civic on its own, so the offer sheet
    // goes straight to the amount.
    registerBidding(
      bids: [
        testBid(listingIds: [civic.id]),
      ],
    );
  });

  tearDown(() async {
    await listing.close();
    await offerList.close();
    await sl.reset();
  });

  Future<void> pumpDetail(
    WidgetTester tester,
    Listing? car, {
    AppUser user = TestUsers.member,
    List<Offer> offersOnCar = const [],
  }) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<FavouritesCubit>.value(value: mockFavouritesCubit()),
          BlocProvider<AuthCubit>.value(
            value: mockAuthCubit(Authenticated(user)),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ListingDetailPage(
            listingId: car?.id ?? 'gone',
            preloadSpin: false,
            cubit: ListingDetailCubit(watchListing: WatchListing(repository)),
          ),
        ),
      ),
    );
    listing.add(Right(car));
    await tester.pump();
    offerList.add(Right(offersOnCar));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3)); // auto-rotate finishes
  }

  String counter(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('spin-frame-counter'))).data!;

  testWidgets('shows the car, its facts and the live top offer', (
    tester,
  ) async {
    await pumpDetail(tester, civic);

    expect(find.text('2019 Honda Civic Oriel'), findsWidgets);
    expect(find.text('48,200 km'), findsOneWidget);
    expect(find.text('Karachi'), findsOneWidget);
    expect(find.text('Top offer'), findsOneWidget);
    expect(find.text('Rs 50.5 lakh'), findsOneWidget);

    listing.add(Right(civic.copyWithBid(5200000)));
    await tester.pump(); // The cubit takes the update...
    await tester.pump(); // ...and the page redraws with it.
    expect(find.text('Rs 52 lakh'), findsOneWidget);
  });

  testWidgets('"Step inside" switches to the interior spin and back', (
    tester,
  ) async {
    await pumpDetail(tester, civic);
    expect(counter(tester), '1 / 36');

    await tester.tap(find.byKey(const Key('spin-step-toggle')));
    await tester.pumpAndSettle();
    expect(counter(tester), '1 / 12');
    expect(find.text('Step outside'), findsOneWidget);

    await tester.tap(find.byKey(const Key('spin-step-toggle')));
    await tester.pumpAndSettle();
    expect(counter(tester), '1 / 36');
  });

  testWidgets('lists every finding, exterior and interior', (tester) async {
    await pumpDetail(tester, civic);
    await tester.scrollUntilVisible(
      find.byKey(const Key('finding-door-scuff')),
      300,
      scrollable: find.descendant(
        of: find.byKey(const Key('overview-tab')),
        matching: find.byType(Scrollable),
      ),
    );

    expect(find.text('Minor · Interior'), findsOneWidget);

    // Lists also build items just off screen: scroll it fully into view.
    await tester.ensureVisible(find.byKey(const Key('finding-door-scuff')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('finding-door-scuff')));
    // The sheet's close-up photo can't decode in tests, so its loading
    // spinner never stops and pumpAndSettle would wait forever.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('damage-sheet')), findsOneWidget);
  });

  testWidgets('a clean car says no damage was found', (tester) async {
    await pumpDetail(tester, yaris);
    await tester.scrollUntilVisible(
      find.text('No damage found'),
      300,
      scrollable: find.descendant(
        of: find.byKey(const Key('overview-tab')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('No damage found'), findsOneWidget);
  });

  testWidgets('Photos tab has exterior and interior sections, and opens the '
      'gallery', (tester) async {
    await pumpDetail(tester, civic);

    await tester.tap(find.byKey(const Key('tab-photos')));
    await tester.pumpAndSettle();

    // 8 key angles + 3 exterior close-ups; 8 interior shots + 1 close-up.
    expect(find.text('Exterior · 11'), findsOneWidget);

    await tester.tap(find.byKey(const Key('photo-Front three-quarter')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('gallery-caption'))).data,
      'Front three-quarter  ·  1 / 20',
    );

    await tester.tap(find.byKey(const Key('gallery-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gallery-caption')), findsNothing);
  });

  group('offers', () {
    Offer offer(String id, String buyerId, String name, int amount) => Offer(
      id: id,
      listingId: civic.id,
      buyerId: buyerId,
      buyerName: name,
      amount: amount,
      createdAt: DateTime(2026, 12, 20, 15, 30),
    );

    testWidgets('the history shortens names and marks your own offer', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        civic,
        offersOnCar: [
          offer('a', 'demo-buyer-0', 'Hamza Siddiqui', 5050000),
          offer('b', TestUsers.member.uid, 'Ali Khan', 5000000),
        ],
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('offer-history')),
        300,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('overview-tab')),
              matching: find.byType(Scrollable),
            )
            .first,
      );

      expect(find.text('Rs 50,50,000'), findsOneWidget);
      expect(find.textContaining('Hamza S.'), findsOneWidget);
      expect(find.textContaining('You ·'), findsOneWidget);
      expect(find.text('Top offer'), findsNWidgets(2)); // Bar and badge.
    });

    testWidgets('the seller sees their offers instead of an offer button', (
      tester,
    ) async {
      const seller = AppUser(
        uid: 'demo-seller',
        email: 'seller@example.com',
        name: 'Seller',
        role: UserRole.user,
      );
      await pumpDetail(tester, civic, user: seller);

      expect(find.text('See offers (3)'), findsOneWidget);
      expect(find.byKey(const Key('make-offer')), findsNothing);
    });

    testWidgets('a sold car takes no more offers', (tester) async {
      await pumpDetail(
        tester,
        civic.copyWithBid(5100000, status: ListingStatus.sold),
      );

      expect(find.text('Sold'), findsNWidgets(2)); // Caption and button.
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('make-offer')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('the top bidder is told when someone outbids them', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        civic.copyWithBid(5100000, topBidderId: TestUsers.member.uid),
      );
      expect(find.text('Your offer leads'), findsOneWidget);
      expect(find.text('Raise offer'), findsOneWidget);

      listing.add(
        Right(civic.copyWithBid(5200000, topBidderId: 'demo-buyer-2')),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('outbid-notice')), findsOneWidget);
      expect(find.textContaining("You've been outbid"), findsOneWidget);
      expect(find.text('Make an offer'), findsOneWidget);
    });

    testWidgets('making an offer: too low is refused, then review and send', (
      tester,
    ) async {
      when(
        () => offers.placeOffer(
          listingId: any(named: 'listingId'),
          buyerId: any(named: 'buyerId'),
          buyerName: any(named: 'buyerName'),
          amount: any(named: 'amount'),
        ),
      ).thenAnswer(
        (_) async =>
            Right(offer('new', TestUsers.member.uid, 'Ali Khan', 5060000)),
      );
      await pumpDetail(tester, civic);

      await tester.tap(find.byKey(const Key('make-offer')));
      await tester.pumpAndSettle();
      expect(find.text('Rs 50,60,000'), findsOneWidget); // The minimum.

      await tester.enterText(find.byKey(const Key('offer-amount')), '5000000');
      await tester.pump();
      expect(
        find.textContaining('Offer at least Rs 50,60,000'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('review-offer')))
            .onPressed,
        isNull,
      );

      await tester.tap(find.byKey(const Key('offer-suggest-5060000')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('review-offer')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('offer-review')), findsOneWidget);
      expect(find.text("You're offering"), findsOneWidget);

      await tester.tap(find.byKey(const Key('send-offer')));
      await tester.pumpAndSettle();

      verify(
        () => offers.placeOffer(
          listingId: civic.id,
          buyerId: TestUsers.member.uid,
          buyerName: 'Ali Khan',
          amount: 5060000,
        ),
      ).called(1);
      expect(find.byKey(const Key('offer-review')), findsNothing);
      expect(find.textContaining('is the top offer'), findsOneWidget);
    });

    testWidgets('a rival offer while reviewing blocks sending', (tester) async {
      await pumpDetail(tester, civic);
      await tester.tap(find.byKey(const Key('make-offer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('offer-suggest-5060000')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('review-offer')));
      await tester.pumpAndSettle();

      listing.add(Right(civic.copyWithBid(5100000, topBidderId: 'x')));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('The top offer just changed'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('send-offer')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('a refused offer goes back to the amount with the reason', (
      tester,
    ) async {
      when(
        () => offers.placeOffer(
          listingId: any(named: 'listingId'),
          buyerId: any(named: 'buyerId'),
          buyerName: any(named: 'buyerName'),
          amount: any(named: 'amount'),
        ),
      ).thenAnswer(
        (_) async => const Left(
          ValidationFailure(
            'The top offer is Rs 51,00,000. Offer at least Rs 51,10,000.',
          ),
        ),
      );
      await pumpDetail(tester, civic);
      await tester.tap(find.byKey(const Key('make-offer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('offer-suggest-5060000')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('review-offer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('send-offer')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('offer-amount')), findsOneWidget);
      expect(
        find.textContaining('Offer at least Rs 51,10,000'),
        findsOneWidget,
      );
    });
  });

  testWidgets('a removed listing shows "no longer listed"', (tester) async {
    await pumpDetail(tester, null);
    expect(find.text('This car is no longer listed'), findsOneWidget);
  });

  testWidgets('sideways swipes do not switch tabs (they turn the car)', (
    tester,
  ) async {
    await pumpDetail(tester, civic);
    await tester.fling(
      find.byKey(const Key('overview-tab')),
      const Offset(-300, 0),
      2000,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('overview-tab')), findsOneWidget);
    expect(find.byKey(const Key('photos-tab')), findsNothing);
  });
}

extension on Listing {
  Listing copyWithBid(
    int bid, {
    String? topBidderId,
    ListingStatus? status,
    String? sellerId,
  }) => Listing(
    id: id,
    sellerId: sellerId ?? this.sellerId,
    make: make,
    model: model,
    year: year,
    mileageKm: mileageKm,
    city: city,
    askingPrice: askingPrice,
    transmission: transmission,
    fuel: fuel,
    exteriorFrames: exteriorFrames,
    interiorFrames: interiorFrames,
    interiorPhotos: interiorPhotos,
    hotspots: hotspots,
    publishedAt: publishedAt,
    highestBid: bid,
    offerCount: offerCount + 1,
    topBidderId: topBidderId,
    status: status ?? this.status,
    windowEndsAt: windowEndsAt,
    windowNumber: windowNumber,
  );
}

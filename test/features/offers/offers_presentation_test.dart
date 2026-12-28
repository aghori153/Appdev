import 'dart:async';

import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/cubit/listing_detail_cubit.dart';
import 'package:bidcar/features/offers/domain/entities/offer.dart';
import 'package:bidcar/features/offers/domain/usecases/offer_usecases.dart';
import 'package:bidcar/features/offers/presentation/cubit/offers_cubits.dart';
import 'package:bidcar/features/offers/presentation/pages/listing_offers_page.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mock_cubits.dart';
import '../../helpers/mocks.dart';
import '../../helpers/test_listings.dart';

Offer _offer(String id, String buyer, String name, int amount) => Offer(
  id: id,
  listingId: 'l1',
  buyerId: buyer,
  buyerName: name,
  amount: amount,
  createdAt: DateTime(2026, 12, 20, 10),
);

const _seller = AppUser(
  uid: 'seller-l1',
  email: 'seller@example.com',
  name: 'Seller',
  role: UserRole.user,
);

void main() {
  late MockOffersRepository offers;

  setUp(() => offers = MockOffersRepository());

  group('PlaceOfferCubit', () {
    void stub(Either<Failure, Offer> result) => when(
      () => offers.placeOffer(
        listingId: any(named: 'listingId'),
        buyerId: any(named: 'buyerId'),
        buyerName: any(named: 'buyerName'),
        amount: any(named: 'amount'),
      ),
    ).thenAnswer((_) async => result);

    final placed = _offer('o1', 'member-1', 'Ali Khan', 4600000);

    blocTest<PlaceOfferCubit, PlaceOfferState>(
      'sends the offer in the buyer name',
      setUp: () => stub(Right(placed)),
      build: () => PlaceOfferCubit(placeOffer: PlaceOffer(offers)),
      act: (cubit) => cubit.place(
        listingId: 'l1',
        buyer: TestUsers.member,
        amount: 4600000,
      ),
      expect: () => [const PlaceOfferSending(4600000), PlaceOfferSent(placed)],
    );

    blocTest<PlaceOfferCubit, PlaceOfferState>(
      'a second tap while sending is ignored',
      setUp: () => stub(Right(placed)),
      build: () => PlaceOfferCubit(placeOffer: PlaceOffer(offers)),
      act: (cubit) async {
        unawaited(
          cubit.place(
            listingId: 'l1',
            buyer: TestUsers.member,
            amount: 4600000,
          ),
        );
        await cubit.place(
          listingId: 'l1',
          buyer: TestUsers.member,
          amount: 4600000,
        );
      },
      verify: (_) => verify(
        () => offers.placeOffer(
          listingId: any(named: 'listingId'),
          buyerId: any(named: 'buyerId'),
          buyerName: any(named: 'buyerName'),
          amount: any(named: 'amount'),
        ),
      ).called(1),
    );

    blocTest<PlaceOfferCubit, PlaceOfferState>(
      'shows why an offer was refused',
      setUp: () => stub(const Left(ValidationFailure('Outbid'))),
      build: () => PlaceOfferCubit(placeOffer: PlaceOffer(offers)),
      act: (cubit) =>
          cubit.place(listingId: 'l1', buyer: TestUsers.member, amount: 1),
      expect: () => const [PlaceOfferSending(1), PlaceOfferFailure('Outbid')],
    );
  });

  group('OffersCubit', () {
    blocTest<OffersCubit, OffersState>(
      'follows the offers on a listing',
      setUp: () => when(() => offers.watchOffers('l1'))
          .thenAnswer((_) => Stream.value(Right([_offer('a', 'b', 'B', 1)]))),
      build: () => OffersCubit(watchOffers: WatchOffers(offers)),
      act: (cubit) => cubit.watch('l1'),
      expect: () => [
        const OffersLoading(),
        OffersLoaded([_offer('a', 'b', 'B', 1)]),
      ],
    );
  });

  group('Seller offers page', () {
    late MockListingsRepository listings;
    late StreamController<Either<Failure, List<Offer>>> offerList;
    late StreamController<Either<Failure, Listing?>> listing;

    setUp(() {
      listings = MockListingsRepository();
      offerList = StreamController.broadcast();
      listing = StreamController.broadcast();
      when(() => listings.watchListing(any()))
          .thenAnswer((_) => listing.stream);
      when(() => offers.watchOffers(any())).thenAnswer((_) => offerList.stream);
      sl
        ..registerFactory(
          () => ListingDetailCubit(watchListing: WatchListing(listings)),
        )
        ..registerFactory(() => OffersCubit(watchOffers: WatchOffers(offers)))
        ..registerFactory(
          () => AcceptOfferCubit(acceptOffer: AcceptOffer(offers)),
        );
    });

    tearDown(() async {
      await offerList.close();
      await listing.close();
      await sl.reset();
    });

    Future<void> pumpPage(
      WidgetTester tester, {
      required AppUser user,
      required Listing car,
      required List<Offer> list,
    }) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        BlocProvider<AuthCubit>.value(
          value: mockAuthCubit(Authenticated(user)),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ListingOffersPage(listingId: 'l1'),
          ),
        ),
      );
      listing.add(Right(car));
      offerList.add(Right(list));
      await tester.pump();
      await tester.pump();
    }

    final car = testListing(highestBid: 4600000, offerCount: 2);
    final list = [
      _offer('top', 'b2', 'Sara Ahmed', 4600000),
      _offer('low', 'b1', 'Ali Khan', 4400000),
    ];

    testWidgets('the seller sees full names and can accept any offer', (
      tester,
    ) async {
      when(
        () => offers.acceptOffer(
          listingId: 'l1',
          offerId: 'low',
          sellerId: 'seller-l1',
        ),
      ).thenAnswer((_) async => const Right(unit));
      await pumpPage(tester, user: _seller, car: car, list: list);

      expect(find.textContaining('Sara Ahmed'), findsOneWidget);
      expect(find.textContaining('Ali Khan'), findsOneWidget);
      expect(find.byKey(const Key('accept-top')), findsOneWidget);

      await tester.tap(find.byKey(const Key('accept-low')));
      await tester.pumpAndSettle();
      expect(find.text('Sell to Ali Khan?'), findsOneWidget);

      await tester.tap(find.byKey(const Key('confirm-accept')));
      await tester.pumpAndSettle();

      verify(
        () => offers.acceptOffer(
          listingId: 'l1',
          offerId: 'low',
          sellerId: 'seller-l1',
        ),
      ).called(1);
      expect(find.textContaining('Sold to Ali Khan'), findsOneWidget);
    });

    testWidgets('cancelling the confirm sells nothing', (tester) async {
      await pumpPage(tester, user: _seller, car: car, list: list);

      await tester.tap(find.byKey(const Key('accept-top')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      verifyNever(
        () => offers.acceptOffer(
          listingId: any(named: 'listingId'),
          offerId: any(named: 'offerId'),
          sellerId: any(named: 'sellerId'),
        ),
      );
    });

    testWidgets('other members see the offers but no Accept buttons', (
      tester,
    ) async {
      await pumpPage(tester, user: TestUsers.member, car: car, list: list);

      expect(find.text('Rs 46,00,000'), findsOneWidget);
      expect(find.byKey(const Key('accept-top')), findsNothing);
    });

    testWidgets('a sold car shows the accepted and declined offers', (
      tester,
    ) async {
      final sold = Listing(
        id: car.id,
        sellerId: car.sellerId,
        make: car.make,
        model: car.model,
        year: car.year,
        mileageKm: car.mileageKm,
        city: car.city,
        askingPrice: car.askingPrice,
        transmission: car.transmission,
        fuel: car.fuel,
        exteriorFrames: car.exteriorFrames,
        publishedAt: car.publishedAt,
        highestBid: 4600000,
        offerCount: 2,
        status: ListingStatus.sold,
        acceptedOfferId: 'low',
      );
      await pumpPage(tester, user: _seller, car: sold, list: list);

      expect(find.text('Accepted'), findsOneWidget);
      expect(find.text('Declined'), findsOneWidget);
      expect(find.byKey(const Key('accept-top')), findsNothing);
    });
  });
}

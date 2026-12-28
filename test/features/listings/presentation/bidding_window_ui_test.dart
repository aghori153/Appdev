import 'dart:async';

import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/core/utils/clock.dart';
import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/inspection/domain/usecases/inspection_usecases.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
import 'package:bidcar/features/listings/presentation/cubit/listing_detail_cubit.dart';
import 'package:bidcar/features/listings/presentation/pages/listing_detail_page.dart';
import 'package:bidcar/features/listings/presentation/seller/seller_actions_cubit.dart';
import 'package:bidcar/features/listings/presentation/widgets/window_countdown.dart';
import 'package:bidcar/features/offers/domain/entities/offer.dart';
import 'package:bidcar/features/offers/domain/usecases/offer_usecases.dart';
import 'package:bidcar/features/offers/presentation/cubit/offers_cubits.dart';
import 'package:bidcar/features/offers/presentation/widgets/offer_history.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mock_cubits.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/test_listings.dart';

const _seller = AppUser(
  uid: 'seller-l1',
  email: 'seller@example.com',
  name: 'Sana Seller',
  role: UserRole.user,
);

void main() {
  final closesAt = DateTime(2026, 12, 20, 21);
  final now = closesAt.add(const Duration(hours: 2)); // Just after closing.

  late MockListingsRepository listings;
  late MockOffersRepository offers;
  late MockInspectionRepository inspections;
  late StreamController<Either<Failure, Listing?>> listing;

  setUp(() {
    listings = MockListingsRepository();
    offers = MockOffersRepository();
    inspections = MockInspectionRepository();
    listing = StreamController.broadcast();
    when(() => listings.watchListing(any())).thenAnswer((_) => listing.stream);
    when(() => offers.watchOffers(any()))
        .thenAnswer((_) => Stream.value(const Right([])));
    sl
      ..registerSingleton<Clock>(Clock.fixed(now))
      ..registerFactory(() => OffersCubit(watchOffers: WatchOffers(offers)))
      ..registerFactory(
        () => SellerActionsCubit(
          renewBidding: RenewBidding(listings),
          requestReinspection: RequestReinspection(inspections),
        ),
      );
  });

  tearDown(() async {
    await listing.close();
    await sl.reset();
  });

  Listing car({int? bid, int window = 1, DateTime? endsAt}) => testListing(
    askingPrice: 5000000,
    highestBid: bid,
    offerCount: bid == null ? 0 : 1,
    windowEndsAt: endsAt ?? closesAt,
    windowNumber: window,
  );

  Future<void> pumpDetail(
    WidgetTester tester,
    Listing car, {
    AppUser user = TestUsers.member,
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
            listingId: car.id,
            preloadSpin: false,
            cubit: ListingDetailCubit(watchListing: WatchListing(listings)),
          ),
        ),
      ),
    );
    listing.add(Right(car));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
  }

  group('WindowCountdown', () {
    Future<void> pumpCountdown(WidgetTester tester, DateTime endsAt) =>
        tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(body: WindowCountdown(endsAt: endsAt)),
          ),
        );

    testWidgets('counts down in days, then hours', (tester) async {
      await pumpCountdown(tester, now.add(const Duration(days: 6, hours: 4)));
      expect(find.text('6d 4h left'), findsOneWidget);

      await pumpCountdown(tester, now.add(const Duration(hours: 3)));
      expect(find.text('3h 0m left'), findsOneWidget);
    });

    testWidgets('turns red in the last hour', (tester) async {
      await pumpCountdown(tester, now.add(const Duration(minutes: 20)));
      final text = tester.widget<Text>(find.text('20m left'));
      expect(text.style?.color, AppTheme.light.colorScheme.error);
    });

    testWidgets('says when bidding has closed', (tester) async {
      await pumpCountdown(tester, now.subtract(const Duration(minutes: 1)));
      expect(find.text('Bidding closed'), findsOneWidget);
      expect(find.byIcon(Icons.timer_off_outlined), findsOneWidget);
    });
  });

  testWidgets('a lowered price shows the old one struck through', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: AskingPrice(askingPrice: 4700000, previousAskingPrice: 5000000),
        ),
      ),
    );

    expect(find.text('Rs 47 lakh'), findsOneWidget);
    expect(find.text('Price lowered'), findsOneWidget);
    final old = tester.widget<Text>(find.byKey(const Key('previous-price')));
    expect(old.style?.decoration, TextDecoration.lineThrough);
  });

  group('after bidding closes', () {
    testWidgets('buyers see the seller deciding and cannot offer', (
      tester,
    ) async {
      await pumpDetail(tester, car(bid: 4500000));

      expect(find.text('Bidding closed'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('make-offer')),
      );
      expect(button.onPressed, isNull);
      expect(find.text('Seller deciding'), findsOneWidget);
    });

    testWidgets('the seller is told to choose an offer by a deadline', (
      tester,
    ) async {
      await pumpDetail(tester, car(bid: 4500000), user: _seller);

      expect(find.text('Bidding closed with good offers'), findsOneWidget);
      expect(find.textContaining('Choose one by 22 Dec'), findsOneWidget);
      expect(find.text('Choose an offer'), findsOneWidget);
    });

    testWidgets('renewing: raising the price is refused, lowering works', (
      tester,
    ) async {
      when(
        () => listings.renewBidding(
          listingId: any(named: 'listingId'),
          sellerId: any(named: 'sellerId'),
          newAskingPrice: any(named: 'newAskingPrice'),
        ),
      ).thenAnswer((_) async => Right(car()));
      await pumpDetail(tester, car(), user: _seller);

      await tester.tap(find.byKey(const Key('bar-renew')));
      await tester.pumpAndSettle();
      expect(find.text('Renew bidding'), findsWidgets);
      expect(find.textContaining('Free renewal 1 of 3'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('renew-price')), '5500000');
      await tester.pump();
      expect(find.textContaining('not raise it'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('renew-price')), '4700000');
      await tester.pump();
      await tester.tap(find.byKey(const Key('confirm-renew')));
      await tester.pumpAndSettle();

      verify(
        () => listings.renewBidding(
          listingId: 'l1',
          sellerId: 'seller-l1',
          newAskingPrice: 4700000,
        ),
      ).called(1);
      expect(find.textContaining('open again for 7 days'), findsOneWidget);
    });

    testWidgets('after the free renewals the seller asks for a re-inspection', (
      tester,
    ) async {
      when(
        () => inspections.requestReinspection(
          listingId: any(named: 'listingId'),
          sellerId: any(named: 'sellerId'),
          sellerName: any(named: 'sellerName'),
        ),
      ).thenAnswer((_) async => const Right('req-2'));
      await pumpDetail(tester, car(window: 4), user: _seller);

      expect(find.text('Free renewals used'), findsOneWidget);
      await tester.tap(find.byKey(const Key('bar-reinspect')));
      await tester.pumpAndSettle();
      expect(find.text('Time for a fresh inspection'), findsOneWidget);

      await tester.tap(find.byKey(const Key('confirm-reinspect')));
      await tester.pumpAndSettle();

      verify(
        () => inspections.requestReinspection(
          listingId: 'l1',
          sellerId: 'seller-l1',
          sellerName: 'Sana Seller',
        ),
      ).called(1);
      expect(find.textContaining('Re-inspection requested'), findsOneWidget);
    });

    testWidgets('while open, the bar counts down to the close', (tester) async {
      await pumpDetail(
        tester,
        car(endsAt: now.add(const Duration(days: 2, hours: 5))),
      );

      expect(find.text('2d 5h left'), findsOneWidget);
      expect(find.text('Make an offer'), findsOneWidget);
    });
  });

  group('offerBadge', () {
    Offer offer({int window = 1, int amount = 4500000}) => Offer(
      id: 'o',
      listingId: 'l1',
      buyerId: 'b',
      buyerName: 'B',
      amount: amount,
      window: window,
      createdAt: DateTime(2026, 12, 19),
    );

    test('offers from an earlier window read as expired', () {
      final renewed = testListing(windowNumber: 2, highestBid: 4500000);
      expect(offerBadge(offer(), renewed, now: now)?.$1, 'Expired');
    });

    test('a current offer at the top reads as the top offer', () {
      final open = testListing(highestBid: 4500000);
      expect(offerBadge(offer(), open, now: now)?.$1, 'Top offer');
    });

    test('offers on a window that closed unsold read as expired', () {
      final closed = car(bid: 3000000);
      expect(
        offerBadge(offer(amount: 3000000), closed, now: now)?.$1,
        'Expired',
      );
    });
  });
}

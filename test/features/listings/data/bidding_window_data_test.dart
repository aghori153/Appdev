import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/core/utils/clock.dart';
import 'package:bidcar/features/inspection/data/datasources/inspection_remote_data_source.dart';
import 'package:bidcar/features/inspection/data/models/inspection_request_model.dart';
import 'package:bidcar/features/inspection/data/repositories/inspection_repository_impl.dart';
import 'package:bidcar/features/listings/data/datasources/listings_remote_data_source.dart';
import 'package:bidcar/features/listings/data/models/listing_model.dart';
import 'package:bidcar/features/listings/data/repositories/listings_repository_impl.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/offers/data/datasources/offers_remote_data_source.dart';
import 'package:bidcar/features/offers/data/repositories/offers_repository_impl.dart';
import 'package:bidcar/features/offers/domain/entities/offer.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/bidding_fakes.dart';
import '../../../helpers/inspection_fakes.dart';
import '../../../helpers/test_listings.dart';

/// A clock the test can move forward.
class _TestClock extends Clock {
  _TestClock(this.time) : super();

  DateTime time;

  @override
  DateTime now() => time;
}

void main() {
  final closesAt = DateTime(2026, 12, 20, 21);
  late FakeFirebaseFirestore firestore;
  late _TestClock clock;
  late ListingsRepositoryImpl listings;
  late OffersRepositoryImpl offers;
  late InspectionRepositoryImpl inspections;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    clock = _TestClock(closesAt.subtract(const Duration(days: 1)));
    listings = ListingsRepositoryImpl(
      ListingsRemoteDataSource(firestore: firestore, clock: clock),
    );
    offers = OffersRepositoryImpl(
      OffersRemoteDataSource(firestore: firestore, clock: clock),
    );
    inspections = InspectionRepositoryImpl(
      InspectionRemoteDataSource(firestore: firestore, clock: clock),
    );
  });

  Future<void> seed({int window = 1, int? bid, String? topBidder}) async {
    await seedBid(firestore, buyerId: 'b1', listingIds: ['l1']);
    return ListingsRemoteDataSource(firestore: firestore).put(
      testListing(
        id: 'l1',
        askingPrice: 5000000,
        windowEndsAt: closesAt,
        windowNumber: window,
        highestBid: bid,
        offerCount: bid == null ? 0 : 1,
        topBidderId: topBidder,
      ),
    );
  }

  Future<Listing> read() async {
    final doc = await firestore.collection('listings').doc('l1').get();
    return ListingModel.fromMap('l1', doc.data()!);
  }

  group('renewBidding', () {
    test('opens a fresh 7-day window and clears the top offer', () async {
      await seed(bid: 4000000, topBidder: 'b1');
      clock.time = closesAt.add(const Duration(hours: 2));

      final result = await listings.renewBidding(
        listingId: 'l1',
        sellerId: 'seller-l1',
      );

      expect(result.isRight(), isTrue);
      final l = await read();
      expect(l.windowNumber, 2);
      expect(l.windowEndsAt, clock.time.add(const Duration(days: 7)));
      expect(l.highestBid, isNull);
      expect(l.topBidderId, isNull);
      expect(l.offerCount, 0);
      expect(l.priceLowered, isFalse);
    });

    test('a lower price is remembered for the "Price lowered" badge', () async {
      await seed();
      clock.time = closesAt.add(const Duration(hours: 2));

      await listings.renewBidding(
        listingId: 'l1',
        sellerId: 'seller-l1',
        newAskingPrice: 4700000,
      );

      final l = await read();
      expect(l.askingPrice, 4700000);
      expect(l.previousAskingPrice, 5000000);
      expect(l.priceLowered, isTrue);
    });

    test('the price can be kept or lowered, never raised', () async {
      await seed();
      clock.time = closesAt.add(const Duration(hours: 2));

      final result = await listings.renewBidding(
        listingId: 'l1',
        sellerId: 'seller-l1',
        newAskingPrice: 5500000,
      );

      expect(result.getLeft().toNullable(), isA<ValidationFailure>());
      expect((await read()).windowNumber, 1);
    });

    test("can't renew while bidding is still open", () async {
      await seed();
      final result = await listings.renewBidding(
        listingId: 'l1',
        sellerId: 'seller-l1',
      );
      expect(result.getLeft().toNullable()?.message, 'Bidding is still open.');
    });

    test('only the seller can renew', () async {
      await seed();
      clock.time = closesAt.add(const Duration(hours: 2));
      final result = await listings.renewBidding(
        listingId: 'l1',
        sellerId: 'someone-else',
      );
      expect(
        result.getLeft().toNullable()?.message,
        contains('Only the seller'),
      );
    });

    test('after three renewals it asks for a re-inspection', () async {
      await seed(window: 4);
      clock.time = closesAt.add(const Duration(hours: 2));
      final result = await listings.renewBidding(
        listingId: 'l1',
        sellerId: 'seller-l1',
      );
      expect(result.getLeft().toNullable()?.message, contains('re-inspection'));
    });
  });

  group('offers and windows', () {
    test('each offer records its window', () async {
      await seed(window: 2);
      final offer = await offers.placeOffer(
        listingId: 'l1',
        buyerId: 'b1',
        buyerName: 'B',
        amount: 4500000,
      );
      expect(offer.getRight().toNullable()!.window, 2);
      final stored = await offers.watchOffers('l1').first;
      expect(stored.getRight().toNullable()!.single.window, 2);
    });

    test('no offers once the window has closed', () async {
      await seed();
      clock.time = closesAt.add(const Duration(seconds: 1));
      final result = await offers.placeOffer(
        listingId: 'l1',
        buyerId: 'b1',
        buyerName: 'B',
        amount: 4500000,
      );
      expect(result.getLeft().toNullable()?.message, contains('closed'));
    });

    test(
      'the seller may accept for 48 hours after closing, not after',
      () async {
        await seed();
        final id = (await offers.placeOffer(
          listingId: 'l1',
          buyerId: 'b1',
          buyerName: 'B',
          amount: 4500000,
        )).getRight().toNullable()!.id;

        clock.time = closesAt.add(const Duration(hours: 49));
        final late = await offers.acceptOffer(
          listingId: 'l1',
          offerId: id,
          sellerId: 'seller-l1',
        );
        expect(late.getLeft().toNullable()?.message, contains('48 hours'));

        clock.time = closesAt.add(const Duration(hours: 47));
        final inTime = await offers.acceptOffer(
          listingId: 'l1',
          offerId: id,
          sellerId: 'seller-l1',
        );
        expect(inTime.isRight(), isTrue);
      },
    );

    test('an offer from before a renewal can no longer be accepted', () async {
      await seed();
      final id = (await offers.placeOffer(
        listingId: 'l1',
        buyerId: 'b1',
        buyerName: 'B',
        amount: 3000000, // Not meaningful: straight to renewal.
      )).getRight().toNullable()!.id;
      clock.time = closesAt.add(const Duration(hours: 1));
      await listings.renewBidding(listingId: 'l1', sellerId: 'seller-l1');

      final result = await offers.acceptOffer(
        listingId: 'l1',
        offerId: id,
        sellerId: 'seller-l1',
      );

      expect(result.getLeft().toNullable()?.message, contains('expired'));
      final stored = await offers.watchOffers('l1').first;
      expect(
        stored.getRight().toNullable()!.single.status,
        OfferStatus.pending,
      );
    });
  });

  group('requestReinspection', () {
    Future<void> seedRequest() => firestore
        .collection('inspectionRequests')
        .doc('l1')
        .set(
          InspectionRequestModel.newRequest(
            sellerId: 'seller-l1',
            sellerName: 'Ali Khan',
            car: testCar,
          ),
        );

    test(
      'files a new request from the old one and withdraws the listing',
      () async {
        await seed(window: 4);
        await seedRequest();
        clock.time = closesAt.add(const Duration(hours: 1));

        final result = await inspections.requestReinspection(
          listingId: 'l1',
          sellerId: 'seller-l1',
          sellerName: 'Ali Khan',
        );

        final newId = result.getRight().toNullable()!;
        expect(newId, isNot('l1'));
        final request = (await inspections.getRequest(newId))
            .getRight()
            .toNullable()!;
        expect(request.car.address, testCar.address); // From the old request.
        expect(request.car.askingPrice, 5000000); // From the listing.
        expect((await read()).status, ListingStatus.withdrawn);
      },
    );

    test('is refused while renewals are left', () async {
      await seed(window: 2);
      clock.time = closesAt.add(const Duration(hours: 1));

      final result = await inspections.requestReinspection(
        listingId: 'l1',
        sellerId: 'seller-l1',
        sellerName: 'Ali Khan',
      );

      expect(result.getLeft().toNullable(), isA<ValidationFailure>());
      expect((await read()).status, ListingStatus.live);
    });
  });
}

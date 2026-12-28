import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/core/utils/clock.dart';
import 'package:bidcar/features/bidding/data/datasources/bidding_remote_data_source.dart';
import 'package:bidcar/features/bidding/data/models/bidding_models.dart';
import 'package:bidcar/features/bidding/data/repositories/bidding_repository_impl.dart';
import 'package:bidcar/features/bidding/domain/bid_rules.dart';
import 'package:bidcar/features/bidding/domain/entities/bidding.dart';
import 'package:bidcar/features/listings/data/datasources/listings_remote_data_source.dart';
import 'package:bidcar/features/listings/data/models/listing_model.dart';
import 'package:bidcar/features/listings/data/repositories/listings_repository_impl.dart';
import 'package:bidcar/features/listings/domain/bidding_window.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/offers/data/datasources/offers_remote_data_source.dart';
import 'package:bidcar/features/offers/data/repositories/offers_repository_impl.dart';
import 'package:bidcar/features/offers/domain/entities/offer.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

import '../../helpers/test_listings.dart';

class _TestClock extends Clock {
  _TestClock(this.time);

  DateTime time;

  @override
  DateTime now() => time;
}

void main() {
  final closesAt = DateTime(2026, 12, 25, 21);
  late FakeFirebaseFirestore firestore;
  late _TestClock clock;
  late BiddingRepositoryImpl bidding;
  late OffersRepositoryImpl offers;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    clock = _TestClock(DateTime(2026, 12, 20, 12));
    final offersRemote = OffersRemoteDataSource(
      firestore: firestore,
      clock: clock,
    );
    offers = OffersRepositoryImpl(offersRemote);
    bidding = BiddingRepositoryImpl(
      BiddingRemoteDataSource(
        firestore: firestore,
        offers: offersRemote,
        clock: clock,
      ),
    );
    final listings = ListingsRemoteDataSource(firestore: firestore);
    // Three cars from three sellers, open until the 25th.
    for (final (id, price) in [
      ('civic', 5200000),
      ('city', 2700000),
      ('corolla', 6100000),
    ]) {
      await listings.put(
        testListing(id: id, askingPrice: price, windowEndsAt: closesAt),
      );
    }
  });

  T right<T>(Either<Failure, T> e) => e.getRight().toNullable() as T;
  String? leftMessage<T>(Either<Failure, T> e) =>
      e.getLeft().toNullable()?.message;

  // Read straight from the fake database: its live streams can lag a
  // moment behind a transaction that has just finished.
  Future<Wallet> wallet(String uid) async => WalletModel.fromMap(
    (await firestore.collection('wallets').doc(uid).get()).data(),
  );

  Future<Listing> car(String id) async {
    final doc = await firestore.collection('listings').doc(id).get();
    return ListingModel.fromMap(id, doc.data()!);
  }

  Future<Bid> bid(String id) async {
    final doc = await firestore.collection('bids').doc(id).get();
    return BidModel.fromMap(id, doc.data()!);
  }

  Future<Offer> offer(String buyer, String listingId, int amount) async =>
      right(
        await offers.placeOffer(
          listingId: listingId,
          buyerId: buyer,
          buyerName: buyer,
          amount: amount,
        ),
      );

  Future<List<ActivityItem>> notes(String uid) async {
    final snap = await firestore
        .collection('users')
        .doc(uid)
        .collection('activity')
        .get();
    return [for (final d in snap.docs) ActivityModel.fromMap(d.id, d.data())];
  }

  group('BidRules', () {
    test('deposits come in three flat bands', () {
      expect(BidRules.depositFor(1500000), 10000);
      expect(BidRules.depositFor(2700000), 25000);
      expect(BidRules.depositFor(5000000), 25000);
      expect(BidRules.depositFor(6100000), 50000);
    });
  });

  group('wallet and bids', () {
    test('top-up adds demo money', () async {
      await bidding.topUp('ali', 100000);
      expect(await wallet('ali'), const Wallet(balance: 100000));
    });

    test('a single bid holds its deposit', () async {
      await bidding.topUp('ali', 100000);

      final b = right(
        await bidding.createBid(buyerId: 'ali', listingIds: ['city']),
      );

      expect(b.type, BidType.single);
      expect(b.deposit, 25000);
      expect(await wallet('ali'), const Wallet(balance: 75000, held: 25000));
    });

    test('a group shares one deposit, set by its dearest car', () async {
      await bidding.topUp('ali', 100000);

      final b = right(
        await bidding.createBid(
          buyerId: 'ali',
          listingIds: ['corolla', 'city'],
        ),
      );

      expect(b.type, BidType.group);
      expect(b.priorityOf('corolla'), 1);
      expect(b.deposit, 50000);
      expect((await wallet('ali')).held, 50000);
    });

    test('not enough in the wallet is refused', () async {
      final result = await bidding.createBid(
        buyerId: 'ali',
        listingIds: ['civic'],
      );
      expect(leftMessage(result), contains('Top up first'));
    });

    test('one group at a time, and a car in one bid only', () async {
      await bidding.topUp('ali', 300000);
      await bidding.createBid(buyerId: 'ali', listingIds: ['civic', 'city']);

      final second = await bidding.createBid(
        buyerId: 'ali',
        listingIds: ['corolla', 'city'],
      );
      final again = await bidding.createBid(
        buyerId: 'ali',
        listingIds: ['civic'],
      );

      expect(leftMessage(second), contains('already have a group'));
      expect(leftMessage(again), contains('already in one of your bids'));
    });

    test("you can't bid on your own car or a closed one", () async {
      await bidding.topUp('seller-civic', 100000);
      final own = await bidding.createBid(
        buyerId: 'seller-civic',
        listingIds: ['civic'],
      );
      expect(leftMessage(own), contains('own car'));

      await bidding.topUp('ali', 100000);
      clock.time = closesAt.add(const Duration(minutes: 1));
      final closed = await bidding.createBid(
        buyerId: 'ali',
        listingIds: ['civic'],
      );
      expect(leftMessage(closed), contains('closed'));
    });

    test('adding a dearer car raises the deposit by the difference', () async {
      await bidding.topUp('ali', 100000);
      final group = right(
        await bidding.createBid(buyerId: 'ali', listingIds: ['civic', 'city']),
      );

      final grown = right(
        await bidding.addToGroup(
          bidId: group.id,
          buyerId: 'ali',
          listingId: 'corolla',
        ),
      );

      expect(grown.listingIds, ['civic', 'city', 'corolla']);
      expect(grown.deposit, 50000);
      expect(await wallet('ali'), const Wallet(balance: 50000, held: 50000));
    });
  });

  group('offers with bids', () {
    setUp(() async {
      for (final uid in ['ali', 'sara']) {
        await bidding.topUp(uid, 200000);
      }
    });

    test('an offer is tied to its bid and tells the seller', () async {
      final b = right(
        await bidding.createBid(buyerId: 'ali', listingIds: ['civic']),
      );

      final o = await offer('ali', 'civic', 5000000);

      expect(o.bidId, b.id);
      final sellerNotes = await notes('seller-civic');
      expect(sellerNotes.single.type, ActivityType.newOffer);
    });

    test('the buyer who was on top hears they were outbid', () async {
      await bidding.createBid(buyerId: 'ali', listingIds: ['civic']);
      await bidding.createBid(buyerId: 'sara', listingIds: ['civic']);
      await offer('ali', 'civic', 5000000);

      await offer('sara', 'civic', 5100000);

      final aliNotes = await notes('ali');
      expect(aliNotes.single.type, ActivityType.outbid);
      expect(aliNotes.single.body, contains('Rs 51,00,000'));
    });

    test(
      'accepting a single bid sells the car and marks the bid won',
      () async {
        final b = right(
          await bidding.createBid(buyerId: 'ali', listingIds: ['civic']),
        );
        final o = await offer('ali', 'civic', 5000000);

        await offers.acceptOffer(
          listingId: 'civic',
          offerId: o.id,
          sellerId: 'seller-civic',
        );

        expect((await car('civic')).status, ListingStatus.sold);
        expect((await bid(b.id)).status, BidStatus.won);
        expect((await notes('ali')).single.type, ActivityType.won);
      },
    );
  });

  group('groups and the 24-hour choice', () {
    late Bid group;
    late Offer onCivic;
    late Offer onCity;

    setUp(() async {
      await bidding.topUp('ali', 200000);
      await bidding.topUp('sara', 200000);
      // Ali wants the Civic most, then the City.
      group = right(
        await bidding.createBid(buyerId: 'ali', listingIds: ['civic', 'city']),
      );
      await bidding.createBid(buyerId: 'sara', listingIds: ['city']);
      await offer('sara', 'city', 2400000);
      onCivic = await offer('ali', 'civic', 5000000);
      onCity = await offer('ali', 'city', 2500000);
    });

    test(
      'accepting the top-priority car wins it and withdraws the rest',
      () async {
        await offers.acceptOffer(
          listingId: 'civic',
          offerId: onCivic.id,
          sellerId: 'seller-civic',
        );

        expect((await bid(group.id)).status, BidStatus.won);
        final city = await car('city');
        // Sara's lower offer is back on top of the City.
        expect(city.topBidderId, 'sara');
        expect(city.highestBid, 2400000);
        final cityOffers = right(await offers.watchOffers('city').first);
        expect(
          cityOffers.firstWhere((o) => o.id == onCity.id).status,
          OfferStatus.withdrawn,
        );
      },
    );

    test(
      'one held car at a time: a second hold waits for the answer',
      () async {
        await bidding.addToGroup(
          bidId: group.id,
          buyerId: 'ali',
          listingId: 'corolla',
        );
        final onCorolla = await offer('ali', 'corolla', 5000000);
        await offers.acceptOffer(
          listingId: 'city',
          offerId: onCity.id,
          sellerId: 'seller-city',
        );

        final second = await offers.acceptOffer(
          listingId: 'corolla',
          offerId: onCorolla.id,
          sellerId: 'seller-corolla',
        );

        expect(leftMessage(second), contains('choosing between cars'));
        expect((await bid(group.id)).pendingChoice?.listingId, 'city');
        expect((await car('corolla')).reservedFor, isNull);
      },
    );

    test('the top offer is recorded by id, for the security rules', () async {
      final data = (await firestore.collection('listings').doc('city').get())
          .data()!;
      expect(data['topOfferId'], onCity.id);
    });

    test(
      'accepting a lower car while a higher one is open reserves it',
      () async {
        await offers.acceptOffer(
          listingId: 'city',
          offerId: onCity.id,
          sellerId: 'seller-city',
        );

        final city = await car('city');
        expect(BiddingWindow.phaseOf(city, clock.now()), ListingPhase.reserved);
        expect(city.reservedFor, 'ali');
        final b = await bid(group.id);
        expect(b.pendingChoice?.listingId, 'city');
        expect(b.pendingChoice?.deadline, clock.now().add(BidRules.choiceTime));
        expect((await notes('ali')).single.type, ActivityType.chooseCar);

        // Held: no new offers meanwhile.
        final late = await offers.placeOffer(
          listingId: 'city',
          buyerId: 'sara',
          buyerName: 'sara',
          amount: 2600000,
        );
        expect(late.isLeft(), isTrue);
      },
    );

    test(
      'taking the reserved car buys it and drops the rest of the group',
      () async {
        await offers.acceptOffer(
          listingId: 'city',
          offerId: onCity.id,
          sellerId: 'seller-city',
        );

        await bidding.chooseTake(bidId: group.id, buyerId: 'ali');

        expect((await car('city')).status, ListingStatus.sold);
        final b = await bid(group.id);
        expect(b.status, BidStatus.won);
        expect(b.wonListingId, 'city');
        final civic = await car('civic');
        expect(civic.topBidderId, isNull); // Ali's offer withdrawn, no rival.
      },
    );

    test(
      'waiting releases the car to its next offer and leaves the group',
      () async {
        await offers.acceptOffer(
          listingId: 'city',
          offerId: onCity.id,
          sellerId: 'seller-city',
        );

        await bidding.chooseKeepWaiting(bidId: group.id, buyerId: 'ali');

        final city = await car('city');
        expect(BiddingWindow.phaseOf(city, clock.now()), ListingPhase.open);
        expect(city.topBidderId, 'sara');
        expect(city.acceptedOfferId, isNull);
        final b = await bid(group.id);
        expect(b.listingIds, ['civic']);
        expect(b.pendingChoice, isNull);
        expect(b.status, BidStatus.active);
        final sellerNotes = await notes('seller-city');
        expect(
          sellerNotes.map((n) => n.type),
          contains(ActivityType.buyerChose),
        );
      },
    );

    test('no answer in 24 hours: the car is the buyer\'s', () async {
      await offers.acceptOffer(
        listingId: 'city',
        offerId: onCity.id,
        sellerId: 'seller-city',
      );
      clock.time = clock.time.add(const Duration(hours: 25));

      // Before anyone writes anything, the clock already says sold.
      expect(
        BiddingWindow.phaseOf(await car('city'), clock.now()),
        ListingPhase.sold,
      );
      expect((await bid(group.id)).statusAt(clock.now()), BidStatus.won);

      // Waiting is no longer an option; settling makes it official.
      final wait = await bidding.chooseKeepWaiting(
        bidId: group.id,
        buyerId: 'ali',
      );
      expect(leftMessage(wait), contains('24 hours have passed'));
      await bidding.settle(bidId: group.id, buyerId: 'ali');
      expect((await car('city')).status, ListingStatus.sold);
      expect((await bid(group.id)).status, BidStatus.won);
    });
  });

  group('settling and finishing', () {
    test('a bid whose cars all closed gives the deposit back', () async {
      await bidding.topUp('ali', 100000);
      final b = right(
        await bidding.createBid(buyerId: 'ali', listingIds: ['civic']),
      );
      clock.time = closesAt.add(const Duration(days: 3));

      await bidding.settle(bidId: b.id, buyerId: 'ali');

      expect((await bid(b.id)).status, BidStatus.released);
      expect(await wallet('ali'), const Wallet(balance: 100000));
      expect((await notes('ali')).single.type, ActivityType.depositReleased);
    });

    test('a finished car leaves the group, freeing its slot', () async {
      await bidding.topUp('ali', 100000);
      final b = right(
        await bidding.createBid(buyerId: 'ali', listingIds: ['civic', 'city']),
      );
      await firestore.collection('listings').doc('city').update({
        'status': ListingStatus.withdrawn.name,
      });

      await bidding.settle(bidId: b.id, buyerId: 'ali');

      final settled = await bid(b.id);
      expect(settled.listingIds, ['civic']);
      expect(settled.status, BidStatus.active);
    });

    Future<Bid> winCivic() async {
      await bidding.topUp('ali', 100000);
      final b = right(
        await bidding.createBid(buyerId: 'ali', listingIds: ['civic']),
      );
      final o = await offer('ali', 'civic', 5000000);
      await offers.acceptOffer(
        listingId: 'civic',
        offerId: o.id,
        sellerId: 'seller-civic',
      );
      return b;
    }

    test('completing the purchase uses up the held deposit', () async {
      final b = await winCivic(); // 52 lakh: a Rs 50,000 deposit.

      await bidding.completePurchase(bidId: b.id, buyerId: 'ali');

      expect((await bid(b.id)).status, BidStatus.completed);
      expect(await wallet('ali'), const Wallet(balance: 50000));
    });

    test('backing out pays the seller 70% and returns the car', () async {
      final b = await winCivic();

      await bidding.backOut(bidId: b.id, buyerId: 'ali');

      expect((await bid(b.id)).status, BidStatus.forfeited);
      expect(await wallet('ali'), const Wallet(balance: 50000));
      expect((await wallet('seller-civic')).balance, 35000); // 70% of 50k.
      final civic = await car('civic');
      expect(civic.status, ListingStatus.live);
      expect(civic.acceptedOfferId, isNull);
    });
  });

  test('renewing tells everyone who bid in the last window', () async {
    await bidding.topUp('ali', 100000);
    await bidding.createBid(buyerId: 'ali', listingIds: ['civic']);
    await offer('ali', 'civic', 3000000); // Too low to be meaningful.
    clock.time = closesAt.add(const Duration(hours: 1));

    await ListingsRepositoryImpl(
      ListingsRemoteDataSource(firestore: firestore, clock: clock),
    ).renewBidding(listingId: 'civic', sellerId: 'seller-civic');

    final aliNotes = await notes('ali');
    expect(aliNotes.map((n) => n.type), contains(ActivityType.renewed));
  });

  test('mark all read clears the unread notes', () async {
    await bidding.topUp('ali', 100000);
    await bidding.createBid(buyerId: 'ali', listingIds: ['civic']);
    await offer('ali', 'civic', 5000000);
    await offer('ali', 'civic', 5100000);

    await bidding.markAllRead('seller-civic');

    expect((await notes('seller-civic')).every((n) => n.read), isTrue);
  });
}

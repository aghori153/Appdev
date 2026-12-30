import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/core/utils/rupee_input_formatter.dart';
import 'package:bidcar/features/listings/data/datasources/listings_remote_data_source.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/offers/data/datasources/offers_remote_data_source.dart';
import 'package:bidcar/features/offers/data/repositories/offers_repository_impl.dart';
import 'package:bidcar/features/offers/domain/entities/offer.dart';
import 'package:bidcar/features/offers/domain/offer_rules.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

import '../../helpers/bidding_fakes.dart';
import '../../helpers/test_listings.dart';

void main() {
  group('OfferRules', () {
    final now = DateTime(2026, 12, 28);
    final fresh = testListing(askingPrice: 4500000);
    final bidOn = testListing(askingPrice: 4500000, highestBid: 4300000);

    test('a first offer may start at half the asking price', () {
      expect(OfferRules.minimumOffer(fresh), 2250000);
    });

    test('later offers must beat the top offer by Rs 10,000', () {
      expect(OfferRules.minimumOffer(bidOn), 4310000);
      expect(
        OfferRules.check(
          listing: bidOn,
          buyerId: 'b',
          amount: 4305000,
          now: now,
        ),
        'The top offer is Rs 43,00,000. Offer at least Rs 43,10,000.',
      );
      expect(
        OfferRules.check(
          listing: bidOn,
          buyerId: 'b',
          amount: 4310000,
          now: now,
        ),
        isNull,
      );
    });

    test("sellers can't bid on their own car", () {
      expect(
        OfferRules.check(
          listing: fresh,
          buyerId: fresh.sellerId,
          amount: 4000000,
          now: now,
        ),
        contains('your own car'),
      );
    });

    test('a sold car takes no offers', () {
      final sold = testListing(status: ListingStatus.sold);
      expect(
        OfferRules.check(
          listing: sold,
          buyerId: 'b',
          amount: 4000000,
          now: now,
        ),
        contains('sold'),
      );
    });

    test('more than double the asking price looks like a typo', () {
      expect(
        OfferRules.check(
          listing: fresh,
          buyerId: 'b',
          amount: 45000000,
          now: now,
        ),
        contains('double'),
      );
    });
  });

  group('Offer', () {
    Offer named(String name) => Offer(
      id: 'o',
      listingId: 'l',
      buyerId: 'b',
      buyerName: name,
      amount: 1,
      createdAt: DateTime(2026),
    );

    test('shortName keeps the first name and the last initial', () {
      expect(named('Ali Khan').shortName, 'Ali K.');
      expect(named('Muhammad Ali Raza').shortName, 'Muhammad R.');
      expect(named('Sara').shortName, 'Sara');
      expect(named('  ').shortName, 'A buyer');
    });
  });

  group('RupeeInputFormatter', () {
    TextEditingValue type(String text) =>
        RupeeInputFormatter().formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          ),
        );

    test('groups lakhs and crores as you type', () {
      expect(type('5200000').text, '52,00,000');
      expect(type('12500000').text, '1,25,00,000');
      expect(type('999').text, '999');
    });

    test('drops letters and leading zeros', () {
      expect(type('0052a00').text, '5,200');
      expect(type('').text, '');
    });

    test('keeps the cursor at the end when typing at the end', () {
      final value = type('5200000');
      expect(value.selection.baseOffset, value.text.length);
    });

    test('parse reads the grouped number back', () {
      expect(RupeeInputFormatter.parse('52,00,000'), 5200000);
      expect(RupeeInputFormatter.parse(''), isNull);
    });
  });

  group('OffersRepositoryImpl', () {
    late FakeFirebaseFirestore firestore;
    late OffersRepositoryImpl repository;

    setUp(() async {
      firestore = FakeFirebaseFirestore();
      repository = OffersRepositoryImpl(
        OffersRemoteDataSource(firestore: firestore),
      );
      await ListingsRemoteDataSource(firestore: firestore)
          .put(testListing(id: 'l1', askingPrice: 4500000));
    });

    Future<Map<String, dynamic>> listingDoc() async =>
        (await firestore.collection('listings').doc('l1').get()).data()!;

    // Each buyer bids on the car alone (a single bid with its deposit).
    Future<Either<Failure, Offer>> offer(String buyer, int amount) async {
      await seedBid(firestore, buyerId: buyer, listingIds: ['l1']);
      return repository.placeOffer(
        listingId: 'l1',
        buyerId: buyer,
        buyerName: 'Buyer $buyer',
        amount: amount,
      );
    }

    test('an offer is saved and becomes the top offer', () async {
      final result = await offer('b1', 4200000);

      expect(result.getRight().toNullable()!.amount, 4200000);
      final doc = await listingDoc();
      expect(doc['highestBid'], 4200000);
      expect(doc['topBidderId'], 'b1');
      expect(doc['offerCount'], 1);
      final offers = await repository.watchOffers('l1').first;
      expect(offers.getRight().toNullable()!.single.buyerId, 'b1');
    });

    test('a lower offer is refused and changes nothing', () async {
      await offer('b1', 4200000);
      final result = await offer('b2', 4205000);

      expect(result.getLeft().toNullable(), isA<ValidationFailure>());
      expect((await listingDoc())['topBidderId'], 'b1');
      expect((await listingDoc())['offerCount'], 1);
    });

    test('offers come back highest first', () async {
      await offer('b1', 4200000);
      await offer('b2', 4300000);
      await offer('b1', 4400000);

      final offers = (await repository.watchOffers('l1').first)
          .getRight()
          .toNullable()!;
      expect(offers.map((o) => o.amount), [4400000, 4300000, 4200000]);
      expect((await listingDoc())['offerCount'], 3);
    });

    group('when the rules refuse a write', () {
      // Firestore answers "permission denied" at commit, after [before]
      // has happened on the server.
      Future<Either<Failure, Offer>> refusedAfter(
        Future<void> Function(FirebaseFirestore db) before,
      ) async {
        final db = _RefusingFirestore(before);
        await ListingsRemoteDataSource(firestore: db)
            .put(testListing(id: 'l1', askingPrice: 4500000));
        await seedBid(db, buyerId: 'b2', listingIds: ['l1']);
        return OffersRepositoryImpl(OffersRemoteDataSource(firestore: db))
            .placeOffer(
              listingId: 'l1',
              buyerId: 'b2',
              buyerName: 'B',
              amount: 4200000,
            );
      }

      test('a lost race says what the top offer is now', () async {
        final result = await refusedAfter(
          (db) => db.collection('listings').doc('l1').update({
            'highestBid': 4200000,
            'topBidderId': 'b1',
          }),
        );
        final failure = result.getLeft().toNullable();
        expect(failure, isA<ValidationFailure>());
        expect(failure!.message, contains('The top offer is Rs 42,00,000'));
      });

      test('a real permission problem still says so', () async {
        final result = await refusedAfter((_) async {});
        expect(result.getLeft().toNullable(), isA<PermissionFailure>());
      });
    });

    test('an offer needs a bid on the car first', () async {
      final result = await repository.placeOffer(
        listingId: 'l1',
        buyerId: 'no-bid',
        buyerName: 'B',
        amount: 4000000,
      );
      expect(result.getLeft().toNullable()?.message, contains('how to bid'));
    });

    test('an offer on a missing listing is refused', () async {
      await seedBid(firestore, buyerId: 'b1', listingIds: ['nope']);
      final result = await repository.placeOffer(
        listingId: 'nope',
        buyerId: 'b1',
        buyerName: 'B',
        amount: 4000000,
      );
      expect(result.getLeft().toNullable()?.message, contains('no longer'));
    });

    group('acceptOffer', () {
      late String first;
      late String second;

      setUp(() async {
        first = (await offer('b1', 4200000)).getRight().toNullable()!.id;
        second = (await offer('b2', 4300000)).getRight().toNullable()!.id;
      });

      test('sells the car and declines the other offers', () async {
        final result = await repository.acceptOffer(
          listingId: 'l1',
          offerId: first, // Not the highest: the seller may choose.
          sellerId: 'seller-l1',
        );

        expect(result.isRight(), isTrue);
        final doc = await listingDoc();
        expect(doc['status'], 'sold');
        expect(doc['acceptedOfferId'], first);
        final offers = (await repository.watchOffers('l1').first)
            .getRight()
            .toNullable()!;
        final byId = {for (final o in offers) o.id: o.status};
        expect(byId[first], OfferStatus.accepted);
        expect(byId[second], OfferStatus.declined);
      });

      test('only the seller can accept', () async {
        final result = await repository.acceptOffer(
          listingId: 'l1',
          offerId: first,
          sellerId: 'b2',
        );
        expect(
          result.getLeft().toNullable()?.message,
          contains('Only the seller'),
        );
        expect((await listingDoc())['status'], 'live');
      });

      test('a sold car takes no more offers or acceptances', () async {
        await repository.acceptOffer(
          listingId: 'l1',
          offerId: second,
          sellerId: 'seller-l1',
        );

        final late = await offer('b3', 5000000);
        final again = await repository.acceptOffer(
          listingId: 'l1',
          offerId: first,
          sellerId: 'seller-l1',
        );

        expect(late.getLeft().toNullable()?.message, contains('sold'));
        expect(again.getLeft().toNullable()?.message, contains('sold'));
      });
    });
  });
}

class _RefusingFirestore extends FakeFirebaseFirestore {
  _RefusingFirestore(this._before);

  final Future<void> Function(FirebaseFirestore db) _before;

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    await _before(this);
    throw FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
    );
  }
}

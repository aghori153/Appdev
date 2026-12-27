import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/features/listings/data/datasources/listings_remote_data_source.dart';
import 'package:bidcar/features/listings/data/models/listing_model.dart';
import 'package:bidcar/features/listings/data/repositories/listings_repository_impl.dart';
import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/test_listings.dart';

class MockListingsRemote extends Mock implements ListingsRemoteDataSource {}

void main() {
  late FakeFirebaseFirestore firestore;
  late ListingsRemoteDataSource remote;
  late ListingsRepositoryImpl repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    remote = ListingsRemoteDataSource(firestore: firestore);
    repository = ListingsRepositoryImpl(remote);
  });

  List<Listing> rightList(Either<Failure, List<Listing>> e) =>
      e.getRight().toNullable()!;

  group('ListingModel', () {
    test('round-trips every field through a Firestore map', () {
      final listing = testListing(
        highestBid: 4600000,
        offerCount: 3,
        hotspots: const [
          DamageHotspot(
            id: 'seat',
            view: SpinView.interior,
            frame: 4,
            x: 0.25,
            y: 0.75,
            title: 'Worn seat',
            note: 'Bolster worn',
            severity: DamageSeverity.minor,
            closeUpUrl: 'seat.jpg',
          ),
        ],
        interiorPhotos: const [
          ListingPhoto(
            url: 'dash.jpg',
            label: 'Dashboard',
            section: PhotoSection.interior,
          ),
        ],
      );

      final back = ListingModel.fromMap(
        listing.id,
        ListingModel.toMap(listing),
      );

      expect(back, listing);
    });

    test('tolerates missing fields from a half-written document', () {
      final listing = ListingModel.fromMap('x', {'make': 'Honda'});
      expect(listing.make, 'Honda');
      expect(listing.exteriorFrames, isEmpty);
      expect(listing.hotspots, isEmpty);
      expect(listing.status, ListingStatus.live);
    });
  });

  group('watchLiveListings', () {
    test('returns live listings and leaves out sold ones', () async {
      await remote.put(testListing(id: 'live'));
      await remote.put(testListing(id: 'sold', status: ListingStatus.sold));

      final first = await repository.watchLiveListings().first;

      expect(rightList(first).map((l) => l.id), ['live']);
    });

    test('emits again when a price changes on the server', () async {
      await remote.put(testListing(id: 'civic', askingPrice: 4500000));
      final prices = repository.watchLiveListings().map(
        (e) => rightList(e).single.askingPrice,
      );

      final expectation = expectLater(prices, emitsInOrder([4500000, 4200000]));
      await Future<void>.delayed(Duration.zero);
      await firestore.collection('listings').doc('civic').update({
        'askingPrice': 4200000,
      });
      await expectation;
    });

    test('turns a Firestore error into a Failure value', () async {
      final failing = MockListingsRemote();
      when(failing.watchLiveListings).thenAnswer(
        (_) => Stream.error(
          FirebaseException(plugin: 'firestore', code: 'unavailable'),
        ),
      );

      final result = await ListingsRepositoryImpl(failing)
          .watchLiveListings()
          .first;

      expect(result.getLeft().toNullable(), isA<NetworkFailure>());
    });
  });

  group('watchListing', () {
    test('emits the listing, then null when it is deleted', () async {
      await remote.put(testListing(id: 'civic'));
      final ids = repository
          .watchListing('civic')
          .map((e) => e.getRight().toNullable()?.id);

      final expectation = expectLater(ids, emitsInOrder(['civic', null]));
      await Future<void>.delayed(Duration.zero);
      await firestore.collection('listings').doc('civic').delete();
      await expectation;
    });
  });

  group('favourites', () {
    test('saving and unsaving updates the favourite ids', () async {
      final ids = repository.watchFavouriteIds('u1');
      final expectation = expectLater(
        ids,
        emitsInOrder([
          <String>{},
          {'civic'},
          <String>{},
        ]),
      );

      await Future<void>.delayed(Duration.zero);
      await repository.setFavourite(uid: 'u1', listingId: 'civic', saved: true);
      await repository.setFavourite(
        uid: 'u1',
        listingId: 'civic',
        saved: false,
      );
      await expectation;
    });

    test('favourites are stored per user', () async {
      await repository.setFavourite(uid: 'u1', listingId: 'civic', saved: true);

      expect(await repository.watchFavouriteIds('u2').first, isEmpty);
      final doc = await firestore
          .collection('users')
          .doc('u1')
          .collection('favourites')
          .doc('civic')
          .get();
      expect(doc.exists, isTrue);
    });
  });
}

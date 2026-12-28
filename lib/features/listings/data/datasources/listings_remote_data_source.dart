import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/clock.dart';
import '../../../bidding/data/models/bidding_models.dart';
import '../../../bidding/domain/entities/bidding.dart';
import '../../domain/bidding_window.dart';
import '../../domain/entities/listing.dart';
import '../models/listing_model.dart';

/// A rule stopped a seller action (not your car, still open...). Safe to
/// show.
class ListingRuleException implements Exception {
  const ListingRuleException(this.message);

  final String message;

  @override
  String toString() => 'ListingRuleException: $message';
}

/// Reads listings and favourites from Firestore. Throws Firebase exceptions
/// as-is; the repository turns them into Failures.
class ListingsRemoteDataSource {
  /// Called as `ListingsRemoteDataSource(firestore: ...)`.
  ListingsRemoteDataSource({
    required this._firestore,
    this._clock = const Clock(),
  });

  final FirebaseFirestore _firestore;
  final Clock _clock;

  CollectionReference<Map<String, dynamic>> get _listings =>
      _firestore.collection('listings');

  CollectionReference<Map<String, dynamic>> _favourites(String uid) =>
      _firestore.collection('users').doc(uid).collection('favourites');

  /// Live listings. Sorting is done in Dart (ListingSearch), so Firestore
  /// needs no composite index for "status == live, ordered by date".
  Stream<List<Listing>> watchLiveListings() {
    return _listings
        .where('status', isEqualTo: ListingStatus.live.name)
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              ListingModel.fromMap(doc.id, doc.data()),
          ],
        );
  }

  Stream<Listing?> watchListing(String id) {
    return _listings.doc(id).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? null : ListingModel.fromMap(doc.id, data);
    });
  }

  /// A favourite is an empty marker document `users/{uid}/favourites/{id}`.
  Stream<Set<String>> watchFavouriteIds(String uid) {
    return _favourites(uid)
        .snapshots()
        .map((snapshot) => {for (final doc in snapshot.docs) doc.id});
  }

  Future<void> setFavourite(String uid, String listingId, bool saved) {
    final doc = _favourites(uid).doc(listingId);
    return saved
        ? doc.set({'savedAt': FieldValue.serverTimestamp()})
        : doc.delete();
  }

  /// Writes [listing] with its own id, replacing any existing document.
  Future<void> put(Listing listing) =>
      _listings.doc(listing.id).set(ListingModel.toMap(listing));

  /// Opens a new 7-day window. The top offer starts again from nothing:
  /// offers from the old window carry its number, so they read as expired
  /// without being touched. Lowering the price remembers the old one for
  /// the "Price lowered" badge.
  Future<Listing> renewBidding({
    required String listingId,
    required String sellerId,
    int? newAskingPrice,
  }) async {
    final renewed = await _renew(listingId, sellerId, newAskingPrice);
    await _tellEarlierBidders(renewed);
    return renewed;
  }

  /// Earlier bidders hear the car is back, in one batch. Best effort: the
  /// renewal already happened, so a failed note doesn't undo it.
  Future<void> _tellEarlierBidders(Listing renewed) async {
    try {
      final offers = await _listings
          .doc(renewed.id)
          .collection('offers')
          .where('window', isEqualTo: renewed.windowNumber - 1)
          .get();
      final buyers = {
        for (final doc in offers.docs) doc.data()['buyerId'] as String? ?? '',
      }..remove('');
      if (buyers.isEmpty) return;
      final batch = _firestore.batch();
      for (final uid in buyers) {
        final (ref, data) = ActivityModel.note(
          _firestore,
          uid: uid,
          type: ActivityType.renewed,
          title: 'The ${renewed.title} is back',
          body: renewed.priceLowered
              ? 'Bidding is open again at a lower price.'
              : 'Bidding is open again for 7 days.',
          listingId: renewed.id,
        );
        batch.set(ref, data);
      }
      await batch.commit();
    } catch (_) {}
  }

  Future<Listing> _renew(
    String listingId,
    String sellerId,
    int? newAskingPrice,
  ) {
    final ref = _listings.doc(listingId);
    return _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      final data = snapshot.data();
      if (data == null) {
        throw const ListingRuleException('This car is no longer listed.');
      }
      final listing = ListingModel.fromMap(snapshot.id, data);
      final now = _clock.now();
      if (listing.sellerId != sellerId) {
        throw const ListingRuleException('Only the seller can renew bidding.');
      }
      if (!BiddingWindow.canRenew(listing, now)) {
        throw ListingRuleException(switch (BiddingWindow.phaseOf(
          listing,
          now,
        )) {
          ListingPhase.open => 'Bidding is still open.',
          ListingPhase.needsReinspection =>
            'All free renewals are used. Request a re-inspection.',
          _ => 'This car can no longer be renewed.',
        });
      }
      final price = newAskingPrice ?? listing.askingPrice;
      if (price > listing.askingPrice) {
        throw const ListingRuleException(
          'You can keep or lower the price when renewing, not raise it.',
        );
      }
      if (price < 100000) {
        throw const ListingRuleException('Enter the full price in rupees.');
      }
      final lowered = price < listing.askingPrice;
      final endsAt = now.add(BiddingWindow.length);
      tx.update(ref, {
        'windowNumber': listing.windowNumber + 1,
        'windowEndsAt': Timestamp.fromDate(endsAt),
        'highestBid': null,
        'topBidderId': null,
        'topOfferId': null,
        'offerCount': 0,
        if (lowered) ...{
          'askingPrice': price,
          'previousAskingPrice': listing.askingPrice,
        },
      });
      return ListingModel.fromMap(listingId, {
        ...data,
        'windowNumber': listing.windowNumber + 1,
        'windowEndsAt': Timestamp.fromDate(endsAt),
        'highestBid': null,
        'topBidderId': null,
        'topOfferId': null,
        'offerCount': 0,
        if (lowered) ...{
          'askingPrice': price,
          'previousAskingPrice': listing.askingPrice,
        },
      });
    });
  }
}

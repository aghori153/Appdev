import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/clock.dart';
import '../../../listings/data/models/listing_model.dart';
import '../../../listings/domain/bidding_window.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../domain/entities/offer.dart';
import '../../domain/offer_rules.dart';

/// A rule stopped the offer (outbid, sold, own car). Safe to show.
class OfferRuleException implements Exception {
  const OfferRuleException(this.message);

  final String message;

  @override
  String toString() => 'OfferRuleException: $message';
}

/// Offers in Firestore. Each offer is `listings/{id}/offers/{offerId}`;
/// the listing keeps a copy of the top offer (`highestBid`, `topBidderId`,
/// `offerCount`) so search cards don't have to read every offer.
class OffersRemoteDataSource {
  OffersRemoteDataSource({
    required this._firestore,
    this._clock = const Clock(),
  });

  final FirebaseFirestore _firestore;

  /// The phone's clock. In M10 the security rules check the same deadlines
  /// against the server's clock, which a user can't change.
  final Clock _clock;

  DocumentReference<Map<String, dynamic>> _listing(String id) =>
      _firestore.collection('listings').doc(id);

  CollectionReference<Map<String, dynamic>> _offers(String listingId) =>
      _listing(listingId).collection('offers');

  /// Reads the listing, checks the rules against what is on the server
  /// right now, then writes the offer and the new top offer together.
  ///
  /// If another buyer's offer lands between our read and our write,
  /// Firestore discards our write and runs this function again. The second
  /// run sees their offer, so a bid that no longer beats it is refused
  /// instead of quietly overwriting a higher one.
  Future<Offer> placeOffer({
    required String listingId,
    required String buyerId,
    required String buyerName,
    required int amount,
  }) {
    final listingRef = _listing(listingId);
    final offerRef = _offers(listingId).doc();
    return _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(listingRef);
      final data = snapshot.data();
      if (data == null) {
        throw const OfferRuleException('This car is no longer listed.');
      }
      final listing = ListingModel.fromMap(snapshot.id, data);
      final problem = OfferRules.check(
        listing: listing,
        buyerId: buyerId,
        amount: amount,
        now: _clock.now(),
      );
      if (problem != null) throw OfferRuleException(problem);

      tx
        ..set(offerRef, {
          'buyerId': buyerId,
          'buyerName': buyerName,
          'amount': amount,
          'status': OfferStatus.pending.name,
          'createdAt': FieldValue.serverTimestamp(),
          'window': listing.windowNumber,
        })
        ..update(listingRef, {
          'highestBid': amount,
          'topBidderId': buyerId,
          'offerCount': listing.offerCount + 1,
        });

      // Only data is returned. Anything shown to the user happens after the
      // transaction finishes, because this function may run more than once.
      return Offer(
        id: offerRef.id,
        listingId: listingId,
        buyerId: buyerId,
        buyerName: buyerName,
        amount: amount,
        createdAt: _clock.now(),
        window: listing.windowNumber,
      );
    });
  }

  Stream<List<Offer>> watchOffers(String listingId) {
    return _offers(listingId).snapshots().map(
      (snapshot) =>
          [
            for (final doc in snapshot.docs)
              _offer(listingId, doc.id, doc.data()),
          ]..sort((a, b) {
            final byAmount = b.amount.compareTo(a.amount);
            return byAmount != 0
                ? byAmount
                : a.createdAt.compareTo(b.createdAt);
          }),
    );
  }

  /// Sells the car to [offerId].
  ///
  /// A transaction can read documents by id but can't run a query, so the
  /// other pending offers are found first and then declined inside the
  /// transaction. An offer that sneaks in after that lookup can't win
  /// anyway: placing an offer re-reads the listing, sees it's sold and
  /// fails.
  Future<void> acceptOffer({
    required String listingId,
    required String offerId,
    required String sellerId,
  }) async {
    final others = await _offers(listingId)
        .where('status', isEqualTo: OfferStatus.pending.name)
        .get();
    final listingRef = _listing(listingId);
    final offerRef = _offers(listingId).doc(offerId);

    await _firestore.runTransaction((tx) async {
      // Every read comes before any write: Firestore requires it.
      final listingSnap = await tx.get(listingRef);
      final offerSnap = await tx.get(offerRef);
      final data = listingSnap.data();
      final offerData = offerSnap.data();
      if (data == null) {
        throw const OfferRuleException('This car is no longer listed.');
      }
      final listing = ListingModel.fromMap(listingSnap.id, data);
      if (listing.sellerId != sellerId) {
        throw const OfferRuleException('Only the seller can accept an offer.');
      }
      if (!BiddingWindow.canAccept(listing, _clock.now())) {
        throw OfferRuleException(switch (BiddingWindow.phaseOf(
          listing,
          _clock.now(),
        )) {
          ListingPhase.sold => 'This car has already been sold.',
          _ =>
            'The 48 hours to accept an offer have passed. Renew '
                'bidding to take new offers.',
        });
      }
      if (offerData == null) {
        throw const OfferRuleException('That offer no longer exists.');
      }
      final offer = _offer(listingId, offerSnap.id, offerData);
      if (offer.window != listing.windowNumber) {
        throw const OfferRuleException(
          'That offer expired when bidding was renewed.',
        );
      }

      tx
        ..update(listingRef, {
          'status': ListingStatus.sold.name,
          'acceptedOfferId': offerId,
          'soldAt': FieldValue.serverTimestamp(),
        })
        ..update(offerRef, {'status': OfferStatus.accepted.name});
      for (final doc in others.docs) {
        if (doc.id != offer.id) {
          tx.update(doc.reference, {'status': OfferStatus.declined.name});
        }
      }
    });
  }

  /// Writes a ready-made offer (demo data), replacing any with its id.
  Future<void> putOffer(Offer offer) {
    return _offers(offer.listingId).doc(offer.id).set({
      'buyerId': offer.buyerId,
      'buyerName': offer.buyerName,
      'amount': offer.amount,
      'status': offer.status.name,
      'createdAt': Timestamp.fromDate(offer.createdAt),
      'window': offer.window,
    });
  }

  static Offer _offer(String listingId, String id, Map<String, dynamic> map) {
    return Offer(
      id: id,
      listingId: listingId,
      buyerId: map['buyerId'] as String? ?? '',
      buyerName: map['buyerName'] as String? ?? '',
      amount: (map['amount'] as num?)?.toInt() ?? 0,
      status: OfferStatus.fromName(map['status'] as String?),
      window: (map['window'] as num?)?.toInt() ?? 1,
      createdAt: switch (map['createdAt']) {
        final Timestamp t => t.toDate(),
        _ => DateTime.now(), // Server time not set yet (local echo).
      },
    );
  }
}

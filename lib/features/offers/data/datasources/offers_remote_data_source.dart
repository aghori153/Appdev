import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/clock.dart';
import '../../../../core/utils/formatters.dart';
import '../../../bidding/data/models/bidding_models.dart';
import '../../../bidding/domain/bid_rules.dart';
import '../../../bidding/domain/entities/bidding.dart';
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

  /// The phone's clock. The security rules check the same deadlines
  /// against the server's clock, which a user can't change.
  final Clock _clock;

  DocumentReference<Map<String, dynamic>> _listing(String id) =>
      _firestore.collection('listings').doc(id);

  CollectionReference<Map<String, dynamic>> _offers(String listingId) =>
      _listing(listingId).collection('offers');

  DocumentReference<Map<String, dynamic>> _bid(String id) =>
      _firestore.collection('bids').doc(id);

  /// The buyer's active bid (single or group) that holds [listingId].
  Future<String?> _activeBidFor(String buyerId, String listingId) async {
    final bids = await _firestore
        .collection('bids')
        .where('buyerId', isEqualTo: buyerId)
        .where('status', isEqualTo: BidStatus.active.name)
        .get();
    for (final doc in bids.docs) {
      if (BidModel.fromMap(doc.id, doc.data()).contains(listingId)) {
        return doc.id;
      }
    }
    return null;
  }

  /// Reads the listing and the buyer's bid, checks the rules against what
  /// is on the server right now, then writes the offer, the new top offer
  /// and the Activity notes together.
  ///
  /// If another buyer's offer lands between our read and our write, ours is
  /// never saved. Either Firestore runs this function again with their offer
  /// in view and the check refuses it, or the security rules refuse the late
  /// write first (see [_explainRefusal]). The outbid note is part of the
  /// same write, so it goes to whoever was really on top.
  Future<Offer> placeOffer({
    required String listingId,
    required String buyerId,
    required String buyerName,
    required int amount,
  }) async {
    final bidId = await _activeBidFor(buyerId, listingId);
    if (bidId == null) {
      throw const OfferRuleException(
        'Choose how to bid on this car first: on its own or in a group.',
      );
    }
    final listingRef = _listing(listingId);
    final offerRef = _offers(listingId).doc();
    final placed = _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(listingRef);
      final bidSnap = await tx.get(_bid(bidId));
      final data = snapshot.data();
      final bidData = bidSnap.data();
      if (data == null) {
        throw const OfferRuleException('This car is no longer listed.');
      }
      if (bidData == null ||
          BidModel.fromMap(bidId, bidData).status != BidStatus.active) {
        throw const OfferRuleException('Your bid on this car has ended.');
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
          'bidId': bidId,
        })
        ..update(listingRef, {
          'highestBid': amount,
          'topBidderId': buyerId,
          'offerCount': listing.offerCount + 1,
          // Lets the security rules check the top offer really exists.
          'topOfferId': offerRef.id,
        });
      _note(
        tx,
        uid: listing.sellerId,
        type: ActivityType.newOffer,
        title: 'New offer: ${Formatters.pkr(amount)}',
        body: 'On your ${listing.title}.',
        listingId: listingId,
      );
      final previous = listing.topBidderId;
      if (previous != null && previous != buyerId) {
        _note(
          tx,
          uid: previous,
          type: ActivityType.outbid,
          title: "You've been outbid",
          body:
              'The ${listing.title} now has a top offer of '
              '${Formatters.pkr(amount)}.',
          listingId: listingId,
        );
      }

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
        bidId: bidId,
      );
    });
    try {
      return await placed;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        await _explainRefusal(listingId, buyerId, amount);
      }
      rethrow;
    }
  }

  /// Two buyers can send at the same moment. The rules refuse the later one
  /// because it no longer beats the top offer, but all Firestore reports is
  /// "permission denied". This reads the listing again and says what really
  /// happened, if the offer rules explain it.
  Future<void> _explainRefusal(
    String listingId,
    String buyerId,
    int amount,
  ) async {
    final latest = await _listing(listingId).get();
    final data = latest.data();
    if (data == null) return;
    final problem = OfferRules.check(
      listing: ListingModel.fromMap(latest.id, data),
      buyerId: buyerId,
      amount: amount,
      now: _clock.now(),
    );
    if (problem != null) throw OfferRuleException(problem);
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

  /// The seller takes [offerId].
  ///
  /// - The buyer's single bid, or their group's top remaining car: sold.
  ///   The buyer's offers on their other cars are withdrawn afterwards.
  /// - A car lower in the buyer's group while a higher one is still open:
  ///   reserved for 24 hours while the buyer chooses.
  ///
  /// A transaction can read documents by id but can't run a query, so the
  /// other pending offers are found first and then declined inside it. An
  /// offer that sneaks in after that lookup can't win anyway: placing an
  /// offer re-reads the listing, sees it's no longer open and fails.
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
    final now = _clock.now();

    final wonBid = await _firestore.runTransaction<Bid?>((tx) async {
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
      if (!BiddingWindow.canAccept(listing, now)) {
        throw OfferRuleException(switch (BiddingWindow.phaseOf(listing, now)) {
          ListingPhase.sold => 'This car has already been sold.',
          ListingPhase.reserved =>
            'This car is held while a buyer decides. Try again later.',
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
      if (offer.status != OfferStatus.pending) {
        throw const OfferRuleException('That offer was taken back.');
      }

      Bid? bid;
      final higherStillOpen = <String>[];
      if (offer.bidId != null) {
        final bidSnap = await tx.get(_bid(offer.bidId!));
        final bidData = bidSnap.data();
        if (bidData != null) {
          bid = BidModel.fromMap(bidSnap.id, bidData);
          if (bid.status != BidStatus.active) {
            throw const OfferRuleException(
              'This buyer has already bought another car.',
            );
          }
          // Cars the buyer wants more, still open to them.
          for (final id in bid.listingIds.take(bid.priorityOf(listingId) - 1)) {
            final snap = await tx.get(_listing(id));
            final higher = snap.data();
            if (higher == null) continue;
            final phase = BiddingWindow.phaseOf(
              ListingModel.fromMap(id, higher),
              now,
            );
            if (phase == ListingPhase.open || phase == ListingPhase.deciding) {
              higherStillOpen.add(id);
            }
          }
        }
      }

      if (bid != null && higherStillOpen.isNotEmpty) {
        // One held car at a time: the buyer answers that first.
        if (bid.pendingChoice != null) {
          throw const OfferRuleException(
            'This buyer is choosing between cars right now. Try again '
            'in a day.',
          );
        }
        final deadline = now.add(BidRules.choiceTime);
        tx
          ..update(listingRef, {
            'acceptedOfferId': offerId,
            'reservedFor': offer.buyerId,
            'reservedUntil': Timestamp.fromDate(deadline),
          })
          ..update(_bid(bid.id), {
            'pendingChoice': BidModel.choiceToMap(
              PendingChoice(
                listingId: listingId,
                offerId: offerId,
                deadline: deadline,
              ),
            ),
          });
        _note(
          tx,
          uid: offer.buyerId,
          type: ActivityType.chooseCar,
          title: 'The ${listing.title} is yours if you want it',
          body:
              'The seller accepted ${Formatters.pkr(offer.amount)}. Take it, '
              'or keep waiting for a car higher in your group. You have 24 '
              'hours; after that it is yours.',
          listingId: listingId,
        );
        return null;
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
      if (bid != null) {
        tx.update(_bid(bid.id), {
          'status': BidStatus.won.name,
          'wonListingId': listingId,
          'pendingChoice': null,
        });
      }
      _note(
        tx,
        uid: offer.buyerId,
        type: ActivityType.won,
        title: 'You won the ${listing.title}',
        body:
            'The seller accepted ${Formatters.pkr(offer.amount)}. BidCar will '
            'put you in touch to arrange payment and handover.',
        listingId: listingId,
      );
      return bid;
    });

    // The buyer has their car: their offers on the rest of the group go.
    if (wonBid != null) {
      for (final id in wonBid.listingIds) {
        if (id != listingId) await withdrawBuyerOffers(id, wonBid.buyerId);
      }
    }
  }

  /// Takes back [buyerId]'s offers on [listingId]. If they held the top
  /// offer, the next-highest current offer becomes the top one, so the
  /// seller can still accept it.
  Future<void> withdrawBuyerOffers(String listingId, String buyerId) async {
    final listingRef = _listing(listingId);
    final all = await _offers(listingId).get();
    final mine = [
      for (final doc in all.docs)
        if (doc.data()['buyerId'] == buyerId &&
            doc.data()['status'] != OfferStatus.withdrawn.name)
          doc.reference,
    ];
    final rivals = [
      for (final doc in all.docs)
        if (doc.data()['buyerId'] != buyerId)
          _offer(listingId, doc.id, doc.data()),
    ]..sort((a, b) => b.amount.compareTo(a.amount));

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(listingRef);
      final data = snap.data();
      if (data == null) return;
      final listing = ListingModel.fromMap(listingId, data);
      Offer? next;
      for (final rival in rivals) {
        if (rival.window != listing.windowNumber) continue;
        // Re-read inside the transaction: it must still be standing.
        final fresh = await tx.get(_offers(listingId).doc(rival.id));
        final freshData = fresh.data();
        if (freshData != null &&
            freshData['status'] == OfferStatus.pending.name) {
          next = rival;
          break;
        }
      }
      for (final ref in mine) {
        tx.update(ref, {'status': OfferStatus.withdrawn.name});
      }
      if (listing.topBidderId == buyerId) {
        tx.update(listingRef, {
          'highestBid': next?.amount,
          'topBidderId': next?.buyerId,
          'topOfferId': next?.id,
        });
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
      'bidId': offer.bidId,
    });
  }

  void _note(
    Transaction tx, {
    required String uid,
    required ActivityType type,
    required String title,
    required String body,
    String? listingId,
  }) {
    final (ref, data) = ActivityModel.note(
      _firestore,
      uid: uid,
      type: type,
      title: title,
      body: body,
      listingId: listingId,
    );
    tx.set(ref, data);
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
      bidId: map['bidId'] as String?,
      createdAt: switch (map['createdAt']) {
        final Timestamp t => t.toDate(),
        _ => DateTime.now(), // Server time not set yet (local echo).
      },
    );
  }
}

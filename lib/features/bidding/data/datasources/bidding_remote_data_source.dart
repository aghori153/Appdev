import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/clock.dart';
import '../../../../core/utils/formatters.dart';
import '../../../listings/data/models/listing_model.dart';
import '../../../listings/domain/bidding_window.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../../offers/data/datasources/offers_remote_data_source.dart';
import '../../../offers/domain/entities/offer.dart';
import '../../domain/bid_rules.dart';
import '../../domain/entities/bidding.dart';
import '../models/bidding_models.dart';

/// A rule stopped a bidding action (not enough in the wallet, car already
/// in a bid...). Safe to show.
class BidRuleException implements Exception {
  const BidRuleException(this.message);

  final String message;

  @override
  String toString() => 'BidRuleException: $message';
}

/// Wallets, bids and Activity in Firestore.
///
/// Money only moves inside transactions: the wallet is read, checked and
/// written as one step, so two deposits held at the same moment can't both
/// spend the same rupees. Each wallet write names the bid it's for (`ref`),
/// so the security rules can check the amount against that bid.
class BiddingRemoteDataSource {
  BiddingRemoteDataSource({
    required this._firestore,
    required this._offers,
    this._clock = const Clock(),
  });

  final FirebaseFirestore _firestore;
  final OffersRemoteDataSource _offers;
  final Clock _clock;

  DocumentReference<Map<String, dynamic>> _wallet(String uid) =>
      _firestore.collection('wallets').doc(uid);

  CollectionReference<Map<String, dynamic>> get _bids =>
      _firestore.collection('bids');

  DocumentReference<Map<String, dynamic>> _listing(String id) =>
      _firestore.collection('listings').doc(id);

  CollectionReference<Map<String, dynamic>> _activity(String uid) =>
      _firestore.collection('users').doc(uid).collection('activity');

  // Wallet

  Stream<Wallet> watchWallet(String uid) =>
      _wallet(uid).snapshots().map((s) => WalletModel.fromMap(s.data()));

  /// Demo money: real payments are future work.
  Future<void> topUp(String uid, int amount) {
    return _firestore.runTransaction((tx) async {
      final wallet = WalletModel.fromMap((await tx.get(_wallet(uid))).data());
      tx.set(_wallet(uid), {
        'balance': wallet.balance + amount,
        'held': wallet.held,
        'ref': null,
      });
    });
  }

  // Bids

  Stream<List<Bid>> watchBids(String uid) {
    return _bids
        .where('buyerId', isEqualTo: uid)
        .snapshots()
        .map(
          (s) =>
              [for (final d in s.docs) BidModel.fromMap(d.id, d.data())]
                ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
        );
  }

  Future<List<Bid>> _activeBids(String uid) async {
    final snap = await _bids
        .where('buyerId', isEqualTo: uid)
        .where('status', isEqualTo: BidStatus.active.name)
        .get();
    return [for (final d in snap.docs) BidModel.fromMap(d.id, d.data())];
  }

  /// One car makes a single bid; two or three make a group, highest
  /// priority first. Holds the deposit from the wallet.
  Future<Bid> createBid({
    required String buyerId,
    required List<String> listingIds,
  }) async {
    if (listingIds.isEmpty || listingIds.length > BidRules.maxGroupCars) {
      throw const BidRuleException('Choose one car, or a group of 2 or 3.');
    }
    final active = await _activeBids(buyerId);
    final isGroup = listingIds.length >= BidRules.minGroupCars;
    if (isGroup && active.any((b) => b.isGroup)) {
      throw const BidRuleException(
        'You already have a group. Add the car to it, or bid on it alone.',
      );
    }
    final ref = _bids.doc();
    final now = _clock.now();

    return _firestore.runTransaction((tx) async {
      final cars = <Listing>[];
      for (final id in listingIds) {
        final snap = await tx.get(_listing(id));
        final data = snap.data();
        if (data == null) {
          throw const BidRuleException(
            'One of these cars is no longer listed.',
          );
        }
        final car = ListingModel.fromMap(id, data);
        final problem = BidRules.checkCar(
          car: car,
          buyerId: buyerId,
          activeBids: active,
          now: now,
        );
        if (problem != null) throw BidRuleException(problem);
        cars.add(car);
      }
      final wallet = WalletModel.fromMap(
        (await tx.get(_wallet(buyerId))).data(),
      );
      final deposit = BidRules.depositForCars(cars);
      if (wallet.balance < deposit) {
        throw BidRuleException(
          'The deposit is ${Formatters.pkr(deposit)} and your wallet has '
          '${Formatters.pkr(wallet.balance)}. Top up first.',
        );
      }
      final bid = Bid(
        id: ref.id,
        buyerId: buyerId,
        type: isGroup ? BidType.group : BidType.single,
        listingIds: listingIds,
        deposit: deposit,
        createdAt: now,
      );
      tx
        ..set(_wallet(buyerId), {
          'balance': wallet.balance - deposit,
          'held': wallet.held + deposit,
          'ref': ref.id,
        })
        ..set(ref, BidModel.toMap(bid));
      return bid;
    });
  }

  /// Adds a car to the buyer's group. If it's dearer than the others, the
  /// deposit goes up to its band and only the difference is held.
  Future<Bid> addToGroup({
    required String bidId,
    required String buyerId,
    required String listingId,
  }) async {
    final active = await _activeBids(buyerId);
    final now = _clock.now();
    return _firestore.runTransaction((tx) async {
      final bidSnap = await tx.get(_bids.doc(bidId));
      final carSnap = await tx.get(_listing(listingId));
      final walletSnap = await tx.get(_wallet(buyerId));
      final bidData = bidSnap.data();
      final carData = carSnap.data();
      if (bidData == null || carData == null) {
        throw const BidRuleException('That group or car no longer exists.');
      }
      final bid = BidModel.fromMap(bidId, bidData);
      if (bid.buyerId != buyerId ||
          !bid.isGroup ||
          bid.status != BidStatus.active) {
        throw const BidRuleException('That group is no longer open.');
      }
      if (bid.listingIds.length >= BidRules.maxGroupCars) {
        throw const BidRuleException('A group holds 3 cars at most.');
      }
      final car = ListingModel.fromMap(listingId, carData);
      final problem = BidRules.checkCar(
        car: car,
        buyerId: buyerId,
        activeBids: active,
        now: now,
      );
      if (problem != null) throw BidRuleException(problem);
      final wallet = WalletModel.fromMap(walletSnap.data());
      final deposit = [
        bid.deposit,
        BidRules.depositFor(car.askingPrice),
      ].reduce((a, b) => a > b ? a : b);
      final extra = deposit - bid.deposit;
      if (wallet.balance < extra) {
        throw BidRuleException(
          'Adding this car raises the deposit by ${Formatters.pkr(extra)}. '
          'Top up first.',
        );
      }
      tx
        ..set(_wallet(buyerId), {
          'balance': wallet.balance - extra,
          'held': wallet.held + extra,
          'ref': bidId,
        })
        ..update(_bids.doc(bidId), {
          'listingIds': [...bid.listingIds, listingId],
          'deposit': deposit,
        });
      return Bid(
        id: bid.id,
        buyerId: buyerId,
        type: bid.type,
        listingIds: [...bid.listingIds, listingId],
        deposit: deposit,
        createdAt: bid.createdAt,
      );
    });
  }

  // The 24-hour choice

  /// The buyer takes the reserved car: it's sold to them, and their offers
  /// on the rest of the group are withdrawn.
  Future<void> chooseTake({required String bidId, required String buyerId}) =>
      _settleChoice(bidId: bidId, buyerId: buyerId, take: true);

  /// The buyer waits for a car higher in their group: the reserved car goes
  /// back to its seller with the next-highest offer on top, and leaves the
  /// group.
  Future<void> chooseKeepWaiting({
    required String bidId,
    required String buyerId,
  }) => _settleChoice(bidId: bidId, buyerId: buyerId, take: false);

  Future<void> _settleChoice({
    required String bidId,
    required String buyerId,
    required bool take,
  }) async {
    final now = _clock.now();
    final bid = await _firestore.runTransaction<Bid>((tx) async {
      final bidSnap = await tx.get(_bids.doc(bidId));
      final bidData = bidSnap.data();
      if (bidData == null) throw const BidRuleException('That bid is gone.');
      final bid = BidModel.fromMap(bidId, bidData);
      final choice = bid.pendingChoice;
      if (bid.buyerId != buyerId || choice == null) {
        throw const BidRuleException('There is no car waiting for you.');
      }
      // After the deadline the only answer is "take it".
      if (!take && !now.isBefore(choice.deadline)) {
        throw const BidRuleException(
          'The 24 hours have passed, so this car is yours.',
        );
      }
      final listingRef = _listing(choice.listingId);
      final listingSnap = await tx.get(listingRef);
      final data = listingSnap.data();
      if (data == null) throw const BidRuleException('That car is gone.');
      final listing = ListingModel.fromMap(choice.listingId, data);
      final offerRef = listingRef.collection('offers').doc(choice.offerId);

      if (take) {
        tx
          ..update(listingRef, {
            'status': ListingStatus.sold.name,
            'reservedFor': null,
            'reservedUntil': null,
            'soldAt': FieldValue.serverTimestamp(),
          })
          ..update(offerRef, {'status': OfferStatus.accepted.name})
          ..update(_bids.doc(bidId), {
            'status': BidStatus.won.name,
            'wonListingId': choice.listingId,
            'pendingChoice': null,
          });
        _note(
          tx,
          uid: listing.sellerId,
          type: ActivityType.buyerChose,
          title: 'The buyer confirmed the ${listing.title}',
          body: 'BidCar will put you in touch to arrange the handover.',
          listingId: listing.id,
        );
      } else {
        tx
          ..update(listingRef, {
            'acceptedOfferId': null,
            'reservedFor': null,
            'reservedUntil': null,
          })
          ..update(offerRef, {'status': OfferStatus.withdrawn.name})
          ..update(_bids.doc(bidId), {
            'pendingChoice': null,
            'listingIds': [
              for (final id in bid.listingIds)
                if (id != choice.listingId) id,
            ],
          });
        _note(
          tx,
          uid: listing.sellerId,
          type: ActivityType.buyerChose,
          title: 'The buyer is waiting for another car',
          body:
              'Their offer on your ${listing.title} is withdrawn. You can '
              'accept the next offer.',
          listingId: listing.id,
        );
      }
      return bid;
    });

    final choice = bid.pendingChoice!;
    if (take) {
      for (final id in bid.listingIds) {
        if (id != choice.listingId) {
          await _offers.withdrawBuyerOffers(id, buyerId);
        }
      }
    } else {
      // The next-highest offer moves to the top of the released car.
      await _offers.withdrawBuyerOffers(choice.listingId, buyerId);
    }
  }

  // Settling later

  /// Brings a bid up to date when the buyer next looks at it:
  /// - a choice left unanswered past 24 hours becomes a purchase;
  /// - cars that went to someone else (or closed) leave the bid;
  /// - a bid with no cars left releases its deposit.
  Future<void> settle({required String bidId, required String buyerId}) async {
    final snap = await _bids.doc(bidId).get();
    final data = snap.data();
    if (data == null) return;
    final bid = BidModel.fromMap(bidId, data);
    if (bid.buyerId != buyerId || bid.status != BidStatus.active) return;
    final now = _clock.now();

    final choice = bid.pendingChoice;
    if (choice != null) {
      if (!now.isBefore(choice.deadline)) {
        await chooseTake(bidId: bidId, buyerId: buyerId);
      }
      return; // Still deciding: nothing else changes meanwhile.
    }

    final finished = <String>[];
    for (final id in bid.listingIds) {
      final listingData = (await _listing(id).get()).data();
      if (listingData == null) {
        finished.add(id);
        continue;
      }
      final phase = BiddingWindow.phaseOf(
        ListingModel.fromMap(id, listingData),
        now,
      );
      // Open, deciding or held for someone who may yet let it go: the car
      // can still come to this buyer.
      if (phase != ListingPhase.open &&
          phase != ListingPhase.deciding &&
          phase != ListingPhase.reserved) {
        finished.add(id);
      }
    }
    if (finished.isEmpty) return;

    await _firestore.runTransaction((tx) async {
      final fresh = await tx.get(_bids.doc(bidId));
      final freshData = fresh.data();
      if (freshData == null) return;
      final current = BidModel.fromMap(bidId, freshData);
      if (current.status != BidStatus.active) return;
      final left = [
        for (final id in current.listingIds)
          if (!finished.contains(id)) id,
      ];
      if (left.isNotEmpty) {
        tx.update(_bids.doc(bidId), {'listingIds': left});
        return;
      }
      final wallet = WalletModel.fromMap(
        (await tx.get(_wallet(buyerId))).data(),
      );
      tx
        ..set(_wallet(buyerId), {
          'balance': wallet.balance + current.deposit,
          'held': wallet.held - current.deposit,
          'ref': bidId,
        })
        ..update(_bids.doc(bidId), {'status': BidStatus.released.name});
      _note(
        tx,
        uid: buyerId,
        type: ActivityType.depositReleased,
        title: 'Deposit back: ${Formatters.pkr(current.deposit)}',
        body: 'Bidding ended on the cars in your bid, so the deposit is free.',
      );
    });
  }

  // After winning

  /// The handover happened: the deposit was part of the price.
  Future<void> completePurchase({
    required String bidId,
    required String buyerId,
  }) => _finishWon(bidId: bidId, buyerId: buyerId, backOut: false);

  /// The winner won't buy after all: the deposit goes 70% to the seller,
  /// 30% to BidCar, and the car goes back to the seller.
  Future<void> backOut({required String bidId, required String buyerId}) =>
      _finishWon(bidId: bidId, buyerId: buyerId, backOut: true);

  Future<void> _finishWon({
    required String bidId,
    required String buyerId,
    required bool backOut,
  }) async {
    final now = _clock.now();
    await _firestore.runTransaction((tx) async {
      final bidSnap = await tx.get(_bids.doc(bidId));
      final bidData = bidSnap.data();
      if (bidData == null) throw const BidRuleException('That bid is gone.');
      final bid = BidModel.fromMap(bidId, bidData);
      final carId = bid.wonListingAt(now);
      if (bid.buyerId != buyerId ||
          bid.statusAt(now) != BidStatus.won ||
          carId == null) {
        throw const BidRuleException('You have no car waiting for handover.');
      }
      final listingRef = _listing(carId);
      final listingData = (await tx.get(listingRef)).data();
      if (listingData == null) {
        throw const BidRuleException('That car is gone.');
      }
      final listing = ListingModel.fromMap(carId, listingData);
      final wallet = WalletModel.fromMap(
        (await tx.get(_wallet(buyerId))).data(),
      );

      tx.set(_wallet(buyerId), {
        'balance': wallet.balance,
        'held': wallet.held - bid.deposit,
        'ref': bidId,
      });
      if (!backOut) {
        tx.update(_bids.doc(bidId), {
          'status': BidStatus.completed.name,
          'wonListingId': carId,
          'pendingChoice': null,
        });
        return;
      }
      final toSeller = (bid.deposit * BidRules.sellerShareOnForfeit).round();
      tx
        // Added without reading: a buyer may not see the seller's wallet.
        // `ref` names the bid, so the security rules can check the amount.
        ..set(_wallet(listing.sellerId), {
          'balance': FieldValue.increment(toSeller),
          'ref': bidId,
        }, SetOptions(merge: true))
        ..update(_bids.doc(bidId), {
          'status': BidStatus.forfeited.name,
          'wonListingId': carId,
          'pendingChoice': null,
        })
        // The car goes back to its seller, who can renew bidding.
        ..update(listingRef, {
          'status': ListingStatus.live.name,
          'acceptedOfferId': null,
          'reservedFor': null,
          'reservedUntil': null,
          'highestBid': null,
          'topBidderId': null,
          'topOfferId': null,
        });
      _note(
        tx,
        uid: listing.sellerId,
        type: ActivityType.sold,
        title: 'The buyer backed out of the ${listing.title}',
        body:
            '${Formatters.pkr(toSeller)} of their deposit is in your wallet. '
            'Renew bidding to sell the car again.',
        listingId: listing.id,
      );
    });
  }

  // Activity

  Stream<List<ActivityItem>> watchActivity(String uid) {
    return _activity(uid).snapshots().map(
      (s) =>
          [for (final d in s.docs) ActivityModel.fromMap(d.id, d.data())]
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
    );
  }

  Future<void> markRead(String uid, String id) =>
      _activity(uid).doc(id).update({'read': true});

  Future<void> markAllRead(String uid) async {
    final unread = await _activity(uid).where('read', isEqualTo: false).get();
    if (unread.docs.isEmpty) return;
    final batch = _firestore.batch();
    for (final doc in unread.docs) {
      batch.update(doc.reference, {'read': true});
    }
    await batch.commit();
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
}

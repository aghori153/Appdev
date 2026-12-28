import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/bidding.dart';
import '../repositories/bidding_repository.dart';

// One small class per action, so each screen asks for exactly what it uses
// and tests can swap any one of them.

class WatchWallet {
  const WatchWallet(this._r);

  final BiddingRepository _r;

  Stream<Either<Failure, Wallet>> call(String uid) => _r.watchWallet(uid);
}

class TopUpWallet {
  const TopUpWallet(this._r);

  final BiddingRepository _r;

  Future<Either<Failure, Unit>> call(String uid, int amount) =>
      _r.topUp(uid, amount);
}

class WatchBids {
  const WatchBids(this._r);

  final BiddingRepository _r;

  Stream<Either<Failure, List<Bid>>> call(String uid) => _r.watchBids(uid);
}

class CreateBid {
  const CreateBid(this._r);

  final BiddingRepository _r;

  Future<Either<Failure, Bid>> call({
    required String buyerId,
    required List<String> listingIds,
  }) => _r.createBid(buyerId: buyerId, listingIds: listingIds);
}

class AddToGroup {
  const AddToGroup(this._r);

  final BiddingRepository _r;

  Future<Either<Failure, Bid>> call({
    required String bidId,
    required String buyerId,
    required String listingId,
  }) => _r.addToGroup(bidId: bidId, buyerId: buyerId, listingId: listingId);
}

class ChooseTake {
  const ChooseTake(this._r);

  final BiddingRepository _r;

  Future<Either<Failure, Unit>> call({
    required String bidId,
    required String buyerId,
  }) => _r.chooseTake(bidId: bidId, buyerId: buyerId);
}

class ChooseKeepWaiting {
  const ChooseKeepWaiting(this._r);

  final BiddingRepository _r;

  Future<Either<Failure, Unit>> call({
    required String bidId,
    required String buyerId,
  }) => _r.chooseKeepWaiting(bidId: bidId, buyerId: buyerId);
}

class SettleBid {
  const SettleBid(this._r);

  final BiddingRepository _r;

  Future<Either<Failure, Unit>> call({
    required String bidId,
    required String buyerId,
  }) => _r.settle(bidId: bidId, buyerId: buyerId);
}

class CompletePurchase {
  const CompletePurchase(this._r);

  final BiddingRepository _r;

  Future<Either<Failure, Unit>> call({
    required String bidId,
    required String buyerId,
  }) => _r.completePurchase(bidId: bidId, buyerId: buyerId);
}

class BackOut {
  const BackOut(this._r);

  final BiddingRepository _r;

  Future<Either<Failure, Unit>> call({
    required String bidId,
    required String buyerId,
  }) => _r.backOut(bidId: bidId, buyerId: buyerId);
}

class WatchActivity {
  const WatchActivity(this._r);

  final BiddingRepository _r;

  Stream<Either<Failure, List<ActivityItem>>> call(String uid) =>
      _r.watchActivity(uid);
}

class MarkActivityRead {
  const MarkActivityRead(this._r);

  final BiddingRepository _r;

  Future<Either<Failure, Unit>> call(String uid, String id) =>
      _r.markRead(uid, id);
}

class MarkAllActivityRead {
  const MarkAllActivityRead(this._r);

  final BiddingRepository _r;

  Future<Either<Failure, Unit>> call(String uid) => _r.markAllRead(uid);
}

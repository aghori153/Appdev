import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/bidding.dart';

/// Wallets, single and group bids, and the Activity inbox.
abstract interface class BiddingRepository {
  Stream<Either<Failure, Wallet>> watchWallet(String uid);

  /// Adds demo money to the wallet.
  Future<Either<Failure, Unit>> topUp(String uid, int amount);

  /// Every bid of the buyer, newest first.
  Stream<Either<Failure, List<Bid>>> watchBids(String uid);

  /// One car makes a single bid, two or three a group (priority order).
  /// Holds the deposit.
  Future<Either<Failure, Bid>> createBid({
    required String buyerId,
    required List<String> listingIds,
  });

  Future<Either<Failure, Bid>> addToGroup({
    required String bidId,
    required String buyerId,
    required String listingId,
  });

  Future<Either<Failure, Unit>> chooseTake({
    required String bidId,
    required String buyerId,
  });

  Future<Either<Failure, Unit>> chooseKeepWaiting({
    required String bidId,
    required String buyerId,
  });

  /// Brings a bid up to date: expired choices, finished cars, deposits.
  Future<Either<Failure, Unit>> settle({
    required String bidId,
    required String buyerId,
  });

  Future<Either<Failure, Unit>> completePurchase({
    required String bidId,
    required String buyerId,
  });

  Future<Either<Failure, Unit>> backOut({
    required String bidId,
    required String buyerId,
  });

  Stream<Either<Failure, List<ActivityItem>>> watchActivity(String uid);
  Future<Either<Failure, Unit>> markRead(String uid, String id);
  Future<Either<Failure, Unit>> markAllRead(String uid);
}

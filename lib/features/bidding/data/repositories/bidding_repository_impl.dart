import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/firestore_errors.dart';
import '../../domain/entities/bidding.dart';
import '../../domain/repositories/bidding_repository.dart';
import '../datasources/bidding_remote_data_source.dart';

class BiddingRepositoryImpl implements BiddingRepository {
  const BiddingRepositoryImpl(this._remote);

  final BiddingRemoteDataSource _remote;

  @override
  Stream<Either<Failure, Wallet>> watchWallet(String uid) =>
      _remote.watchWallet(uid).transform(_toEither());

  @override
  Future<Either<Failure, Unit>> topUp(String uid, int amount) =>
      _unit(() => _remote.topUp(uid, amount));

  @override
  Stream<Either<Failure, List<Bid>>> watchBids(String uid) =>
      _remote.watchBids(uid).transform(_toEither());

  @override
  Future<Either<Failure, Bid>> createBid({
    required String buyerId,
    required List<String> listingIds,
  }) =>
      _guard(() => _remote.createBid(buyerId: buyerId, listingIds: listingIds));

  @override
  Future<Either<Failure, Bid>> addToGroup({
    required String bidId,
    required String buyerId,
    required String listingId,
  }) => _guard(
    () => _remote.addToGroup(
      bidId: bidId,
      buyerId: buyerId,
      listingId: listingId,
    ),
  );

  @override
  Future<Either<Failure, Unit>> chooseTake({
    required String bidId,
    required String buyerId,
  }) => _unit(() => _remote.chooseTake(bidId: bidId, buyerId: buyerId));

  @override
  Future<Either<Failure, Unit>> chooseKeepWaiting({
    required String bidId,
    required String buyerId,
  }) => _unit(() => _remote.chooseKeepWaiting(bidId: bidId, buyerId: buyerId));

  @override
  Future<Either<Failure, Unit>> settle({
    required String bidId,
    required String buyerId,
  }) => _unit(() => _remote.settle(bidId: bidId, buyerId: buyerId));

  @override
  Future<Either<Failure, Unit>> completePurchase({
    required String bidId,
    required String buyerId,
  }) => _unit(() => _remote.completePurchase(bidId: bidId, buyerId: buyerId));

  @override
  Future<Either<Failure, Unit>> backOut({
    required String bidId,
    required String buyerId,
  }) => _unit(() => _remote.backOut(bidId: bidId, buyerId: buyerId));

  @override
  Stream<Either<Failure, List<ActivityItem>>> watchActivity(String uid) =>
      _remote.watchActivity(uid).transform(_toEither());

  @override
  Future<Either<Failure, Unit>> markRead(String uid, String id) =>
      _unit(() => _remote.markRead(uid, id));

  @override
  Future<Either<Failure, Unit>> markAllRead(String uid) =>
      _unit(() => _remote.markAllRead(uid));

  static Future<Either<Failure, Unit>> _unit(Future<void> Function() action) =>
      _guard(() async {
        await action();
        return unit;
      });

  static Future<Either<Failure, T>> _guard<T>(
    Future<T> Function() action,
  ) async {
    try {
      return Right(await action());
    } catch (e) {
      return Left(_failure(e));
    }
  }

  static Failure _failure(Object error) => switch (error) {
    BidRuleException(:final message) => ValidationFailure(message),
    FirebaseException(code: 'unavailable') => const NetworkFailure(
      "You're offline. Deposits need a connection so your wallet stays "
      'right.',
    ),
    FirebaseException(:final code) => mapFirestoreError(code),
    _ => const ServerFailure(),
  };

  static StreamTransformer<T, Either<Failure, T>> _toEither<T>() =>
      StreamTransformer.fromHandlers(
        handleData: (value, sink) => sink.add(Right(value)),
        handleError: (error, _, sink) => sink.add(Left(_failure(error))),
      );
}

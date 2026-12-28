import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/firestore_errors.dart';
import '../../domain/entities/offer.dart';
import '../../domain/repositories/offers_repository.dart';
import '../datasources/offers_remote_data_source.dart';

class OffersRepositoryImpl implements OffersRepository {
  const OffersRepositoryImpl(this._remote);

  final OffersRemoteDataSource _remote;

  @override
  Future<Either<Failure, Offer>> placeOffer({
    required String listingId,
    required String buyerId,
    required String buyerName,
    required int amount,
  }) => _guard(
    () => _remote.placeOffer(
      listingId: listingId,
      buyerId: buyerId,
      buyerName: buyerName,
      amount: amount,
    ),
  );

  @override
  Stream<Either<Failure, List<Offer>>> watchOffers(String listingId) => _remote
      .watchOffers(listingId)
      .transform(
        StreamTransformer.fromHandlers(
          handleData: (offers, sink) => sink.add(Right(offers)),
          handleError: (error, _, sink) => sink.add(Left(_failure(error))),
        ),
      );

  @override
  Future<Either<Failure, Unit>> acceptOffer({
    required String listingId,
    required String offerId,
    required String sellerId,
  }) => _guard(() async {
    await _remote.acceptOffer(
      listingId: listingId,
      offerId: offerId,
      sellerId: sellerId,
    );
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
    OfferRuleException(:final message) => ValidationFailure(message),
    // Transactions need the server: offline they fail at once rather than
    // queueing like a normal write.
    FirebaseException(code: 'unavailable') => const NetworkFailure(
      "You're offline. Offers need a connection so we can check they beat "
      'the top offer.',
    ),
    FirebaseException(:final code) => mapFirestoreError(code),
    _ => const ServerFailure(),
  };
}

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/firestore_errors.dart';
import '../../domain/entities/listing.dart';
import '../../domain/repositories/listings_repository.dart';
import '../datasources/listings_remote_data_source.dart';

class ListingsRepositoryImpl implements ListingsRepository {
  const ListingsRepositoryImpl(this._remote);

  final ListingsRemoteDataSource _remote;

  @override
  Stream<Either<Failure, List<Listing>>> watchLiveListings() =>
      _remote.watchLiveListings().transform(_toEither());

  @override
  Stream<Either<Failure, Listing?>> watchListing(String id) =>
      _remote.watchListing(id).transform(_toEither());

  @override
  Stream<Set<String>> watchFavouriteIds(String uid) => _remote
      .watchFavouriteIds(uid)
      // Favourites are a nice-to-have: on error, show none rather than fail.
      .transform(
        StreamTransformer.fromHandlers(
          handleError: (_, _, sink) => sink.add(<String>{}),
        ),
      );

  @override
  Future<Either<Failure, Unit>> setFavourite({
    required String uid,
    required String listingId,
    required bool saved,
  }) async {
    try {
      await _remote.setFavourite(uid, listingId, saved);
      return const Right(unit);
    } on FirebaseException catch (e) {
      return Left(mapFirestoreError(e.code));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, Listing>> renewBidding({
    required String listingId,
    required String sellerId,
    int? newAskingPrice,
  }) async {
    try {
      return Right(
        await _remote.renewBidding(
          listingId: listingId,
          sellerId: sellerId,
          newAskingPrice: newAskingPrice,
        ),
      );
    } on ListingRuleException catch (e) {
      return Left(ValidationFailure(e.message));
    } on FirebaseException catch (e) {
      return Left(mapFirestoreError(e.code));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  /// Wraps each value in Right and turns stream errors into Left values, so
  /// the screen shows an error state instead of the stream dying.
  static StreamTransformer<T, Either<Failure, T>> _toEither<T>() {
    return StreamTransformer.fromHandlers(
      handleData: (value, sink) => sink.add(Right(value)),
      handleError: (error, _, sink) => sink.add(
        Left(
          error is FirebaseException
              ? mapFirestoreError(error.code)
              : const ServerFailure(),
        ),
      ),
    );
  }
}

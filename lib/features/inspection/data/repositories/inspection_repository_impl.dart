import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/firestore_errors.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../domain/entities/inspection_request.dart';
import '../../domain/repositories/inspection_repository.dart';
import '../datasources/inspection_remote_data_source.dart';

class InspectionRepositoryImpl implements InspectionRepository {
  const InspectionRepositoryImpl(this._remote);

  final InspectionRemoteDataSource _remote;

  @override
  Future<Either<Failure, String>> requestInspection({
    required String sellerId,
    required String sellerName,
    required CarDetails car,
  }) => _guard(
    () => _remote.create(sellerId: sellerId, sellerName: sellerName, car: car),
  );

  @override
  Stream<Either<Failure, List<InspectionRequest>>> watchMyRequests(
    String sellerId,
  ) => _remote.watchBySeller(sellerId).transform(_toEither());

  @override
  Stream<Either<Failure, List<InspectionRequest>>> watchQueue() =>
      _remote.watchOpen().transform(_toEither());

  @override
  Future<Either<Failure, InspectionRequest>> getRequest(String id) async {
    final result = await _guard(() => _remote.get(id));
    return result.flatMap(
      (request) => request == null
          ? const Left(NotFoundFailure('This request no longer exists.'))
          : Right(request),
    );
  }

  @override
  Future<Either<Failure, InspectionRequest>> claim({
    required String requestId,
    required String inspectorId,
    required String inspectorName,
  }) => _guard(
    () => _remote.claim(
      requestId: requestId,
      inspectorId: inspectorId,
      inspectorName: inspectorName,
    ),
  );

  @override
  Future<Either<Failure, Unit>> publish({
    required String requestId,
    required Listing listing,
  }) => _guard(() async {
    await _remote.publish(requestId: requestId, listing: listing);
    return unit;
  });

  @override
  Future<Either<Failure, String>> requestReinspection({
    required String listingId,
    required String sellerId,
    required String sellerName,
  }) => _guard(
    () => _remote.requestReinspection(
      listingId: listingId,
      sellerId: sellerId,
      sellerName: sellerName,
    ),
  );

  /// Runs [action] and turns any exception into a Failure.
  static Future<Either<Failure, T>> _guard<T>(
    Future<T> Function() action,
  ) async {
    try {
      return Right(await action());
    } on InspectionRuleException catch (e) {
      return Left(ValidationFailure(e.message));
    } on FirebaseException catch (e) {
      return Left(mapFirestoreError(e.code));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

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

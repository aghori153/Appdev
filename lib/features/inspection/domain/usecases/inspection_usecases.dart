import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/inspection_request.dart';
import '../repositories/inspection_repository.dart';

class RequestInspection {
  const RequestInspection(this._repository);

  final InspectionRepository _repository;

  Future<Either<Failure, String>> call({
    required String sellerId,
    required String sellerName,
    required CarDetails car,
  }) => _repository.requestInspection(
    sellerId: sellerId,
    sellerName: sellerName,
    car: car,
  );
}

class WatchMyRequests {
  const WatchMyRequests(this._repository);

  final InspectionRepository _repository;

  Stream<Either<Failure, List<InspectionRequest>>> call(String sellerId) =>
      _repository.watchMyRequests(sellerId);
}

class WatchInspectionQueue {
  const WatchInspectionQueue(this._repository);

  final InspectionRepository _repository;

  Stream<Either<Failure, List<InspectionRequest>>> call() =>
      _repository.watchQueue();
}

class GetInspectionRequest {
  const GetInspectionRequest(this._repository);

  final InspectionRepository _repository;

  Future<Either<Failure, InspectionRequest>> call(String id) =>
      _repository.getRequest(id);
}

class ClaimInspection {
  const ClaimInspection(this._repository);

  final InspectionRepository _repository;

  Future<Either<Failure, InspectionRequest>> call({
    required String requestId,
    required String inspectorId,
    required String inspectorName,
  }) => _repository.claim(
    requestId: requestId,
    inspectorId: inspectorId,
    inspectorName: inspectorName,
  );
}

class RequestReinspection {
  const RequestReinspection(this._repository);

  final InspectionRepository _repository;

  Future<Either<Failure, String>> call({
    required String listingId,
    required String sellerId,
    required String sellerName,
  }) => _repository.requestReinspection(
    listingId: listingId,
    sellerId: sellerId,
    sellerName: sellerName,
  );
}

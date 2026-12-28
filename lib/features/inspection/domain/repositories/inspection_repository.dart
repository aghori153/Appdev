import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../listings/domain/entities/listing.dart';
import '../entities/inspection_request.dart';

/// Inspection requests in Firestore: members create them, inspectors pick
/// them up and publish them as listings.
abstract interface class InspectionRepository {
  /// A member asks for an inspection. Returns the new request's id.
  Future<Either<Failure, String>> requestInspection({
    required String sellerId,
    required String sellerName,
    required CarDetails car,
  });

  /// A member's own requests, newest first.
  Stream<Either<Failure, List<InspectionRequest>>> watchMyRequests(
    String sellerId,
  );

  /// Requests waiting for an inspector or being inspected, oldest first,
  /// so the member who has waited longest is seen first.
  Stream<Either<Failure, List<InspectionRequest>>> watchQueue();

  Future<Either<Failure, InspectionRequest>> getRequest(String id);

  /// An inspector takes a request. Fails if another inspector took it
  /// first. Taking one you already hold is allowed (to resume).
  Future<Either<Failure, InspectionRequest>> claim({
    required String requestId,
    required String inspectorId,
    required String inspectorName,
  });

  /// Creates the listing and marks the request published, together.
  Future<Either<Failure, Unit>> publish({
    required String requestId,
    required Listing listing,
  });

  /// After the free renewals: asks for a new inspection of the same car and
  /// takes the old listing off BidCar. Returns the new request's id.
  Future<Either<Failure, String>> requestReinspection({
    required String listingId,
    required String sellerId,
    required String sellerName,
  });
}

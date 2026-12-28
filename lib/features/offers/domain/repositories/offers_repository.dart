import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/offer.dart';

abstract interface class OffersRepository {
  /// Places an offer if it still beats the top offer when it reaches the
  /// server. Fails with a ValidationFailure saying why if not.
  Future<Either<Failure, Offer>> placeOffer({
    required String listingId,
    required String buyerId,
    required String buyerName,
    required int amount,
  });

  /// Every offer on a listing, highest first, live.
  Stream<Either<Failure, List<Offer>>> watchOffers(String listingId);

  /// The seller takes [offerId]: the car is sold and the other offers are
  /// declined.
  Future<Either<Failure, Unit>> acceptOffer({
    required String listingId,
    required String offerId,
    required String sellerId,
  });
}

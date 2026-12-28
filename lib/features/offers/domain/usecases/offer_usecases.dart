import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/offer.dart';
import '../repositories/offers_repository.dart';

class PlaceOffer {
  const PlaceOffer(this._repository);

  final OffersRepository _repository;

  Future<Either<Failure, Offer>> call({
    required String listingId,
    required String buyerId,
    required String buyerName,
    required int amount,
  }) => _repository.placeOffer(
    listingId: listingId,
    buyerId: buyerId,
    buyerName: buyerName,
    amount: amount,
  );
}

class WatchOffers {
  const WatchOffers(this._repository);

  final OffersRepository _repository;

  Stream<Either<Failure, List<Offer>>> call(String listingId) =>
      _repository.watchOffers(listingId);
}

class AcceptOffer {
  const AcceptOffer(this._repository);

  final OffersRepository _repository;

  Future<Either<Failure, Unit>> call({
    required String listingId,
    required String offerId,
    required String sellerId,
  }) => _repository.acceptOffer(
    listingId: listingId,
    offerId: offerId,
    sellerId: sellerId,
  );
}

import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/listing.dart';
import '../repositories/listings_repository.dart';

class WatchLiveListings {
  const WatchLiveListings(this._repository);

  final ListingsRepository _repository;

  Stream<Either<Failure, List<Listing>>> call() =>
      _repository.watchLiveListings();
}

class WatchListing {
  const WatchListing(this._repository);

  final ListingsRepository _repository;

  Stream<Either<Failure, Listing?>> call(String id) =>
      _repository.watchListing(id);
}

class WatchFavouriteIds {
  const WatchFavouriteIds(this._repository);

  final ListingsRepository _repository;

  Stream<Set<String>> call(String uid) => _repository.watchFavouriteIds(uid);
}

/// Saves a listing, or un-saves it if it's already saved.
class ToggleFavourite {
  const ToggleFavourite(this._repository);

  final ListingsRepository _repository;

  Future<Either<Failure, Unit>> call({
    required String uid,
    required String listingId,
    required bool currentlySaved,
  }) {
    return _repository.setFavourite(
      uid: uid,
      listingId: listingId,
      saved: !currentlySaved,
    );
  }
}

/// The seller opens a new bidding window, optionally at a lower price.
class RenewBidding {
  const RenewBidding(this._repository);

  final ListingsRepository _repository;

  Future<Either<Failure, Listing>> call({
    required String listingId,
    required String sellerId,
    int? newAskingPrice,
  }) => _repository.renewBidding(
    listingId: listingId,
    sellerId: sellerId,
    newAskingPrice: newAskingPrice,
  );
}

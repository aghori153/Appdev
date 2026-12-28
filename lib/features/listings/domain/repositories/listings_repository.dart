import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/listing.dart';

/// What the app needs from the listings backend. Streams carry
/// `Either<Failure, T>`, so a lost connection arrives as a value the screen
/// can show, not as an exception.
abstract interface class ListingsRepository {
  /// Every live listing, re-emitted whenever any of them changes.
  Stream<Either<Failure, List<Listing>>> watchLiveListings();

  /// One listing, live. Emits `Right(null)` if it was removed.
  Stream<Either<Failure, Listing?>> watchListing(String id);

  /// IDs of the listings [uid] has saved.
  Stream<Set<String>> watchFavouriteIds(String uid);

  Future<Either<Failure, Unit>> setFavourite({
    required String uid,
    required String listingId,
    required bool saved,
  });

  /// The seller opens a new bidding window, optionally at a lower price.
  Future<Either<Failure, Listing>> renewBidding({
    required String listingId,
    required String sellerId,
    int? newAskingPrice,
  });
}

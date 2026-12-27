import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/listing.dart';
import '../models/listing_model.dart';

/// Reads listings and favourites from Firestore. Throws Firebase exceptions
/// as-is; the repository turns them into Failures.
class ListingsRemoteDataSource {
  /// Called as `ListingsRemoteDataSource(firestore: ...)`.
  ListingsRemoteDataSource({required this._firestore});

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _listings =>
      _firestore.collection('listings');

  CollectionReference<Map<String, dynamic>> _favourites(String uid) =>
      _firestore.collection('users').doc(uid).collection('favourites');

  /// Live listings. Sorting is done in Dart (ListingSearch), so Firestore
  /// needs no composite index for "status == live, ordered by date".
  Stream<List<Listing>> watchLiveListings() {
    return _listings
        .where('status', isEqualTo: ListingStatus.live.name)
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              ListingModel.fromMap(doc.id, doc.data()),
          ],
        );
  }

  Stream<Listing?> watchListing(String id) {
    return _listings.doc(id).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? null : ListingModel.fromMap(doc.id, data);
    });
  }

  /// A favourite is an empty marker document `users/{uid}/favourites/{id}`.
  Stream<Set<String>> watchFavouriteIds(String uid) {
    return _favourites(uid)
        .snapshots()
        .map((snapshot) => {for (final doc in snapshot.docs) doc.id});
  }

  Future<void> setFavourite(String uid, String listingId, bool saved) {
    final doc = _favourites(uid).doc(listingId);
    return saved
        ? doc.set({'savedAt': FieldValue.serverTimestamp()})
        : doc.delete();
  }

  /// Writes [listing] with its own id, replacing any existing document.
  Future<void> put(Listing listing) =>
      _listings.doc(listing.id).set(ListingModel.toMap(listing));
}

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/usecases/listing_usecases.dart';

/// The signed-in member's saved listings, as a set of listing ids. One for
/// the whole app: started on login, stopped on logout.
class FavouritesCubit extends Cubit<Set<String>> {
  FavouritesCubit({
    required this._watchFavouriteIds,
    required this._toggleFavourite,
  }) : super(const {});

  final WatchFavouriteIds _watchFavouriteIds;
  final ToggleFavourite _toggleFavourite;
  StreamSubscription<Set<String>>? _subscription;
  String? _uid;

  /// Follows [uid]'s favourites. Does nothing if already following them.
  void start(String uid) {
    if (_uid == uid) return;
    _subscription?.cancel();
    _uid = uid;
    _subscription = _watchFavouriteIds(uid).listen(emit);
  }

  /// Logged out: forget the previous member's favourites.
  void stop() {
    _subscription?.cancel();
    _subscription = null;
    _uid = null;
    emit(const {});
  }

  bool isSaved(String listingId) => state.contains(listingId);

  /// Saves or un-saves [listingId]. The heart changes at once (optimistic
  /// update); if the write fails, it changes back.
  Future<void> toggle(String listingId) async {
    final uid = _uid;
    if (uid == null) return;
    final before = state;
    final wasSaved = before.contains(listingId);
    emit(wasSaved ? ({...before}..remove(listingId)) : {...before, listingId});
    final result = await _toggleFavourite(
      uid: uid,
      listingId: listingId,
      currentlySaved: wasSaved,
    );
    if (result.isLeft() && !isClosed) emit(before);
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}

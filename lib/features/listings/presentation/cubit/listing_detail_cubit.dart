import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/listing.dart';
import '../../domain/usecases/listing_usecases.dart';

sealed class ListingDetailState extends Equatable {
  const ListingDetailState();

  @override
  List<Object?> get props => [];
}

final class ListingDetailLoading extends ListingDetailState {
  const ListingDetailLoading();
}

final class ListingDetailLoaded extends ListingDetailState {
  const ListingDetailLoaded(this.listing);

  final Listing listing;

  @override
  List<Object?> get props => [listing];
}

/// The listing doesn't exist (any more).
final class ListingDetailNotFound extends ListingDetailState {
  const ListingDetailNotFound();
}

final class ListingDetailFailure extends ListingDetailState {
  const ListingDetailFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// One listing, live: a new offer or a price change shows straight away.
class ListingDetailCubit extends Cubit<ListingDetailState> {
  ListingDetailCubit({required this._watchListing})
    : super(const ListingDetailLoading());

  final WatchListing _watchListing;
  StreamSubscription<void>? _subscription;

  void watch(String id) {
    emit(const ListingDetailLoading());
    _subscription?.cancel();
    _subscription = _watchListing(id).listen((result) {
      emit(
        result.fold(
          (failure) => ListingDetailFailure(failure.message),
          (listing) => listing == null
              ? const ListingDetailNotFound()
              : ListingDetailLoaded(listing),
        ),
      );
    });
  }

  /// Leaving the page stops the Firestore listener straight away.
  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}

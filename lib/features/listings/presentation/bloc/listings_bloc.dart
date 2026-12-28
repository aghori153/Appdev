import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/bloc/debounce.dart';
import '../../../../core/utils/clock.dart';
import '../../domain/entities/listing.dart';
import '../../domain/listing_filter.dart';
import '../../domain/usecases/listing_usecases.dart';

part 'listings_event.dart';
part 'listings_state.dart';

/// Search results. Follows the live listings stream and re-applies the
/// filter whenever the listings, the search text, the filters, the sort or
/// the saved listings change.
class ListingsBloc extends Bloc<ListingsEvent, ListingsState> {
  ListingsBloc({required this._watchLiveListings, this._clock = const Clock()})
    : super(const ListingsState()) {
    // restartable: a retry cancels the old subscription before starting a
    // new one, so there are never two streams feeding the same screen.
    on<ListingsStarted>(_onStarted, transformer: restartable());
    on<ListingsRetried>(
      (event, emit) => add(ListingsStarted(query: state.filter.query)),
    );
    on<ListingsQueryChanged>(
      _onQueryChanged,
      transformer: debounceRestartable(queryDebounce),
    );
    on<ListingsFilterChanged>(
      (event, emit) => emit(_recompute(state.copyWith(filter: event.filter))),
    );
    on<ListingsSortChanged>(
      (event, emit) => emit(
        _recompute(
          state.copyWith(filter: state.filter.copyWith(sort: event.sort)),
        ),
      ),
    );
    on<ListingsFavouritesUpdated>(
      (event, emit) =>
          emit(_recompute(state.copyWith(favouriteIds: event.favouriteIds))),
    );
  }

  /// How long typing must pause before the search runs.
  static const queryDebounce = Duration(milliseconds: 300);

  final WatchLiveListings _watchLiveListings;

  Future<void> _onStarted(
    ListingsStarted event,
    Emitter<ListingsState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ListingsStatus.loading,
        filter: state.filter.copyWith(query: event.query),
      ),
    );
    // emit.forEach listens until the Bloc closes (or a restart cancels it),
    // turning every snapshot from Firestore into a new state.
    await emit.forEach(
      _watchLiveListings(),
      onData: (result) => result.fold(
        (failure) => state.copyWith(
          status: ListingsStatus.failure,
          errorMessage: failure.message,
        ),
        (listings) => _recompute(
          state.copyWith(status: ListingsStatus.loaded, all: listings),
        ),
      ),
    );
  }

  void _onQueryChanged(
    ListingsQueryChanged event,
    Emitter<ListingsState> emit,
  ) {
    if (event.query == state.filter.query) return;
    emit(
      _recompute(
        state.copyWith(filter: state.filter.copyWith(query: event.query)),
      ),
    );
  }

  final Clock _clock;

  /// Only cars still taking offers are shown: a window that has closed
  /// drops out the next time the results are worked out.
  ListingsState _recompute(ListingsState s) {
    return s.copyWith(
      visible: ListingSearch.apply(
        s.all,
        s.filter,
        favouriteIds: s.favouriteIds,
        now: _clock.now(),
      ),
    );
  }
}

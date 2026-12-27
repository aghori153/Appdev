part of 'listings_bloc.dart';

sealed class ListingsEvent extends Equatable {
  const ListingsEvent();

  @override
  List<Object?> get props => [];
}

/// Screen opened: start following live listings, searching for [query].
final class ListingsStarted extends ListingsEvent {
  const ListingsStarted({this.query = ''});

  final String query;

  @override
  List<Object?> get props => [query];
}

/// The member typed in the search box. Debounced.
final class ListingsQueryChanged extends ListingsEvent {
  const ListingsQueryChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

/// The filter sheet was applied, or a filter cleared.
final class ListingsFilterChanged extends ListingsEvent {
  const ListingsFilterChanged(this.filter);

  final ListingFilter filter;

  @override
  List<Object?> get props => [filter];
}

final class ListingsSortChanged extends ListingsEvent {
  const ListingsSortChanged(this.sort);

  final ListingSort sort;

  @override
  List<Object?> get props => [sort];
}

/// The member's saved listings changed (for the "Saved" filter).
final class ListingsFavouritesUpdated extends ListingsEvent {
  const ListingsFavouritesUpdated(this.favouriteIds);

  final Set<String> favouriteIds;

  @override
  List<Object?> get props => [favouriteIds];
}

/// Try loading again after an error.
final class ListingsRetried extends ListingsEvent {
  const ListingsRetried();
}

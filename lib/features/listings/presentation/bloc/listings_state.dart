part of 'listings_bloc.dart';

enum ListingsStatus { loading, loaded, failure }

/// One immutable state for the search screen. [visible] is always
/// [all] run through [filter]; the Bloc recomputes it whenever either changes.
class ListingsState extends Equatable {
  const ListingsState({
    this.status = ListingsStatus.loading,
    this.all = const [],
    this.visible = const [],
    this.filter = const ListingFilter(),
    this.favouriteIds = const {},
    this.errorMessage,
  });

  final ListingsStatus status;

  /// Every live listing from Firestore.
  final List<Listing> all;

  /// The listings matching [filter], in its sort order.
  final List<Listing> visible;
  final ListingFilter filter;
  final Set<String> favouriteIds;
  final String? errorMessage;

  /// Loaded, but nothing is listed at all.
  bool get isEmptyMarket => status == ListingsStatus.loaded && all.isEmpty;

  /// Loaded, cars exist, but none match the search.
  bool get hasNoMatches =>
      status == ListingsStatus.loaded && all.isNotEmpty && visible.isEmpty;

  ListingsState copyWith({
    ListingsStatus? status,
    List<Listing>? all,
    List<Listing>? visible,
    ListingFilter? filter,
    Set<String>? favouriteIds,
    String? errorMessage,
  }) {
    return ListingsState(
      status: status ?? this.status,
      all: all ?? this.all,
      visible: visible ?? this.visible,
      filter: filter ?? this.filter,
      favouriteIds: favouriteIds ?? this.favouriteIds,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    all,
    visible,
    filter,
    favouriteIds,
    errorMessage,
  ];
}

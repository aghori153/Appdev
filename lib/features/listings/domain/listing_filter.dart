import 'package:equatable/equatable.dart';

import 'bidding_window.dart';
import 'entities/listing.dart';

enum ListingSort {
  newest('Newest first'),
  priceLow('Price: low to high'),
  priceHigh('Price: high to low'),
  mileageLow('Lowest mileage'),
  endingSoon('Ending soon');

  const ListingSort(this.label);

  final String label;
}

/// Everything the buyer can narrow the results by. Immutable: changing a
/// filter means making a new one with [copyWith].
class ListingFilter extends Equatable {
  const ListingFilter({
    this.query = '',
    this.makes = const {},
    this.city,
    this.minYear,
    this.maxYear,
    this.minPrice,
    this.maxPrice,
    this.savedOnly = false,
    this.sort = ListingSort.newest,
  });

  /// Free text from the search box, e.g. "civic lahore under 40 lakh".
  final String query;
  final Set<String> makes;
  final String? city;
  final int? minYear;
  final int? maxYear;
  final int? minPrice;
  final int? maxPrice;
  final bool savedOnly;
  final ListingSort sort;

  /// Filters set in the filter sheet (not the text or the sort), for the
  /// badge on the filter button.
  int get activeCount => [
    makes.isNotEmpty,
    city != null,
    minYear != null || maxYear != null,
    minPrice != null || maxPrice != null,
    savedOnly,
  ].where((on) => on).length;

  ListingFilter copyWith({
    String? query,
    Set<String>? makes,
    String? Function()? city,
    int? Function()? minYear,
    int? Function()? maxYear,
    int? Function()? minPrice,
    int? Function()? maxPrice,
    bool? savedOnly,
    ListingSort? sort,
  }) {
    // Nullable fields take a function, so "set to null" can be told apart
    // from "leave unchanged": copyWith(city: () => null) clears the city.
    return ListingFilter(
      query: query ?? this.query,
      makes: makes ?? this.makes,
      city: city != null ? city() : this.city,
      minYear: minYear != null ? minYear() : this.minYear,
      maxYear: maxYear != null ? maxYear() : this.maxYear,
      minPrice: minPrice != null ? minPrice() : this.minPrice,
      maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
      savedOnly: savedOnly ?? this.savedOnly,
      sort: sort ?? this.sort,
    );
  }

  /// Keeps the text and sort, clears the filter-sheet choices.
  ListingFilter cleared() => ListingFilter(query: query, sort: sort);

  @override
  List<Object?> get props => [
    query,
    makes,
    city,
    minYear,
    maxYear,
    minPrice,
    maxPrice,
    savedOnly,
    sort,
  ];
}

/// What the search text means once price phrases are taken out.
class ParsedQuery extends Equatable {
  const ParsedQuery({this.terms = const [], this.maxPrice});

  /// Words that must all appear in the car's description.
  final List<String> terms;

  /// From "under 30 lakh" or "below 1.2 crore", in rupees.
  final int? maxPrice;

  @override
  List<Object?> get props => [terms, maxPrice];
}

/// The search rules. Firestore can't search inside text, so all live
/// listings are loaded and these pure functions pick and order them.
abstract final class ListingSearch {
  static final _pricePhrase = RegExp(
    r'(?:under|below|upto|up to)\s+(?:rs\.?\s*)?(\d+(?:\.\d+)?)\s*(lakh|lac|crore|cr)\b',
    caseSensitive: false,
  );

  static const _lakh = 100000;
  static const _crore = 10000000;

  /// Splits "Civic Lahore under 40 lakh" into terms [civic, lahore] and a
  /// maximum price of 40,00,000.
  static ParsedQuery parse(String query) {
    int? maxPrice;
    final withoutPrice = query.replaceAllMapped(_pricePhrase, (m) {
      final amount = double.parse(m.group(1)!);
      final unit = m.group(2)!.toLowerCase();
      final multiplier = unit.startsWith('c') ? _crore : _lakh;
      maxPrice = (amount * multiplier).round();
      return ' ';
    });
    final terms = withoutPrice
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    return ParsedQuery(terms: terms, maxPrice: maxPrice);
  }

  /// The text a search term is matched against.
  static String searchText(Listing l) =>
      '${l.year} ${l.make} ${l.model} ${l.city} ${l.transmission} ${l.fuel}'
          .toLowerCase();

  /// Whether [listing] belongs in the results. With [now], only cars still
  /// taking offers count: a closed window drops out of search on time.
  static bool matches(
    Listing listing,
    ListingFilter filter, {
    Set<String> favouriteIds = const {},
    DateTime? now,
  }) {
    if (listing.status != ListingStatus.live) return false;
    if (now != null && !BiddingWindow.takesOffers(listing, now)) return false;

    final parsed = parse(filter.query);
    final text = searchText(listing);
    if (!parsed.terms.every(text.contains)) return false;

    if (filter.makes.isNotEmpty && !filter.makes.contains(listing.make)) {
      return false;
    }
    if (filter.city != null && filter.city != listing.city) return false;
    if (filter.minYear != null && listing.year < filter.minYear!) return false;
    if (filter.maxYear != null && listing.year > filter.maxYear!) return false;

    // Price filters apply to what the buyer would pay now: the top offer,
    // or the asking price before any offer.
    final price = listing.currentPrice;
    final maxPrice = _smallest(filter.maxPrice, parsed.maxPrice);
    if (filter.minPrice != null && price < filter.minPrice!) return false;
    if (maxPrice != null && price > maxPrice) return false;

    if (filter.savedOnly && !favouriteIds.contains(listing.id)) return false;
    return true;
  }

  /// The listings to show for [filter], in its sort order.
  static List<Listing> apply(
    List<Listing> listings,
    ListingFilter filter, {
    Set<String> favouriteIds = const {},
    DateTime? now,
  }) {
    final result = [
      for (final l in listings)
        if (matches(l, filter, favouriteIds: favouriteIds, now: now)) l,
    ];
    result.sort(_comparator(filter.sort));
    return result;
  }

  /// Makes and cities that appear in [listings], for the filter sheet.
  static List<String> makes(List<Listing> listings) =>
      ({for (final l in listings) l.make}.toList()..sort());

  static List<String> cities(List<Listing> listings) =>
      ({for (final l in listings) l.city}.toList()..sort());

  static int Function(Listing, Listing) _comparator(ListingSort sort) {
    return switch (sort) {
      ListingSort.newest => (a, b) => b.publishedAt.compareTo(a.publishedAt),
      ListingSort.priceLow => (a, b) => a.currentPrice.compareTo(
        b.currentPrice,
      ),
      ListingSort.priceHigh => (a, b) => b.currentPrice.compareTo(
        a.currentPrice,
      ),
      ListingSort.mileageLow => (a, b) => a.mileageKm.compareTo(b.mileageKm),
      ListingSort.endingSoon => (a, b) => a.windowEndsAt.compareTo(
        b.windowEndsAt,
      ),
    };
  }

  static int? _smallest(int? a, int? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a < b ? a : b;
  }
}

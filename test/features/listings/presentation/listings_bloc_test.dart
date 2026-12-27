import 'dart:async';

import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/domain/listing_filter.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/bloc/listings_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/test_listings.dart';

void main() {
  late MockListingsRepository repository;
  late StreamController<Either<Failure, List<Listing>>> live;

  final civic = testListing(id: 'civic', askingPrice: 4500000);
  final alto = testListing(
    id: 'alto',
    make: 'Suzuki',
    model: 'Alto',
    askingPrice: 2200000,
    publishedAt: DateTime(2026, 12, 10),
  );

  setUp(() {
    repository = MockListingsRepository();
    live = StreamController.broadcast();
    when(() => repository.watchLiveListings()).thenAnswer((_) => live.stream);
  });

  tearDown(() => live.close());

  ListingsBloc build() =>
      ListingsBloc(watchLiveListings: WatchLiveListings(repository));

  List<String> ids(ListingsState s) => s.visible.map((l) => l.id).toList();

  blocTest<ListingsBloc, ListingsState>(
    'starts loading, then shows the live listings newest first',
    build: build,
    act: (bloc) async {
      bloc.add(const ListingsStarted());
      await Future<void>.delayed(Duration.zero);
      live.add(Right([civic, alto]));
    },
    expect: () => [
      isA<ListingsState>().having(
        (s) => s.status,
        'status',
        ListingsStatus.loading,
      ),
      isA<ListingsState>()
          .having((s) => s.status, 'status', ListingsStatus.loaded)
          .having(ids, 'visible', ['alto', 'civic']),
    ],
  );

  blocTest<ListingsBloc, ListingsState>(
    'applies the starting query from the home screen',
    build: build,
    act: (bloc) async {
      bloc.add(const ListingsStarted(query: 'Under 30 lakh'));
      await Future<void>.delayed(Duration.zero);
      live.add(Right([civic, alto]));
    },
    skip: 1,
    expect: () => [
      isA<ListingsState>().having(ids, 'visible', ['alto']),
    ],
  );

  blocTest<ListingsBloc, ListingsState>(
    'a price change on the server shows without any action',
    build: build,
    act: (bloc) async {
      bloc.add(const ListingsStarted(query: 'under 40 lakh'));
      await Future<void>.delayed(Duration.zero);
      live.add(Right([civic, alto]));
      await Future<void>.delayed(Duration.zero);
      live.add(Right([testListing(id: 'civic', askingPrice: 3900000), alto]));
    },
    skip: 1,
    expect: () => [
      isA<ListingsState>().having(ids, 'visible', ['alto']),
      isA<ListingsState>().having((s) => ids(s).toSet(), 'visible', {
        'alto',
        'civic',
      }),
    ],
  );

  blocTest<ListingsBloc, ListingsState>(
    'typing is debounced: five quick changes search once',
    build: build,
    seed: () => ListingsState(
      status: ListingsStatus.loaded,
      all: [civic, alto],
      visible: [alto, civic],
    ),
    act: (bloc) async {
      for (final q in ['c', 'ci', 'civ', 'civi', 'civic']) {
        bloc.add(ListingsQueryChanged(q));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    },
    wait: ListingsBloc.queryDebounce + const Duration(milliseconds: 100),
    expect: () => [
      isA<ListingsState>()
          .having((s) => s.filter.query, 'query', 'civic')
          .having(ids, 'visible', ['civic']),
    ],
  );

  blocTest<ListingsBloc, ListingsState>(
    'filters and sort re-apply at once',
    build: build,
    seed: () => ListingsState(
      status: ListingsStatus.loaded,
      all: [civic, alto],
      visible: [alto, civic],
    ),
    act: (bloc) {
      bloc
        ..add(const ListingsFilterChanged(ListingFilter(makes: {'Honda'})))
        ..add(const ListingsFilterChanged(ListingFilter()))
        ..add(const ListingsSortChanged(ListingSort.priceHigh));
    },
    expect: () => [
      isA<ListingsState>().having(ids, 'visible', ['civic']),
      isA<ListingsState>().having(ids, 'visible', ['alto', 'civic']),
      isA<ListingsState>().having(ids, 'visible', ['civic', 'alto']),
    ],
  );

  blocTest<ListingsBloc, ListingsState>(
    'saved-only follows the favourites as they change',
    build: build,
    seed: () => ListingsState(
      status: ListingsStatus.loaded,
      all: [civic, alto],
      filter: const ListingFilter(savedOnly: true),
    ),
    act: (bloc) => bloc
      ..add(const ListingsFavouritesUpdated({'alto'}))
      ..add(const ListingsFavouritesUpdated({'alto', 'civic'})),
    expect: () => [
      isA<ListingsState>().having(ids, 'visible', ['alto']),
      isA<ListingsState>().having(ids, 'visible', ['alto', 'civic']),
    ],
  );

  blocTest<ListingsBloc, ListingsState>(
    'shows the failure message, and retry subscribes again',
    build: build,
    act: (bloc) async {
      bloc.add(const ListingsStarted());
      await Future<void>.delayed(Duration.zero);
      live.add(const Left(NetworkFailure()));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const ListingsRetried());
      await Future<void>.delayed(Duration.zero);
      live.add(Right([civic]));
    },
    expect: () => [
      isA<ListingsState>().having((s) => s.status, 's', ListingsStatus.loading),
      isA<ListingsState>()
          .having((s) => s.status, 's', ListingsStatus.failure)
          .having((s) => s.errorMessage, 'message', contains('internet')),
      isA<ListingsState>().having((s) => s.status, 's', ListingsStatus.loading),
      isA<ListingsState>().having((s) => s.status, 's', ListingsStatus.loaded),
    ],
    verify: (_) => verify(() => repository.watchLiveListings()).called(2),
  );

  group('state helpers', () {
    test('tells an empty market from no matches', () {
      const empty = ListingsState(status: ListingsStatus.loaded);
      expect(empty.isEmptyMarket, isTrue);
      expect(empty.hasNoMatches, isFalse);

      final noMatch = ListingsState(
        status: ListingsStatus.loaded,
        all: [civic],
      );
      expect(noMatch.isEmptyMarket, isFalse);
      expect(noMatch.hasNoMatches, isTrue);
    });
  });
}

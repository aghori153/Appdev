import 'dart:async';

import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/core/widgets/skeleton.dart';
import 'package:bidcar/features/listings/data/demo_listings.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/bloc/listings_bloc.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
import 'package:bidcar/features/listings/presentation/pages/listings_page.dart';
import 'package:bidcar/features/listings/presentation/widgets/listing_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mock_cubits.dart';
import '../../../helpers/mocks.dart';

void main() {
  late MockListingsRepository repository;
  late StreamController<Either<Failure, List<Listing>>> live;
  late MockFavouritesCubit favourites;

  setUp(() {
    repository = MockListingsRepository();
    live = StreamController.broadcast();
    when(() => repository.watchLiveListings()).thenAnswer((_) => live.stream);
    favourites = mockFavouritesCubit();
  });

  tearDown(() => live.close());

  Future<void> pumpPage(WidgetTester tester, {String? query}) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider<FavouritesCubit>.value(
        value: favourites,
        child: MaterialApp(
          theme: AppTheme.light,
          home: ListingsPage(
            query: query,
            bloc: ListingsBloc(
              watchLiveListings: WatchLiveListings(repository),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> publish(WidgetTester tester, List<Listing> listings) async {
    live.add(Right(listings));
    await tester.pump();
  }

  String countText(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('listings-count'))).data!;

  testWidgets('shows skeleton cards while loading', (tester) async {
    await pumpPage(tester);
    expect(find.byType(ListingListSkeleton), findsOneWidget);
  });

  testWidgets('shows every live car with a count', (tester) async {
    await pumpPage(tester);
    await publish(tester, DemoListings.all);

    expect(countText(tester), '6 cars');
    expect(find.byType(ListingCard), findsWidgets);
  });

  testWidgets('the query from home is applied straight away', (tester) async {
    await pumpPage(tester, query: 'Under 30 lakh');
    await publish(tester, DemoListings.all);

    // Cultus (23.8 lakh top offer) and City (26.5 lakh top offer).
    expect(countText(tester), '2 cars');
    expect(find.text('2018 Suzuki Cultus VXL'), findsOneWidget);
  });

  testWidgets('typing narrows the results after a short pause', (tester) async {
    await pumpPage(tester);
    await publish(tester, DemoListings.all);

    await tester.enterText(find.byKey(const Key('listings-search')), 'honda');
    await tester.pump(const Duration(milliseconds: 100));
    expect(countText(tester), '6 cars'); // still waiting

    await tester.pump(ListingsBloc.queryDebounce);
    expect(countText(tester), '2 cars');
  });

  testWidgets('a top offer shows on the card', (tester) async {
    await pumpPage(tester, query: 'civic');
    await publish(tester, DemoListings.all);

    expect(find.byKey(const Key('top-offer-demo-civic-2019')), findsOneWidget);
    expect(find.text('Top offer Rs 50.5 lakh · 3 offers'), findsOneWidget);
  });

  testWidgets('no matches offers to clear the search', (tester) async {
    await pumpPage(tester, query: 'ferrari');
    await publish(tester, DemoListings.all);

    expect(find.text('No cars match'), findsOneWidget);

    await tester.tap(find.text('Clear search and filters'));
    await tester.pump();
    expect(countText(tester), '6 cars');
  });

  testWidgets('an empty market says so', (tester) async {
    await pumpPage(tester);
    await publish(tester, []);

    expect(find.text('No cars listed yet'), findsOneWidget);
  });

  testWidgets('an error shows a retry button that reloads', (tester) async {
    await pumpPage(tester);
    live.add(const Left(NetworkFailure()));
    await tester.pump();

    expect(find.textContaining('No internet connection'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await publish(tester, DemoListings.all);
    expect(countText(tester), '6 cars');
  });

  testWidgets('the filter sheet narrows by make, and shows a badge', (
    tester,
  ) async {
    await pumpPage(tester);
    await publish(tester, DemoListings.all);

    await tester.tap(find.byKey(const Key('listings-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Toyota'));
    await tester.pump();
    expect(find.text('Show 2 cars'), findsOneWidget); // live count

    await tester.tap(find.byKey(const Key('filter-apply')));
    await tester.pumpAndSettle();

    expect(countText(tester), '2 cars');
    expect(find.text('1'), findsOneWidget); // badge on the filter button
  });

  testWidgets('tapping a heart saves the car', (tester) async {
    await pumpPage(tester, query: 'civic');
    await publish(tester, DemoListings.all);

    await tester.tap(find.byKey(const Key('favourite-demo-civic-2019')));
    verify(() => favourites.toggle('demo-civic-2019')).called(1);
  });
}

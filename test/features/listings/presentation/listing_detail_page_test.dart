import 'dart:async';

import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/listings/data/demo_listings.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
import 'package:bidcar/features/listings/presentation/cubit/listing_detail_cubit.dart';
import 'package:bidcar/features/listings/presentation/pages/listing_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mock_cubits.dart';
import '../../../helpers/mocks.dart';

void main() {
  late MockListingsRepository repository;
  late StreamController<Either<Failure, Listing?>> listing;

  final civic = DemoListings.all.first; // 4 findings, top offer
  final yaris = DemoListings.all.firstWhere((l) => l.model.contains('Yaris'));

  setUp(() {
    repository = MockListingsRepository();
    listing = StreamController.broadcast();
    when(() => repository.watchListing(any()))
        .thenAnswer((_) => listing.stream);
  });

  tearDown(() => listing.close());

  Future<void> pumpDetail(WidgetTester tester, Listing? car) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider<FavouritesCubit>.value(
        value: mockFavouritesCubit(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: ListingDetailPage(
            listingId: car?.id ?? 'gone',
            preloadSpin: false,
            cubit: ListingDetailCubit(watchListing: WatchListing(repository)),
          ),
        ),
      ),
    );
    listing.add(Right(car));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3)); // auto-rotate finishes
  }

  String counter(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('spin-frame-counter'))).data!;

  testWidgets('shows the car, its facts and the live top offer', (
    tester,
  ) async {
    await pumpDetail(tester, civic);

    expect(find.text('2019 Honda Civic Oriel'), findsWidgets);
    expect(find.text('48,200 km'), findsOneWidget);
    expect(find.text('Karachi'), findsOneWidget);
    expect(find.text('Top offer'), findsOneWidget);
    expect(find.text('Rs 50.5 lakh'), findsOneWidget);

    listing.add(Right(civic.copyWithBid(5200000)));
    await tester.pump();
    expect(find.text('Rs 52 lakh'), findsOneWidget);
  });

  testWidgets('"Step inside" switches to the interior spin and back', (
    tester,
  ) async {
    await pumpDetail(tester, civic);
    expect(counter(tester), '1 / 36');

    await tester.tap(find.byKey(const Key('spin-step-toggle')));
    await tester.pumpAndSettle();
    expect(counter(tester), '1 / 12');
    expect(find.text('Step outside'), findsOneWidget);

    await tester.tap(find.byKey(const Key('spin-step-toggle')));
    await tester.pumpAndSettle();
    expect(counter(tester), '1 / 36');
  });

  testWidgets('lists every finding, exterior and interior', (tester) async {
    await pumpDetail(tester, civic);
    await tester.scrollUntilVisible(
      find.byKey(const Key('finding-door-scuff')),
      300,
      scrollable: find.descendant(
        of: find.byKey(const Key('overview-tab')),
        matching: find.byType(Scrollable),
      ),
    );

    expect(find.text('Minor · Interior'), findsOneWidget);

    // Lists also build items just off screen: scroll it fully into view.
    await tester.ensureVisible(find.byKey(const Key('finding-door-scuff')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('finding-door-scuff')));
    // The sheet's close-up photo can't decode in tests, so its loading
    // spinner never stops and pumpAndSettle would wait forever.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('damage-sheet')), findsOneWidget);
  });

  testWidgets('a clean car says no damage was found', (tester) async {
    await pumpDetail(tester, yaris);
    await tester.scrollUntilVisible(
      find.text('No damage found'),
      300,
      scrollable: find.descendant(
        of: find.byKey(const Key('overview-tab')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('No damage found'), findsOneWidget);
  });

  testWidgets('Photos tab has exterior and interior sections, and opens the '
      'gallery', (tester) async {
    await pumpDetail(tester, civic);

    await tester.tap(find.byKey(const Key('tab-photos')));
    await tester.pumpAndSettle();

    // 8 key angles + 3 exterior close-ups; 8 interior shots + 1 close-up.
    expect(find.text('Exterior · 11'), findsOneWidget);

    await tester.tap(find.byKey(const Key('photo-Front three-quarter')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('gallery-caption'))).data,
      'Front three-quarter  ·  1 / 20',
    );

    await tester.tap(find.byKey(const Key('gallery-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gallery-caption')), findsNothing);
  });

  testWidgets('a removed listing shows "no longer listed"', (tester) async {
    await pumpDetail(tester, null);
    expect(find.text('This car is no longer listed'), findsOneWidget);
  });

  testWidgets('sideways swipes do not switch tabs (they turn the car)', (
    tester,
  ) async {
    await pumpDetail(tester, civic);
    await tester.fling(
      find.byKey(const Key('overview-tab')),
      const Offset(-300, 0),
      2000,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('overview-tab')), findsOneWidget);
    expect(find.byKey(const Key('photos-tab')), findsNothing);
  });
}

extension on Listing {
  Listing copyWithBid(int bid) => Listing(
    id: id,
    sellerId: sellerId,
    make: make,
    model: model,
    year: year,
    mileageKm: mileageKm,
    city: city,
    askingPrice: askingPrice,
    transmission: transmission,
    fuel: fuel,
    exteriorFrames: exteriorFrames,
    interiorFrames: interiorFrames,
    interiorPhotos: interiorPhotos,
    hotspots: hotspots,
    publishedAt: publishedAt,
    highestBid: bid,
    offerCount: offerCount + 1,
  );
}

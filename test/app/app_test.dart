import 'package:bidcar/app/app.dart';
import 'package:bidcar/app/home/home_page.dart';
import 'package:bidcar/app/router/app_router.dart';
import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/prefs/app_prefs.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/auth/presentation/pages/login_page.dart';
import 'package:bidcar/features/auth/presentation/pages/splash_page.dart';
import 'package:bidcar/features/bidding/domain/entities/bidding.dart';
import 'package:bidcar/features/bidding/presentation/pages/my_offers_page.dart';
import 'package:bidcar/features/inspection/domain/usecases/inspection_usecases.dart';
import 'package:bidcar/features/inspection/presentation/cubit/request_actions_cubits.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/bloc/listings_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/bidding_fakes.dart';
import '../helpers/mock_cubits.dart';
import '../helpers/mocks.dart';

Future<MockAuthCubit> pumpApp(
  WidgetTester tester,
  AuthState state, {
  String? at,
}) async {
  // Phone-sized screen, so the home layout matches a real device.
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final cubit = mockAuthCubit(state);
  await tester.pumpWidget(
    BidCarApp(
      authCubit: cubit,
      favouritesCubit: mockFavouritesCubit(),
      router: buildRouter(cubit, initialLocation: at),
    ),
  );
  return cubit;
}

/// The search screen takes its Bloc from get_it: give it one backed by a
/// mocked repository with no listings, and empty requests and bids.
void setUpRegistrations({List<ActivityItem> activity = const []}) {
  {
    final repository = MockListingsRepository();
    when(repository.watchLiveListings)
        .thenAnswer((_) => Stream.value(const Right([])));
    sl.registerFactory(
      () => ListingsBloc(watchLiveListings: WatchLiveListings(repository)),
    );

    // My listings and the inspector queue: no requests yet.
    final inspections = MockInspectionRepository();
    when(() => inspections.watchMyRequests(any()))
        .thenAnswer((_) => Stream.value(const Right([])));
    when(inspections.watchQueue)
        .thenAnswer((_) => Stream.value(const Right([])));
    sl
      ..registerSingleton(WatchMyRequests(inspections))
      ..registerSingleton(WatchInspectionQueue(inspections))
      ..registerFactory(
        () => ClaimCubit(claimInspection: ClaimInspection(inspections)),
      );
    // My offers and the Activity tab's badge.
    registerBidding(activity: activity);
  }
}

void main() {
  setUp(setUpRegistrations);
  tearDown(sl.reset);

  testWidgets('shows the splash screen while the session is checked', (
    tester,
  ) async {
    await pumpApp(tester, const AuthInitial());
    await tester.pump();

    expect(find.byType(SplashPage), findsOneWidget);
  });

  testWidgets('signed-out users land on the login screen', (tester) async {
    await pumpApp(tester, const Unauthenticated());
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
  });

  group('member home', () {
    testWidgets('members land on the search-first home', (tester) async {
      await pumpApp(tester, const Authenticated(TestUsers.member));
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('Find your next car'), findsOneWidget);
      expect(find.text('Post a listing'), findsOneWidget);
    });

    testWidgets('search takes up the golden-ratio share of the screen', (
      tester,
    ) async {
      await pumpApp(tester, const Authenticated(TestUsers.member));
      await tester.pumpAndSettle();

      final sections = tester
          .widgetList<Expanded>(
            find.descendant(
              of: find.byType(HomePage),
              matching: find.byType(Expanded),
            ),
          )
          .take(2)
          .map((e) => e.flex)
          .toList();
      expect(sections, [HomePage.searchFlex, HomePage.sellFlex]);
      expect(HomePage.searchFlex / HomePage.sellFlex, closeTo(1.618, 0.001));
    });

    testWidgets('searching opens the results for that text', (tester) async {
      await pumpApp(tester, const Authenticated(TestUsers.member));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('home-search')), 'Civic');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      // The results screen opens with the text already in its search box.
      expect(find.widgetWithText(TextField, 'Civic'), findsOneWidget);
      expect(find.byKey(const Key('listings-search')), findsOneWidget);
    });

    testWidgets('a quick pick searches for it', (tester) async {
      await pumpApp(tester, const Authenticated(TestUsers.member));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Suzuki Alto'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextField, 'Suzuki Alto'), findsOneWidget);
    });

    testWidgets('Post a listing opens the Sell tab; Home brings it back', (
      tester,
    ) async {
      await pumpApp(tester, const Authenticated(TestUsers.member));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home-post-listing')));
      await tester.pumpAndSettle();
      expect(find.text('My listings'), findsOneWidget);
      final bar = tester.widget<NavigationBar>(
        find.byKey(const Key('bottom-nav')),
      );
      expect(bar.selectedIndex, 3);

      await tester.tap(find.byKey(const Key('tab-home')));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('the bottom bar has five labelled tabs', (tester) async {
      await pumpApp(tester, const Authenticated(TestUsers.member));
      await tester.pumpAndSettle();

      for (final label in ['Home', 'Search', 'My offers', 'Sell', 'Activity']) {
        expect(
          find.descendant(
            of: find.byKey(const Key('bottom-nav')),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('a tab keeps its place when you come back to it', (
      tester,
    ) async {
      await pumpApp(tester, const Authenticated(TestUsers.member));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tab-offers')));
      await tester.pumpAndSettle();
      expect(find.text('My offers'), findsWidgets);

      await tester.tap(find.byKey(const Key('tab-sell')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tab-offers')));
      await tester.pumpAndSettle();
      // The My offers page was kept alive, not rebuilt from scratch.
      expect(find.byType(MyOffersPage, skipOffstage: false), findsOneWidget);
    });
  });

  testWidgets('inspectors see the inspection queue, without the tab bar', (
    tester,
  ) async {
    await pumpApp(tester, const Authenticated(TestUsers.inspector));
    await tester.pumpAndSettle();

    expect(find.text('Inspection queue'), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
    expect(find.byKey(const Key('bottom-nav')), findsNothing);
  });

  testWidgets('the Activity tab shows how many notes are unread', (
    tester,
  ) async {
    await sl.reset();
    setUpRegistrations(
      activity: [
        ActivityItem(
          id: 'a',
          type: ActivityType.outbid,
          title: 'Outbid',
          body: 'b',
          createdAt: DateTime(2026, 12, 20),
        ),
      ],
    );
    await pumpApp(tester, const Authenticated(TestUsers.member));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('tab-activity')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  group('first launch', () {
    testWidgets('a new phone sees the intro, then login', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = AppPrefs(await SharedPreferences.getInstance());
      sl.registerSingleton(prefs);
      final cubit = mockAuthCubit(const Unauthenticated());
      await tester.pumpWidget(
        BidCarApp(
          authCubit: cubit,
          favouritesCubit: mockFavouritesCubit(),
          router: buildRouter(cubit, prefs: prefs),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Every car, inspected in 360°'), findsOneWidget);
      await tester.tap(find.byKey(const Key('intro-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('intro-next')));
      await tester.pumpAndSettle();
      expect(find.text('Bid on 2–3 cars, buy one'), findsOneWidget);

      await tester.tap(find.byKey(const Key('intro-next'))); // Get started.
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(prefs.seenIntro, isTrue);
    });

    testWidgets('Skip goes straight to login and is remembered', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = AppPrefs(await SharedPreferences.getInstance());
      final cubit = mockAuthCubit(const Unauthenticated());
      sl.registerSingleton(prefs);
      await tester.pumpWidget(
        BidCarApp(
          authCubit: cubit,
          favouritesCubit: mockFavouritesCubit(),
          router: buildRouter(cubit, prefs: prefs),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('intro-skip')));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(prefs.seenIntro, isTrue);
    });
  });

  testWidgets('account menu shows the member and logs out', (tester) async {
    final cubit = await pumpApp(tester, const Authenticated(TestUsers.member));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('account-button')));
    await tester.pumpAndSettle();

    expect(find.text('Ali Khan'), findsOneWidget);
    expect(find.textContaining('Member'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    verify(() => cubit.signOut()).called(1);
  });

  testWidgets('"How BidCar works" replays the intro and closes back', (
    tester,
  ) async {
    await pumpApp(tester, const Authenticated(TestUsers.member));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('account-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How BidCar works'));
    await tester.pumpAndSettle();
    expect(find.text('Every car, inspected in 360°'), findsOneWidget);

    await tester.tap(find.byKey(const Key('intro-skip'))); // "Close".
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('unknown route shows the error view and goes home on retry', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const Authenticated(TestUsers.member),
      at: '/nowhere',
    );
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
  });
}

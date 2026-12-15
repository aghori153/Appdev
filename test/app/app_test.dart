import 'package:bidcar/app/app.dart';
import 'package:bidcar/app/home/home_page.dart';
import 'package:bidcar/app/router/app_router.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/auth/presentation/pages/login_page.dart';
import 'package:bidcar/features/auth/presentation/pages/splash_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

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
      router: buildRouter(cubit, initialLocation: at),
    ),
  );
  return cubit;
}

void main() {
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

      expect(find.text('Results for "Civic"'), findsOneWidget);
    });

    testWidgets('a quick pick searches for it', (tester) async {
      await pumpApp(tester, const Authenticated(TestUsers.member));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Suzuki Alto'));
      await tester.pumpAndSettle();

      expect(find.text('Results for "Suzuki Alto"'), findsOneWidget);
    });

    testWidgets('Post a listing opens My listings, and Back returns home', (
      tester,
    ) async {
      await pumpApp(tester, const Authenticated(TestUsers.member));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home-post-listing')));
      await tester.pumpAndSettle();
      expect(find.text('My listings'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });
  });

  testWidgets('inspectors see the inspection queue', (tester) async {
    await pumpApp(tester, const Authenticated(TestUsers.inspector));
    await tester.pumpAndSettle();

    expect(find.text('Inspection queue'), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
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

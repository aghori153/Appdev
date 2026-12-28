import 'package:bidcar/app/home/home_page.dart';
import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/bidding/presentation/cubit/bidding_cubits.dart';
import 'package:bidcar/features/bidding/presentation/widgets/bid_choice.dart';
import 'package:bidcar/features/inspection/presentation/widgets/request_card.dart';
import 'package:bidcar/features/listings/data/demo_listings.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
import 'package:bidcar/features/listings/presentation/widgets/listing_card.dart';
import 'package:bidcar/features/onboarding/presentation/welcome_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/bidding_fakes.dart';
import '../helpers/inspection_fakes.dart';
import '../helpers/mock_cubits.dart';
import '../helpers/mocks.dart';

/// Many people set their phone's text larger. These screens must still fit
/// at 1.3x without anything overflowing (an overflow fails the test).
void main() {
  setUp(registerBidding);
  tearDown(sl.reset);

  Future<void> pumpLarge(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthCubit>.value(
            value: mockAuthCubit(const Authenticated(TestUsers.member)),
          ),
          BlocProvider<FavouritesCubit>.value(value: mockFavouritesCubit()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: child,
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('home', (tester) async {
    await pumpLarge(tester, const HomePage());
    expect(tester.takeException(), isNull);
  });

  testWidgets('a listing card', (tester) async {
    await pumpLarge(
      tester,
      Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [ListingCard(listing: DemoListings.all[1], onTap: () {})],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('how to bid', (tester) async {
    await pumpLarge(
      tester,
      Scaffold(
        body: BlocProvider(
          create: (_) => sl<MyBidsCubit>()..start('member-1'),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: BidChoice(listing: DemoListings.all.first),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a request card', (tester) async {
    await pumpLarge(
      tester,
      Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [RequestCard(request: testRequest())],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the intro', (tester) async {
    await pumpLarge(tester, const WelcomePage());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'icon-only buttons on home have tooltips, read by screen readers',
    (tester) async {
      final handle = tester.ensureSemantics();
      await pumpLarge(tester, const HomePage());
      expect(find.byTooltip('Account'), findsOneWidget);
      handle.dispose();
    },
  );
}

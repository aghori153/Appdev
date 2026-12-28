import 'package:alchemist/alchemist.dart';
import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/bidding/domain/entities/bidding.dart';
import 'package:bidcar/features/bidding/presentation/cubit/bidding_cubits.dart';
import 'package:bidcar/features/bidding/presentation/widgets/bid_choice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/bidding_fakes.dart';
import '../helpers/test_listings.dart';

Widget _choice(ThemeData theme) {
  return SizedBox(
    width: 390,
    height: 520,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Scaffold(
        body: BlocProvider(
          create: (_) => sl<MyBidsCubit>()..start('member-1'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: BidChoice(listing: testListing(askingPrice: 2700000)),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() => registerBidding(wallet: const Wallet(balance: 100000)));
  tearDown(sl.reset);

  goldenTest(
    'how to bid',
    fileName: 'bid_choice',
    pumpBeforeTest: (tester) => tester.pump(),
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        GoldenTestScenario(name: 'light', child: _choice(AppTheme.light)),
        GoldenTestScenario(name: 'dark', child: _choice(AppTheme.dark)),
      ],
    ),
  );
}

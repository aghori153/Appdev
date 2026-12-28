import 'package:alchemist/alchemist.dart';
import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/core/utils/clock.dart';
import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/presentation/seller/seller_window_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_listings.dart';

const _seller = AppUser(
  uid: 'seller-l1',
  email: 's@example.com',
  name: 'Seller',
  role: UserRole.user,
);

final _closesAt = DateTime(2026, 12, 20, 21);
final _now = _closesAt.add(const Duration(hours: 2));

Widget _status(Listing listing) {
  return SizedBox(
    width: 380,
    height: 160,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(12),
          child: SellerWindowStatus(
            listing: listing,
            seller: _seller,
            onSeeOffers: () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() => sl.registerSingleton<Clock>(Clock.fixed(_now)));
  tearDown(sl.reset);

  Listing car({int? bid, int window = 1, DateTime? endsAt}) => testListing(
    askingPrice: 5000000,
    highestBid: bid,
    offerCount: bid == null ? 0 : 2,
    windowEndsAt: endsAt ?? _closesAt,
    windowNumber: window,
  );

  goldenTest(
    'seller bidding status',
    fileName: 'seller_window_status',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        GoldenTestScenario(
          name: 'open',
          child: _status(
            car(bid: 4500000, endsAt: _now.add(const Duration(days: 3))),
          ),
        ),
        GoldenTestScenario(name: 'deciding', child: _status(car(bid: 4500000))),
        GoldenTestScenario(name: 'renew', child: _status(car())),
        GoldenTestScenario(name: 're-inspect', child: _status(car(window: 4))),
      ],
    ),
  );
}

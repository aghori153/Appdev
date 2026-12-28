import 'package:bidcar/core/utils/formatters.dart';
import 'package:bidcar/features/listings/data/models/listing_model.dart';
import 'package:bidcar/features/listings/domain/bidding_window.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/domain/listing_filter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_listings.dart';

void main() {
  final closesAt = DateTime(2026, 12, 20, 21);
  final before = closesAt.subtract(const Duration(minutes: 1));
  final justAfter = closesAt.add(const Duration(hours: 1));
  final after48h = closesAt.add(const Duration(hours: 49));

  Listing car({
    int? bid,
    int window = 1,
    ListingStatus status = ListingStatus.live,
  }) => testListing(
    askingPrice: 5000000,
    highestBid: bid,
    windowEndsAt: closesAt,
    windowNumber: window,
    status: status,
  );

  group('BiddingWindow.phaseOf', () {
    test('open until the window ends', () {
      expect(BiddingWindow.phaseOf(car(), before), ListingPhase.open);
      expect(BiddingWindow.phaseOf(car(), closesAt), isNot(ListingPhase.open));
    });

    test('a meaningful offer gives the seller 48 hours to decide', () {
      // 85% of 50 lakh is 42.5 lakh.
      expect(
        BiddingWindow.phaseOf(car(bid: 4250000), justAfter),
        ListingPhase.deciding,
      );
      expect(
        BiddingWindow.phaseOf(car(bid: 4250000), after48h),
        ListingPhase.awaitingRenewal,
      );
    });

    test('a low or missing offer goes straight to renewal', () {
      expect(
        BiddingWindow.phaseOf(car(bid: 4000000), justAfter),
        ListingPhase.awaitingRenewal,
      );
      expect(
        BiddingWindow.phaseOf(car(), justAfter),
        ListingPhase.awaitingRenewal,
      );
    });

    test('after the fourth window the car needs re-inspecting', () {
      expect(
        BiddingWindow.phaseOf(car(window: 4), justAfter),
        ListingPhase.needsReinspection,
      );
      expect(BiddingWindow.phaseOf(car(window: 4), before), ListingPhase.open);
    });

    test('sold and withdrawn override the clock', () {
      expect(
        BiddingWindow.phaseOf(car(status: ListingStatus.sold), before),
        ListingPhase.sold,
      );
      expect(
        BiddingWindow.phaseOf(car(status: ListingStatus.withdrawn), before),
        ListingPhase.withdrawn,
      );
    });
  });

  group('what the seller may do', () {
    test('accept while open and for 48 hours after', () {
      expect(BiddingWindow.canAccept(car(bid: 4500000), before), isTrue);
      expect(BiddingWindow.canAccept(car(bid: 4500000), justAfter), isTrue);
      expect(BiddingWindow.canAccept(car(bid: 4500000), after48h), isFalse);
    });

    test('renew once closed, even instead of accepting', () {
      expect(BiddingWindow.canRenew(car(), before), isFalse);
      expect(BiddingWindow.canRenew(car(), justAfter), isTrue);
      expect(BiddingWindow.canRenew(car(bid: 4500000), justAfter), isTrue);
      expect(BiddingWindow.canRenew(car(window: 4), justAfter), isFalse);
    });

    test('three free renewals after the first window', () {
      expect(BiddingWindow.renewalsLeft(car()), 3);
      expect(BiddingWindow.renewalsLeft(car(window: 3)), 1);
      expect(BiddingWindow.renewalsLeft(car(window: 4)), 0);
    });
  });

  group('Formatters.timeLeft', () {
    test('days and hours, then hours and minutes, then minutes', () {
      expect(
        Formatters.timeLeft(const Duration(days: 6, hours: 4)),
        '6d 4h left',
      );
      expect(
        Formatters.timeLeft(const Duration(hours: 3, minutes: 20)),
        '3h 20m left',
      );
      expect(Formatters.timeLeft(const Duration(minutes: 12)), '12m left');
    });

    test('rounds up, so it never says 0m while time is left', () {
      expect(Formatters.timeLeft(const Duration(seconds: 5)), '1m left');
      expect(
        Formatters.timeLeft(const Duration(days: 6, milliseconds: -3)),
        '6d 0h left',
      );
      expect(Formatters.timeLeft(Duration.zero), 'Closed');
    });
  });

  group('search and the clock', () {
    final open = testListing(id: 'open', windowEndsAt: DateTime(2026, 12, 30));
    final soon = testListing(id: 'soon', windowEndsAt: DateTime(2026, 12, 29));
    final closed = testListing(
      id: 'closed',
      windowEndsAt: DateTime(2026, 12, 27),
    );
    final now = DateTime(2026, 12, 28);

    test('closed windows drop out of the results', () {
      final result = ListingSearch.apply(
        [open, closed, soon],
        const ListingFilter(),
        now: now,
      );
      expect(result.map((l) => l.id), isNot(contains('closed')));
    });

    test('"Ending soon" puts the nearest deadline first', () {
      final result = ListingSearch.apply(
        [open, soon],
        const ListingFilter(sort: ListingSort.endingSoon),
        now: now,
      );
      expect(result.map((l) => l.id), ['soon', 'open']);
    });
  });

  group('ListingModel and windows', () {
    test('round-trips the window and the lowered price', () {
      final listing = testListing(
        windowEndsAt: DateTime(2026, 12, 30, 21),
        windowNumber: 2,
        askingPrice: 4800000,
        previousAskingPrice: 5000000,
      );
      final back = ListingModel.fromMap(
        listing.id,
        ListingModel.toMap(listing),
      );

      expect(back, listing);
      expect(back.priceLowered, isTrue);
    });

    test('a listing saved before windows existed gets a week', () {
      final map = ListingModel.toMap(testListing())
        ..remove('windowEndsAt')
        ..remove('windowNumber');
      final back = ListingModel.fromMap('old', map);

      expect(back.windowNumber, 1);
      expect(back.windowEndsAt, DateTime(2026, 12, 8)); // Published 1 Dec.
    });
  });
}

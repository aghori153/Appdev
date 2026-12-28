import '../../listings/domain/bidding_window.dart';
import '../../listings/domain/entities/listing.dart';
import 'entities/bidding.dart';

/// The rules of deposits and groups.
abstract final class BidRules {
  static const minGroupCars = 2;
  static const maxGroupCars = 3;

  /// How long a buyer has to choose when a lower-priority car is accepted.
  static const choiceTime = Duration(hours: 24);

  /// What the seller gets if a winner backs out; BidCar keeps the rest.
  static const sellerShareOnForfeit = 0.7;

  /// The demo wallet's top-up step.
  static const demoTopUp = 100000;

  /// A flat deposit by price band: easy to understand, and small next to
  /// the price of a car.
  static int depositFor(int price) {
    if (price < 2000000) return 10000;
    if (price <= 5000000) return 25000;
    return 50000;
  }

  /// A bid's deposit follows its most expensive car.
  static int depositForCars(Iterable<Listing> cars) => cars
      .map((c) => depositFor(c.askingPrice))
      .fold(0, (a, b) => a > b ? a : b);

  /// Why [buyerId] can't add [car] to a bid, or null if they can.
  static String? checkCar({
    required Listing car,
    required String buyerId,
    required Iterable<Bid> activeBids,
    required DateTime now,
  }) {
    if (car.sellerId == buyerId) return "You can't bid on your own car.";
    if (!BiddingWindow.takesOffers(car, now)) {
      return 'Bidding on the ${car.title} has closed.';
    }
    if (activeBids.any((b) => b.contains(car.id))) {
      return 'The ${car.title} is already in one of your bids.';
    }
    return null;
  }
}

import 'package:equatable/equatable.dart';

/// A member's BidCar wallet (simulated money). [balance] is free to use;
/// [held] is locked as deposits. Kept as two numbers so a deposit can be
/// held, released or forfeited without ever losing track of it.
class Wallet extends Equatable {
  const Wallet({this.balance = 0, this.held = 0});

  final int balance;
  final int held;

  int get total => balance + held;

  @override
  List<Object?> get props => [balance, held];
}

enum BidType {
  /// One car, with its own deposit.
  single,

  /// Two or three cars in priority order, sharing one deposit.
  group;

  static BidType fromName(String? value) =>
      value == group.name ? group : single;
}

enum BidStatus {
  /// Offers can be made on its cars.
  active,

  /// The buyer won a car; the deposit stays held until the handover.
  won,

  /// The handover happened; the deposit went toward the price.
  completed,

  /// Finished without a win; the deposit went back to the wallet.
  released,

  /// The buyer won and backed out; the deposit went to the seller.
  forfeited;

  static BidStatus fromName(String? value) =>
      BidStatus.values.firstWhere((s) => s.name == value, orElse: () => active);
}

/// A seller accepted a car lower in the buyer's group while a higher one is
/// still open: the buyer has until [deadline] to choose.
class PendingChoice extends Equatable {
  const PendingChoice({
    required this.listingId,
    required this.offerId,
    required this.deadline,
  });

  final String listingId;
  final String offerId;
  final DateTime deadline;

  @override
  List<Object?> get props => [listingId, offerId, deadline];
}

/// A buyer's commitment: a single car or a group, with its deposit. Every
/// offer belongs to one. Stored at `bids/{id}`.
class Bid extends Equatable {
  const Bid({
    required this.id,
    required this.buyerId,
    required this.type,
    required this.listingIds,
    required this.deposit,
    required this.createdAt,
    this.status = BidStatus.active,
    this.wonListingId,
    this.pendingChoice,
  });

  final String id;
  final String buyerId;
  final BidType type;

  /// The cars, highest priority first.
  final List<String> listingIds;

  /// Rupees held from the wallet.
  final int deposit;
  final BidStatus status;
  final String? wonListingId;
  final PendingChoice? pendingChoice;
  final DateTime createdAt;

  bool get isGroup => type == BidType.group;
  bool contains(String listingId) => listingIds.contains(listingId);

  /// 1 for the car the buyer wants most.
  int priorityOf(String listingId) => listingIds.indexOf(listingId) + 1;

  /// The status as of [now]: a choice left unanswered past its deadline
  /// means the buyer took that car.
  BidStatus statusAt(DateTime now) {
    final choice = pendingChoice;
    if (status == BidStatus.active &&
        choice != null &&
        !now.isBefore(choice.deadline)) {
      return BidStatus.won;
    }
    return status;
  }

  String? wonListingAt(DateTime now) {
    if (wonListingId != null) return wonListingId;
    return statusAt(now) == BidStatus.won ? pendingChoice?.listingId : null;
  }

  @override
  List<Object?> get props => [
    id,
    buyerId,
    type,
    listingIds,
    deposit,
    status,
    wonListingId,
    pendingChoice,
    createdAt,
  ];
}

enum ActivityType {
  newOffer,
  outbid,
  won,
  chooseCar,
  buyerChose,
  renewed,
  depositReleased,
  sold,

  /// A manager took the member's listing off BidCar.
  takenDown;

  static ActivityType fromName(String? value) => ActivityType.values.firstWhere(
    (t) => t.name == value,
    orElse: () => newOffer,
  );
}

/// One note in a member's Activity inbox. Stored at
/// `users/{uid}/activity/{id}`.
class ActivityItem extends Equatable {
  const ActivityItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.listingId,
    this.read = false,
  });

  final String id;
  final ActivityType type;
  final String title;
  final String body;
  final String? listingId;
  final bool read;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
    id,
    type,
    title,
    body,
    listingId,
    read,
    createdAt,
  ];
}

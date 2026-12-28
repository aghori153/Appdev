import 'entities/listing.dart';

/// Where a listing is in its bidding cycle. Never stored: worked out from
/// the listing and the time ([BiddingWindow.phaseOf]), so a window closes
/// on time without anything having to run at that moment.
enum ListingPhase {
  /// Taking offers.
  open,

  /// Closed with a meaningful offer; the seller has 48 hours to accept.
  deciding,

  /// Closed with nothing meaningful (or the seller didn't choose). The
  /// seller can open a new window.
  awaitingRenewal,

  /// Every free window is used up: the car must be inspected again.
  needsReinspection,

  /// The seller accepted, and the buyer has 24 hours to choose between this
  /// car and one higher in their group. No new offers meanwhile.
  reserved,

  sold,

  /// Taken off BidCar (replaced by a re-inspection).
  withdrawn,
}

/// The rules of bidding windows.
abstract final class BiddingWindow {
  static const length = Duration(days: 7);

  /// How long the seller has to accept after a window closes.
  static const decisionTime = Duration(hours: 48);

  /// Renewals after the first window. After that, re-inspection.
  static const freeRenewals = 3;
  static const maxWindows = freeRenewals + 1;

  /// A top offer at least this share of the asking price is "meaningful".
  static const meaningfulShare = 0.85;

  static bool hasMeaningfulOffer(Listing l) =>
      l.highestBid != null && l.highestBid! >= l.askingPrice * meaningfulShare;

  static DateTime decideBy(Listing l) => l.windowEndsAt.add(decisionTime);

  static ListingPhase phaseOf(Listing l, DateTime now) {
    if (l.status == ListingStatus.sold) return ListingPhase.sold;
    final until = l.reservedUntil;
    if (until != null && l.status == ListingStatus.live) {
      // A buyer who doesn't answer in time takes the car.
      return now.isBefore(until) ? ListingPhase.reserved : ListingPhase.sold;
    }
    if (l.status == ListingStatus.withdrawn) return ListingPhase.withdrawn;
    if (now.isBefore(l.windowEndsAt)) return ListingPhase.open;
    if (hasMeaningfulOffer(l) && now.isBefore(decideBy(l))) {
      return ListingPhase.deciding;
    }
    return l.windowNumber >= maxWindows
        ? ListingPhase.needsReinspection
        : ListingPhase.awaitingRenewal;
  }

  /// Offers can be made only while the window is open.
  static bool takesOffers(Listing l, DateTime now) =>
      phaseOf(l, now) == ListingPhase.open;

  /// The seller may accept while the window is open and for 48 hours after.
  static bool canAccept(Listing l, DateTime now) {
    final phase = phaseOf(l, now);
    return phase == ListingPhase.open || phase == ListingPhase.deciding;
  }

  /// The seller may start a new window once the old one has closed,
  /// including instead of accepting during the 48 hours.
  static bool canRenew(Listing l, DateTime now) {
    final phase = phaseOf(l, now);
    return l.windowNumber < maxWindows &&
        (phase == ListingPhase.awaitingRenewal ||
            phase == ListingPhase.deciding);
  }

  /// Free renewals still unused.
  static int renewalsLeft(Listing l) =>
      (maxWindows - l.windowNumber).clamp(0, freeRenewals);
}

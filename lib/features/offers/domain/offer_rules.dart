import '../../../core/utils/formatters.dart';
import '../../listings/domain/bidding_window.dart';
import '../../listings/domain/entities/listing.dart';

/// The rules an offer must meet. Checked in the offer sheet as the buyer
/// types, and again inside the Firestore transaction, where the listing is
/// read fresh: the sheet's copy may already be out of date.
abstract final class OfferRules {
  /// Each new offer must beat the top offer by at least this much.
  static const minIncrement = 10000;

  /// A first offer may start below the asking price (that's what
  /// negotiating is), but not below half of it.
  static const firstOfferShare = 0.5;

  /// More than double the asking price is almost always a typo (an extra
  /// zero), so it's refused rather than sent.
  static const maxMultiple = 2;

  /// The smallest offer allowed right now.
  static int minimumOffer(Listing listing) {
    final top = listing.highestBid;
    if (top != null) return top + minIncrement;
    return _roundUpToThousand(listing.askingPrice * firstOfferShare);
  }

  static int maximumOffer(Listing listing) => listing.askingPrice * maxMultiple;

  /// Why [buyerId] can't offer [amount] on [listing], or null if they can.
  static String? check({
    required Listing listing,
    required String buyerId,
    required int amount,
    required DateTime now,
  }) {
    if (listing.status == ListingStatus.sold) {
      return 'This car has already been sold.';
    }
    if (!BiddingWindow.takesOffers(listing, now)) {
      return 'Bidding on this car has closed.';
    }
    if (listing.sellerId == buyerId) {
      return "You can't make an offer on your own car.";
    }
    final min = minimumOffer(listing);
    if (amount < min) {
      return listing.highestBid == null
          ? 'Offer at least ${Formatters.pkr(min)}.'
          : 'The top offer is ${Formatters.pkr(listing.highestBid!)}. '
                'Offer at least ${Formatters.pkr(min)}.';
    }
    if (amount > maximumOffer(listing)) {
      return "That's more than double the asking price. Check the amount.";
    }
    return null;
  }

  static int _roundUpToThousand(double rupees) =>
      ((rupees / 1000).ceil()) * 1000;
}

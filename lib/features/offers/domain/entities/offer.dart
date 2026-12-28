import 'package:equatable/equatable.dart';

enum OfferStatus {
  /// Waiting for the seller.
  pending,

  /// The seller took this offer: the car is sold to this buyer.
  accepted,

  /// The seller took another offer.
  declined;

  static OfferStatus fromName(String? value) => OfferStatus.values.firstWhere(
    (s) => s.name == value,
    orElse: () => pending,
  );
}

/// A buyer's offer on a listing. Stored at `listings/{id}/offers/{offerId}`.
class Offer extends Equatable {
  const Offer({
    required this.id,
    required this.listingId,
    required this.buyerId,
    required this.buyerName,
    required this.amount,
    required this.createdAt,
    this.status = OfferStatus.pending,
    this.window = 1,
  });

  final String id;
  final String listingId;
  final String buyerId;
  final String buyerName;

  /// In rupees.
  final int amount;
  final OfferStatus status;
  final DateTime createdAt;

  /// The bidding window it was made in. Offers from an earlier window
  /// expired when the seller renewed.
  final int window;

  /// "Ali K." from "Ali Khan": enough for other buyers to tell bidders
  /// apart without showing everyone's full name.
  String get shortName {
    final parts = buyerName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'A buyer';
    if (parts.length == 1) return parts.first;
    return '${parts.first} ${parts.last[0].toUpperCase()}.';
  }

  @override
  List<Object?> get props => [
    id,
    listingId,
    buyerId,
    buyerName,
    amount,
    status,
    createdAt,
    window,
  ];
}

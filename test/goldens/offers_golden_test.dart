import 'package:alchemist/alchemist.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/offers/domain/entities/offer.dart';
import 'package:bidcar/features/offers/presentation/widgets/offer_history.dart';
import 'package:flutter/material.dart';

import '../helpers/test_listings.dart';

Offer _offer(
  String id,
  int amount, {
  OfferStatus status = OfferStatus.pending,
}) => Offer(
  id: id,
  listingId: 'l1',
  buyerId: 'b-$id',
  buyerName: 'Buyer $id',
  amount: amount,
  status: status,
  createdAt: DateTime(2026, 12, 20, 15, 30),
);

Widget _tiles(ThemeData theme, Listing listing, List<Offer> offers) {
  return SizedBox(
    width: 360,
    height: 220,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              for (final o in offers)
                OfferTile(offer: o, listing: listing, name: o.shortName),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  final live = testListing(highestBid: 4600000, offerCount: 3);
  final offers = [
    _offer('a', 4600000),
    _offer('b', 4500000),
    _offer('c', 4400000),
  ];
  final soldOffers = [
    _offer('a', 4600000, status: OfferStatus.declined),
    _offer('b', 4500000, status: OfferStatus.accepted),
  ];

  goldenTest(
    'offer tiles',
    fileName: 'offer_tiles',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        GoldenTestScenario(
          name: 'live, top offer marked',
          child: _tiles(AppTheme.light, live, offers),
        ),
        GoldenTestScenario(
          name: 'sold, dark',
          child: _tiles(
            AppTheme.dark,
            testListing(highestBid: 4600000, status: ListingStatus.sold),
            soldOffers,
          ),
        ),
      ],
    ),
  );
}

import 'package:alchemist/alchemist.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/listings/data/demo_listings.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
import 'package:bidcar/features/listings/presentation/widgets/listing_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../helpers/mock_cubits.dart';

/// A card in a phone-width column, inside its own small app (the heart
/// needs the favourites Cubit, the photo a Hero inside a Navigator).
Widget _card(ThemeData theme, Listing listing, {bool saved = false}) {
  return BlocProvider<FavouritesCubit>.value(
    value: mockFavouritesCubit({if (saved) listing.id}),
    child: SizedBox(
      width: 360,
      height: 380,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: Align(
              alignment: Alignment.topCenter,
              child: ListingCard(listing: listing, onTap: () {}),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  final civic = DemoListings.all.first; // top offer, 4 findings
  final yaris = DemoListings.all.firstWhere((l) => l.model.contains('Yaris'));

  goldenTest(
    'listing card',
    fileName: 'listing_card',
    pumpBeforeTest: precacheImages,
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        GoldenTestScenario(
          name: 'with top offer, saved',
          child: _card(AppTheme.light, civic, saved: true),
        ),
        GoldenTestScenario(
          name: 'no offers, no damage',
          child: _card(AppTheme.light, yaris),
        ),
        GoldenTestScenario(name: 'dark', child: _card(AppTheme.dark, civic)),
      ],
    ),
  );
}

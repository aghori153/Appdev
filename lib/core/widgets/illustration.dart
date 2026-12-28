import 'package:flutter/material.dart';

/// BidCar's small flat illustrations, drawn by tool/render_illustrations.py
/// in one style so every screen feels like the same app.
enum Illustration {
  intro360('intro_inspect'),
  introOffer('intro_offer'),
  introGroup('intro_group'),
  emptyOffers('empty_offers'),
  emptyActivity('empty_activity'),
  emptyListings('empty_listings'),
  success('success');

  const Illustration(this._file);

  final String _file;

  String get asset => 'assets/illustrations/$_file.png';
}

/// An illustration at its usual size. Decorative: screen readers skip it,
/// because the text beside it says the same thing.
class IllustrationImage extends StatelessWidget {
  const IllustrationImage(this.illustration, {super.key, this.height = 160});

  final Illustration illustration;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Image.asset(
        illustration.asset,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => SizedBox(height: height),
      ),
    );
  }
}

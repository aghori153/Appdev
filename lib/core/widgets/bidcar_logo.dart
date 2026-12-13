import 'package:flutter/material.dart';

/// The BidCar wordmark: a car badge followed by "Bid" in the text colour and
/// "Car" in the brand blue.
class BidCarLogo extends StatelessWidget {
  const BidCarLogo({super.key, this.size = 28});

  /// Height of the wordmark text.
  final double size;

  @override
  Widget build(BuildContext context) {
    // Whole-pixel sizes, so the badge edges render identically on every
    // platform (fractional edges are anti-aliased differently).
    final padding = (size * 0.18).roundToDouble();
    final iconSize = (size * 0.8).roundToDouble();
    final corner = (size * 0.3).roundToDouble();
    final gap = (size * 0.3).roundToDouble();

    final scheme = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      color: scheme.onSurface,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(corner),
          ),
          child: Icon(
            Icons.directions_car_filled_rounded,
            size: iconSize,
            color: scheme.onPrimary,
          ),
        ),
        SizedBox(width: gap),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Bid'),
              TextSpan(
                text: 'Car',
                style: TextStyle(color: scheme.primary),
              ),
            ],
          ),
          style: style,
          semanticsLabel: 'BidCar',
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

/// The BidCar wordmark: a car badge followed by "Bid" in the text colour and
/// "Car" in the brand blue.
class BidCarLogo extends StatelessWidget {
  const BidCarLogo({super.key, this.size = 28});

  /// Height of the wordmark text.
  final double size;

  @override
  Widget build(BuildContext context) {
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
          padding: EdgeInsets.all(size * 0.18),
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(size * 0.3),
          ),
          child: Icon(
            Icons.directions_car_filled_rounded,
            size: size * 0.8,
            color: scheme.onPrimary,
          ),
        ),
        SizedBox(width: size * 0.3),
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

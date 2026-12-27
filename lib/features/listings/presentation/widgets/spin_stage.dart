import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/damage_hotspot.dart';
import '../../domain/entities/listing.dart';
import '../spin/spin_image.dart';
import '../spin/spin_viewer.dart';

/// The 360° tab's viewer: the exterior spin, with a "Step inside" button
/// that dives into the interior spin (and "Step outside" to come back).
class SpinStage extends StatefulWidget {
  const SpinStage({super.key, required this.listing, this.preload = true});

  final Listing listing;

  /// Tests turn photo preloading off (images don't decode in tests).
  final bool preload;

  @override
  State<SpinStage> createState() => _SpinStageState();
}

class _SpinStageState extends State<SpinStage> {
  bool _inside = false;

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final view = _inside ? SpinView.interior : SpinView.exterior;
    final frames = _inside ? listing.interiorFrames : listing.exteriorFrames;

    return Stack(
      children: [
        // AnimatedSwitcher animates between its old and new child whenever
        // the child's key changes: here, exterior <-> interior.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            // Going in, the new view grows from slightly zoomed out, which
            // reads as moving forward into the car.
            child: ScaleTransition(
              scale: Tween(begin: 1.12, end: 1.0).animate(animation),
              child: child,
            ),
          ),
          child: SpinViewer(
            key: ValueKey(view),
            frames: [for (final f in frames) spinImage(f)],
            hotspots: [
              for (final h in listing.hotspots)
                if (h.view == view) h,
            ],
            preload: widget.preload,
          ),
        ),
        if (listing.hasInteriorSpin)
          Positioned(
            top: AppSpacing.sm,
            right: AppSpacing.sm,
            child: FilledButton.tonalIcon(
              key: const Key('spin-step-toggle'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => setState(() => _inside = !_inside),
              icon: Icon(
                _inside
                    ? Icons.directions_car_rounded
                    : Icons.airline_seat_recline_normal_rounded,
                size: 18,
              ),
              label: Text(_inside ? 'Step outside' : 'Step inside'),
            ),
          ),
      ],
    );
  }
}

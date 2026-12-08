import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// A grey placeholder block. Wrap a group of these in [Skeleton] to make them
/// shimmer together.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = AppRadius.sm,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppPalette.of(context).skeletonBase,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Adds the shimmer sweep to its [child]. Set [animate] to false for a still
/// frame (used by golden tests).
class Skeleton extends StatelessWidget {
  const Skeleton({super.key, required this.child, this.animate = true});

  final Widget child;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Shimmer.fromColors(
      baseColor: palette.skeletonBase,
      highlightColor: palette.skeletonHighlight,
      enabled: animate,
      child: child,
    );
  }
}

/// Placeholder shaped like a listing card: photo, title, details and price.
/// The shimmer covers only the grey boxes, so the card itself stays visible.
class ListingCardSkeleton extends StatelessWidget {
  const ListingCardSkeleton({super.key, this.animate = true});

  final bool animate;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Skeleton(
          animate: animate,
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 10,
                child: SkeletonBox(
                  height: double.infinity,
                  radius: AppRadius.md,
                ),
              ),
              AppSpacing.gapMd,
              SkeletonBox(width: 180, height: 18),
              AppSpacing.gapSm,
              SkeletonBox(width: 120, height: 14),
              AppSpacing.gapMd,
              SkeletonBox(width: 140, height: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// A list of [ListingCardSkeleton]s for list screens' loading state.
class ListingListSkeleton extends StatelessWidget {
  const ListingListSkeleton({
    super.key,
    this.itemCount = 3,
    this.animate = true,
  });

  final int itemCount;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      key: const Key('listing-skeleton'),
      physics: const NeverScrollableScrollPhysics(),
      padding: AppSpacing.screen,
      itemCount: itemCount,
      separatorBuilder: (_, _) => AppSpacing.gapLg,
      itemBuilder: (_, _) => ListingCardSkeleton(animate: animate),
    );
  }
}

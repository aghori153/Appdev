import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/listing.dart';
import '../spin/spin_image.dart';
import 'favourite_button.dart';
import 'window_countdown.dart';

/// One car in the search results: cover photo, title, key facts, price and
/// the live top offer.
class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.listing, required this.onTap});

  final Listing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final l = listing;

    return Card(
      key: Key('listing-${l.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Same tag as the detail page's photo: it flies across.
                  Hero(
                    tag: 'cover-${l.id}',
                    child: Image(
                      image: spinImage(l.coverImage),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(
                        color: theme.colorScheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  const Positioned(
                    left: AppSpacing.sm,
                    top: AppSpacing.sm,
                    child: _Pill(icon: Icons.threesixty_rounded, text: '360°'),
                  ),
                  Positioned(
                    right: AppSpacing.xs,
                    top: AppSpacing.xs,
                    child: FavouriteButton(listingId: l.id, onImage: true),
                  ),
                  Positioned(
                    left: AppSpacing.sm,
                    bottom: AppSpacing.sm,
                    child: WindowCountdown(
                      endsAt: l.windowEndsAt,
                      onImage: true,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.title, style: theme.textTheme.titleMedium),
                  AppSpacing.gapXs,
                  Text(
                    '${Formatters.km(l.mileageKm)} · ${l.city} · '
                    '${l.transmission}',
                    style: theme.textTheme.bodySmall,
                  ),
                  AppSpacing.gapMd,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Price shrinks rather than overflowing on narrow
                      // phones or with large system font sizes.
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: AskingPrice(
                            askingPrice: l.askingPrice,
                            previousAskingPrice: l.previousAskingPrice,
                            style: AppTypography.price.copyWith(
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                      AppSpacing.gapSm,
                      Flexible(child: _Findings(count: l.hotspots.length)),
                    ],
                  ),
                  if (l.highestBid != null) ...[
                    AppSpacing.gapSm,
                    Container(
                      key: Key('top-offer-${l.id}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: palette.bid.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        'Top offer ${Formatters.pkrShort(l.highestBid!)} · '
                        '${l.offerCount} ${l.offerCount == 1 ? 'offer' : 'offers'}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: palette.bid,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Inspected · 3 findings", or "No damage found".
class _Findings extends StatelessWidget {
  const _Findings({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final clean = count == 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.verified_rounded,
          size: 16,
          color: clean ? palette.success : theme.colorScheme.primary,
        ),
        AppSpacing.gapXs,
        Flexible(
          child: Text(
            clean
                ? 'No damage found'
                : '$count ${count == 1 ? 'finding' : 'findings'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium,
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: AppSpacing.xs),
            Text(
              text,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

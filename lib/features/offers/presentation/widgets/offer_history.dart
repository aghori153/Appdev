import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/info_button.dart';
import '../../../listings/domain/bidding_window.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../domain/entities/offer.dart';
import '../cubit/offers_cubits.dart';

/// The latest offers on a listing, for buyers. Names are shortened
/// ("Ali K."); the buyer's own offers say "You".
class OfferHistory extends StatelessWidget {
  const OfferHistory({
    super.key,
    required this.listing,
    required this.myId,
    this.limit = 5,
  });

  final Listing listing;
  final String? myId;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<OffersCubit>().state;
    return Column(
      key: const Key('offer-history'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Offers', style: theme.textTheme.titleMedium)),
            const InfoButton(
              title: Explain.biddingTitle,
              points: Explain.bidding,
            ),
          ],
        ),
        switch (state) {
          OffersLoading() => const LinearProgressIndicator(),
          OffersFailure(:final message) => Text(message),
          OffersLoaded(:final offers) when offers.isEmpty => Text(
            listing.isLive
                ? 'No offers yet. Be the first.'
                : 'No offers were made.',
            style: theme.textTheme.bodyMedium,
          ),
          OffersLoaded(:final offers) => Column(
            children: [
              for (final offer in offers.take(limit))
                OfferTile(
                  offer: offer,
                  listing: listing,
                  name: offer.buyerId == myId ? 'You' : offer.shortName,
                ),
              if (offers.length > limit)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    'and ${offers.length - limit} earlier',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        },
      ],
    );
  }
}

/// One offer: who, how much, when, and a badge for where it stands.
class OfferTile extends StatelessWidget {
  const OfferTile({
    super.key,
    required this.offer,
    required this.listing,
    required this.name,
    this.trailing,
  });

  final Offer offer;
  final Listing listing;
  final String name;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final badge = offerBadge(offer, listing);
    return ListTile(
      key: Key('offer-${offer.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(
        Formatters.pkr(offer.amount),
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text('$name · ${Formatters.dateTime(offer.createdAt)}'),
      trailing:
          trailing ??
          (badge == null
              ? null
              : _Badge(text: badge.$1, color: badge.$2(context))),
    );
  }
}

/// Where an offer stands, as a label and a colour, or null for nothing to
/// say. Worked out, not stored:
/// - a pending offer on a sold car lost, even if it was never marked
///   declined (it arrived while the seller was choosing);
/// - an offer from an earlier window expired when the seller renewed;
/// - an offer whose window closed without a sale has expired too.
(String, Color Function(BuildContext))? offerBadge(
  Offer offer,
  Listing listing, {
  DateTime? now,
}) {
  final phase = BiddingWindow.phaseOf(listing, now ?? appClock.now());
  Color muted(BuildContext c) => Theme.of(c).colorScheme.outline;
  if (offer.status == OfferStatus.accepted ||
      listing.acceptedOfferId == offer.id) {
    return ('Accepted', (c) => AppPalette.of(c).success);
  }
  if (offer.status == OfferStatus.withdrawn) return ('Withdrawn', muted);
  if (offer.status == OfferStatus.declined || phase == ListingPhase.sold) {
    return ('Declined', muted);
  }
  if (offer.window < listing.windowNumber ||
      phase == ListingPhase.awaitingRenewal ||
      phase == ListingPhase.needsReinspection ||
      phase == ListingPhase.withdrawn) {
    return ('Expired', muted);
  }
  if (offer.amount == listing.highestBid) {
    return ('Top offer', (c) => AppPalette.of(c).bid);
  }
  return null;
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.sm)),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

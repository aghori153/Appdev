import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/rupee_input_formatter.dart';
import '../../../../core/widgets/error_banner.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../bidding/domain/entities/bidding.dart';
import '../../../bidding/presentation/cubit/bidding_cubits.dart';
import '../../../bidding/presentation/widgets/bid_choice.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../../listings/presentation/cubit/listing_detail_cubit.dart';
import '../../domain/entities/offer.dart';
import '../../domain/offer_rules.dart';
import '../cubit/offers_cubits.dart';

/// Opens the offer sheet and returns the placed offer, or null if the
/// buyer closed it. The sheet follows the listing live through
/// [ListingDetailCubit], so a rival offer while it's open raises the
/// minimum straight away.
Future<Offer?> showOfferSheet(BuildContext context, {required AppUser buyer}) {
  final detail = context.read<ListingDetailCubit>();
  return showModalBottomSheet<Offer>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => MultiBlocProvider(
      providers: [
        BlocProvider.value(value: detail),
        BlocProvider(create: (_) => sl<PlaceOfferCubit>()),
        // The buyer's wallet and bids: an offer needs a bid (single car or
        // group) with its deposit held.
        BlocProvider(create: (_) => sl<MyBidsCubit>()..start(buyer.uid)),
      ],
      child: OfferSheet(buyer: buyer),
    ),
  );
}

class OfferSheet extends StatefulWidget {
  const OfferSheet({super.key, required this.buyer});

  final AppUser buyer;

  @override
  State<OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends State<OfferSheet> {
  final _amount = TextEditingController();
  bool _reviewing = false;
  bool _typed = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  int? get _value => RupeeInputFormatter.parse(_amount.text);

  void _set(int rupees) {
    final text = RupeeInputFormatter.format(rupees);
    _amount.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() => _typed = true);
  }

  /// Suggested amounts: just enough to lead, or a bit more to put others
  /// off. With no offers yet, close to the asking price.
  static List<int> _suggestions(Listing l) {
    final top = l.highestBid;
    final List<int> raw;
    if (top == null) {
      int near(double share) => (l.askingPrice * share / 10000).round() * 10000;
      raw = [near(0.9), near(0.95), l.askingPrice];
    } else {
      raw = [OfferRules.minimumOffer(l), top + 50000, top + 100000];
    }
    final min = OfferRules.minimumOffer(l);
    return {
      for (final r in raw)
        if (r >= min) r,
    }.toList()..sort();
  }

  @override
  Widget build(BuildContext context) {
    final detail = context.watch<ListingDetailCubit>().state;
    if (detail is! ListingDetailLoaded) return const SizedBox(height: 200);
    final listing = detail.listing;

    return BlocConsumer<PlaceOfferCubit, PlaceOfferState>(
      listener: (context, state) {
        if (state is PlaceOfferSent) Navigator.of(context).pop(state.offer);
        if (state is PlaceOfferFailure) setState(() => _reviewing = false);
      },
      builder: (context, state) {
        final bidState = context.watch<MyBidsCubit>().state;
        final bid = bidState.bidFor(listing.id);
        final value = _value;
        final problem = value == null
            ? null
            : OfferRules.check(
                listing: listing,
                buyerId: widget.buyer.uid,
                amount: value,
                now: appClock.now(),
              );
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
          ),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: bidState.loading
                ? const SizedBox(
                    height: 160,
                    child: Center(child: CircularProgressIndicator()),
                  )
                : bid == null
                // First, how to bid: on this car alone or in a group.
                ? BidChoice(listing: listing)
                : _reviewing
                ? _Review(
                    listing: listing,
                    amount: value!,
                    problem: problem,
                    sending: state is PlaceOfferSending,
                    onEdit: () => setState(() => _reviewing = false),
                    onSend: () => context.read<PlaceOfferCubit>().place(
                      listingId: listing.id,
                      buyer: widget.buyer,
                      amount: value,
                    ),
                  )
                : _entry(context, listing, state, problem, bid),
          ),
        );
      },
    );
  }

  Widget _entry(
    BuildContext context,
    Listing listing,
    PlaceOfferState state,
    String? problem,
    Bid bid,
  ) {
    final theme = Theme.of(context);
    final top = listing.highestBid;
    final min = OfferRules.minimumOffer(listing);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Make an offer', style: theme.textTheme.titleLarge),
        Text(listing.title, style: theme.textTheme.bodyMedium),
        AppSpacing.gapSm,
        Align(
          alignment: Alignment.centerLeft,
          child: Chip(
            key: const Key('offer-bid-chip'),
            avatar: Icon(
              bid.isGroup
                  ? Icons.layers_outlined
                  : Icons.directions_car_outlined,
              size: 18,
            ),
            label: Text(
              bid.isGroup
                  ? 'In your group · priority ${bid.priorityOf(listing.id)}'
                  : 'Single offer · deposit ${Formatters.pkrShort(bid.deposit)}',
            ),
            visualDensity: VisualDensity.compact,
          ),
        ),
        AppSpacing.gapMd,
        if (state is PlaceOfferFailure) ...[
          ErrorBanner(message: state.message),
          AppSpacing.gapMd,
        ],
        Row(
          children: [
            Expanded(
              child: _Figure(
                label: top == null ? 'Asking price' : 'Top offer',
                value: Formatters.pkr(top ?? listing.askingPrice),
                highlight: top != null,
              ),
            ),
            Expanded(
              child: _Figure(
                label: 'Your offer from',
                value: Formatters.pkr(min),
                key: const Key('offer-minimum'),
              ),
            ),
          ],
        ),
        AppSpacing.gapLg,
        TextField(
          key: const Key('offer-amount'),
          controller: _amount,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [RupeeInputFormatter()],
          style: AppTypography.price,
          decoration: InputDecoration(
            prefixText: 'Rs ',
            labelText: 'Your offer',
            errorText: _typed ? problem : null,
            errorMaxLines: 2,
          ),
          onChanged: (_) => setState(() => _typed = true),
        ),
        AppSpacing.gapMd,
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final amount in _suggestions(listing))
              ActionChip(
                key: Key('offer-suggest-$amount'),
                label: Text(Formatters.pkrShort(amount)),
                onPressed: () => _set(amount),
              ),
          ],
        ),
        AppSpacing.gapLg,
        FilledButton(
          key: const Key('review-offer'),
          onPressed: _value != null && problem == null
              ? () {
                  HapticFeedback.selectionClick();
                  context.read<PlaceOfferCubit>().reset();
                  setState(() => _reviewing = true);
                }
              : null,
          child: const Text('Review offer'),
        ),
      ],
    );
  }
}

/// The confirm step: the exact amount, once more, before it's sent.
class _Review extends StatelessWidget {
  const _Review({
    required this.listing,
    required this.amount,
    required this.problem,
    required this.sending,
    required this.onEdit,
    required this.onSend,
  });

  final Listing listing;
  final int amount;

  /// Set if the top offer changed while reviewing and this one no longer
  /// beats it.
  final String? problem;
  final bool sending;
  final VoidCallback onEdit;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      key: const Key('offer-review'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text("You're offering", style: theme.textTheme.titleMedium),
        AppSpacing.gapXs,
        Text(
          Formatters.pkr(amount),
          key: const Key('offer-review-amount'),
          style: AppTypography.price.copyWith(
            fontSize: 32,
            color: AppPalette.of(context).bid,
          ),
        ),
        Text('for the ${listing.title}', style: theme.textTheme.bodyMedium),
        AppSpacing.gapLg,
        if (problem != null) ...[
          ErrorBanner(message: 'The top offer just changed. $problem'),
          AppSpacing.gapMd,
        ],
        Text(
          "Offers can't be withdrawn. If the seller accepts yours, BidCar "
          'puts you in touch to arrange payment and handover.',
          style: theme.textTheme.bodySmall,
        ),
        AppSpacing.gapLg,
        FilledButton(
          key: const Key('send-offer'),
          onPressed: sending || problem != null ? null : onSend,
          child: sending
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Send offer'),
        ),
        TextButton(
          onPressed: sending ? null : onEdit,
          child: const Text('Change amount'),
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    super.key,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelSmall),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            color: highlight ? AppPalette.of(context).bid : null,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/rupee_input_formatter.dart';
import '../../../../core/widgets/error_banner.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../domain/bidding_window.dart';
import '../../domain/entities/listing.dart';
import '../widgets/window_countdown.dart';
import 'seller_actions_cubit.dart';

/// Opens the renew sheet. Returns the message to show once bidding is open
/// again, or null if the seller closed the sheet.
Future<String?> showRenewSheet(
  BuildContext context, {
  required Listing listing,
  required AppUser seller,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider(
      create: (_) => sl<SellerActionsCubit>(),
      child: RenewSheet(listing: listing, seller: seller),
    ),
  );
}

/// Asks the seller to confirm a re-inspection, then requests it. Returns
/// the message to show, or null if they cancelled.
Future<String?> confirmReinspection(
  BuildContext context, {
  required Listing listing,
  required AppUser seller,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => BlocProvider(
      create: (_) => sl<SellerActionsCubit>(),
      child: _ReinspectDialog(listing: listing, seller: seller),
    ),
  );
}

class RenewSheet extends StatefulWidget {
  const RenewSheet({super.key, required this.listing, required this.seller});

  final Listing listing;
  final AppUser seller;

  @override
  State<RenewSheet> createState() => _RenewSheetState();
}

class _RenewSheetState extends State<RenewSheet> {
  late final _price = TextEditingController(
    text: RupeeInputFormatter.format(widget.listing.askingPrice),
  );

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  String? get _priceProblem {
    final value = RupeeInputFormatter.parse(_price.text);
    if (value == null || value < 100000) {
      return 'Enter the full price in rupees';
    }
    if (value > widget.listing.askingPrice) {
      return 'You can keep or lower the price, not raise it';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = widget.listing;
    final left = BiddingWindow.renewalsLeft(l);
    final top = l.highestBid;
    return BlocConsumer<SellerActionsCubit, SellerActionState>(
      listener: (context, state) {
        if (state is SellerActionDone) Navigator.of(context).pop(state.message);
      },
      builder: (context, state) {
        final busy = state is SellerActionBusy;
        final problem = _priceProblem;
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.autorenew_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  AppSpacing.gapSm,
                  Text('Renew bidding', style: theme.textTheme.titleLarge),
                ],
              ),
              AppSpacing.gapSm,
              Text(
                'Opens bidding on your ${l.title} for 7 more days. '
                'Free renewal ${BiddingWindow.freeRenewals - left + 1} of '
                '${BiddingWindow.freeRenewals}.',
                key: const Key('renew-count'),
                style: theme.textTheme.bodyMedium,
              ),
              AppSpacing.gapMd,
              if (state is SellerActionFailure) ...[
                ErrorBanner(message: state.message),
                AppSpacing.gapMd,
              ],
              _Hint(
                icon: Icons.lightbulb_outline_rounded,
                text: top == null
                    ? 'No offers came in. A lower price often brings buyers.'
                    : 'The top offer was ${Formatters.pkr(top)}, below what '
                          'you asked. Meeting buyers closer can help.',
              ),
              AppSpacing.gapMd,
              TextField(
                key: const Key('renew-price'),
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [RupeeInputFormatter()],
                decoration: InputDecoration(
                  labelText: 'Asking price',
                  prefixText: 'Rs ',
                  helperText: 'Keep it, or lower it to attract more offers',
                  errorText: problem,
                ),
                onChanged: (_) => setState(() {}),
              ),
              AppSpacing.gapLg,
              FilledButton.icon(
                key: const Key('confirm-renew'),
                onPressed: busy || problem != null
                    ? null
                    : () => context.read<SellerActionsCubit>().renew(
                        listing: l,
                        seller: widget.seller,
                        newAskingPrice: RupeeInputFormatter.parse(_price.text),
                      ),
                icon: busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow_rounded),
                label: const Text('Open bidding for 7 days'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ReinspectDialog extends StatelessWidget {
  const _ReinspectDialog({required this.listing, required this.seller});

  final Listing listing;
  final AppUser seller;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SellerActionsCubit, SellerActionState>(
      listener: (context, state) {
        if (state is SellerActionDone) Navigator.of(context).pop(state.message);
      },
      builder: (context, state) {
        final busy = state is SellerActionBusy;
        return AlertDialog(
          icon: const Icon(Icons.fact_check_outlined),
          title: const Text('Time for a fresh inspection'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "You've used all 3 free renewals. A month on, the car's "
                'mileage and condition may have changed, so an inspector '
                'will photograph it again. Your current listing comes off '
                'BidCar until the new one is live.',
              ),
              if (state is SellerActionFailure) ...[
                AppSpacing.gapMd,
                ErrorBanner(message: state.message),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(context),
              child: const Text('Not now'),
            ),
            FilledButton(
              key: const Key('confirm-reinspect'),
              style: AppTheme.compactButton,
              onPressed: busy
                  ? null
                  : () => context.read<SellerActionsCubit>().reinspect(
                      listing: listing,
                      seller: seller,
                    ),
              child: busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Request re-inspection'),
            ),
          ],
        );
      },
    );
  }
}

/// For the seller: where their car stands in the bidding cycle and the one
/// thing to do next. Shown on their listing and in "My listings".
class SellerWindowStatus extends StatelessWidget {
  const SellerWindowStatus({
    super.key,
    required this.listing,
    required this.seller,
    required this.onSeeOffers,
    this.showOffersButton = true,
  });

  final Listing listing;
  final AppUser seller;
  final VoidCallback onSeeOffers;

  /// Off on the listing page, whose bottom bar already has the offers
  /// button.
  final bool showOffersButton;

  Future<void> _run(
    BuildContext context,
    Future<String?> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await action();
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = listing;
    final phase = BiddingWindow.phaseOf(l, appClock.now());
    final (icon, title, detail, action) = switch (phase) {
      ListingPhase.open => (
        Icons.gavel_rounded,
        'Bidding open · window ${l.windowNumber} of ${BiddingWindow.maxWindows}',
        null,
        l.offerCount == 0 || !showOffersButton
            ? null
            : _Action('See offers (${l.offerCount})', onSeeOffers),
      ),
      ListingPhase.deciding => (
        Icons.how_to_vote_outlined,
        'Bidding closed with good offers',
        'Choose one by ${Formatters.dateTime(BiddingWindow.decideBy(l))}, '
            'or renew to keep going.',
        showOffersButton ? _Action('Choose an offer', onSeeOffers) : null,
      ),
      ListingPhase.awaitingRenewal => (
        Icons.autorenew_rounded,
        'Bidding closed',
        l.highestBid == null
            ? 'No offers this time. Renew for free to try again.'
            : 'No offer came close enough to your price. Renew for free.',
        _Action(
          'Renew bidding',
          () => _run(
            context,
            () => showRenewSheet(context, listing: l, seller: seller),
          ),
          key: const Key('renew-bidding'),
        ),
      ),
      ListingPhase.needsReinspection => (
        Icons.fact_check_outlined,
        'Free renewals used',
        'Ask for a fresh inspection to list the car again.',
        _Action(
          'Re-inspect',
          () => _run(
            context,
            () => confirmReinspection(context, listing: l, seller: seller),
          ),
          key: const Key('request-reinspection'),
        ),
      ),
      ListingPhase.reserved => (
        Icons.hourglass_top_rounded,
        'Offer accepted · buyer deciding',
        'They have until ${Formatters.dateTime(l.reservedUntil!)} to confirm. '
            "If they don't answer, the car is theirs.",
        null,
      ),
      ListingPhase.sold => (
        Icons.verified_rounded,
        'Sold',
        'BidCar will put you in touch with the buyer.',
        showOffersButton ? _Action('See offers', onSeeOffers) : null,
      ),
      ListingPhase.withdrawn when l.takenDownReason != null => (
        Icons.gpp_bad_outlined,
        'Taken down by BidCar',
        'Reason: ${l.takenDownReason}',
        null,
      ),
      ListingPhase.withdrawn => (
        Icons.archive_outlined,
        'Replaced by a re-inspection',
        null,
        null,
      ),
    };

    final theme = Theme.of(context);
    return Container(
      key: const Key('seller-window-status'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: AppRadius.card,
      ),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          AppSpacing.gapMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                if (phase == ListingPhase.open)
                  WindowCountdown(endsAt: l.windowEndsAt),
                if (detail != null)
                  Text(detail, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (action != null) ...[
            AppSpacing.gapSm,
            FilledButton.tonal(
              key: action.key,
              style: AppTheme.compactButton,
              onPressed: action.onPressed,
              child: Text(action.label),
            ),
          ],
        ],
      ),
    );
  }
}

class _Action {
  const _Action(this.label, this.onPressed, {this.key});

  final String label;
  final VoidCallback onPressed;
  final Key? key;
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppPalette.of(context).warning.withValues(alpha: 0.12),
        borderRadius: AppRadius.card,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppPalette.of(context).warning),
          AppSpacing.gapSm,
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

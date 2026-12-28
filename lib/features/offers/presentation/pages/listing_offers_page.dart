import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../listings/domain/bidding_window.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../../listings/presentation/cubit/listing_detail_cubit.dart';
import '../../domain/entities/offer.dart';
import '../cubit/offers_cubits.dart';
import '../widgets/offer_history.dart';

/// The seller's view of every offer on their car, with full names and an
/// Accept button.
class ListingOffersPage extends StatelessWidget {
  const ListingOffersPage({super.key, required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<ListingDetailCubit>()..watch(listingId)),
        BlocProvider(create: (_) => sl<OffersCubit>()..watch(listingId)),
        BlocProvider(create: (_) => sl<AcceptOfferCubit>()),
      ],
      child: const _OffersView(),
    );
  }
}

class _OffersView extends StatelessWidget {
  const _OffersView();

  Future<void> _confirm(
    BuildContext context,
    Offer offer,
    Listing listing,
    AppUser seller,
  ) async {
    final cubit = context.read<AcceptOfferCubit>();
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Sell to ${offer.buyerName}?'),
        content: Text(
          'You accept ${Formatters.pkr(offer.amount)} for the '
          '${listing.title}. Every other offer will be declined and the car '
          "comes off BidCar. This can't be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-accept'),
            style: AppTheme.compactButton,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Accept and sell'),
          ),
        ],
      ),
    );
    if (yes ?? false) await cubit.accept(offer: offer, seller: seller);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthCubit>().state;
    final me = auth is Authenticated ? auth.user : null;
    final detail = context.watch<ListingDetailCubit>().state;
    final offers = context.watch<OffersCubit>().state;
    final accepting = context.watch<AcceptOfferCubit>().state.acceptingId;

    return BlocListener<AcceptOfferCubit, AcceptOfferState>(
      listener: (context, state) {
        final messenger = ScaffoldMessenger.of(context);
        if (state.accepted != null) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                'Sold to ${state.accepted!.buyerName}. BidCar will put you '
                'in touch.',
              ),
            ),
          );
        } else if (state.error != null) {
          messenger.showSnackBar(SnackBar(content: Text(state.error!)));
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Offers')),
        body: switch ((detail, offers)) {
          (ListingDetailFailure(:final message), _) ||
          (_, OffersFailure(:final message)) => ErrorView(message: message),
          (ListingDetailNotFound(), _) => const EmptyView(
            icon: Icons.car_crash_outlined,
            title: 'This car is no longer listed',
          ),
          (ListingDetailLoaded(:final listing), OffersLoaded(:final offers)) =>
            _list(context, listing, offers, me, accepting),
          _ => const LoadingView(),
        },
      ),
    );
  }

  Widget _list(
    BuildContext context,
    Listing listing,
    List<Offer> offers,
    AppUser? me,
    String? accepting,
  ) {
    final theme = Theme.of(context);
    final isSeller = me != null && me.uid == listing.sellerId;
    final canAccept = BiddingWindow.canAccept(listing, appClock.now());
    return ListView(
      padding: AppSpacing.screen,
      children: [
        Text(listing.title, style: theme.textTheme.titleLarge),
        Text(
          listing.isLive
              ? 'Asking ${Formatters.pkr(listing.askingPrice)} · '
                    '${listing.offerCount} '
                    '${listing.offerCount == 1 ? 'offer' : 'offers'} this window'
              : 'Sold',
          style: theme.textTheme.bodyMedium,
        ),
        if (isSeller &&
            BiddingWindow.phaseOf(listing, appClock.now()) ==
                ListingPhase.deciding) ...[
          AppSpacing.gapSm,
          Text(
            'Bidding has closed. Accept an offer by '
            '${Formatters.dateTime(BiddingWindow.decideBy(listing))}.',
            key: const Key('decide-by'),
            style: theme.textTheme.bodySmall,
          ),
        ],
        AppSpacing.gapLg,
        if (offers.isEmpty)
          const EmptyView(
            icon: Icons.hourglass_empty,
            title: 'No offers yet',
            message: 'Offers from buyers appear here the moment they arrive.',
          ),
        for (final offer in offers)
          OfferTile(
            offer: offer,
            listing: listing,
            name: offer.buyerName,
            trailing:
                isSeller &&
                    canAccept &&
                    offer.status == OfferStatus.pending &&
                    offer.window == listing.windowNumber
                ? FilledButton.tonal(
                    key: Key('accept-${offer.id}'),
                    style: AppTheme.compactButton,
                    onPressed: accepting != null
                        ? null
                        : () => _confirm(context, offer, listing, me),
                    child: accepting == offer.id
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Accept'),
                  )
                : null,
          ),
      ],
    );
  }
}

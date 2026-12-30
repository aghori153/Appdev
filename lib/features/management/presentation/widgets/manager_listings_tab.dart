import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../listings/domain/bidding_window.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../../listings/presentation/bloc/listings_bloc.dart';
import '../../../listings/presentation/spin/spin_image.dart';
import '../cubit/management_cubits.dart';
import 'manager_dialogs.dart';

/// Every live car, newest first, including ones whose bidding has closed
/// (members' search hides those).
class ManagerListingsTab extends StatelessWidget {
  const ManagerListingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ListingsBloc>().state;
    return switch (state.status) {
      ListingsStatus.loading => const LoadingView(),
      ListingsStatus.failure => ErrorView(
        message: state.errorMessage ?? 'Could not load cars.',
        onRetry: () =>
            context.read<ListingsBloc>().add(const ListingsRetried()),
      ),
      ListingsStatus.loaded when state.isEmptyMarket => const EmptyView(
        icon: Icons.directions_car_outlined,
        title: 'No live listings',
        message: 'Cars appear here once an inspector publishes them.',
      ),
      ListingsStatus.loaded => _list(
        [...state.all]..sort((a, b) => b.publishedAt.compareTo(a.publishedAt)),
      ),
    };
  }

  Widget _list(List<Listing> cars) => ListView.separated(
    padding: AppSpacing.screen,
    itemCount: cars.length,
    separatorBuilder: (_, _) => AppSpacing.gapSm,
    itemBuilder: (_, i) => _CarRow(listing: cars[i]),
  );
}

class _CarRow extends StatelessWidget {
  const _CarRow({required this.listing});

  final Listing listing;

  Future<void> _takeDown(BuildContext context) async {
    final actions = context.read<ManagerActionsCubit>();
    final reason = await askReason(
      context,
      title: 'Take down this car?',
      message:
          'The ${listing.title} leaves BidCar for good and its buyers get '
          'their deposits back. The seller will see the reason.',
      action: 'Take down',
    );
    if (reason != null) {
      await actions.takeDown(listing.id, listing.title, reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = listing;
    final busy = context.watch<ManagerActionsCubit>().state.busyId != null;
    // Someone has 24 hours to take it, so it can't be pulled from under
    // them (the rules refuse it too).
    final held = l.reservedUntil != null;
    final status = switch (BiddingWindow.phaseOf(l, appClock.now())) {
      ListingPhase.open => 'Bidding open',
      ListingPhase.reserved => 'Buyer deciding',
      ListingPhase.deciding => 'Seller deciding',
      ListingPhase.awaitingRenewal => 'Closed, can be renewed',
      ListingPhase.needsReinspection => 'Needs re-inspection',
      ListingPhase.sold => 'Sold',
      ListingPhase.withdrawn => 'Off BidCar',
    };
    return Card(
      key: Key('car-${l.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.listing(l.id)),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadius.sm),
                ),
                child: SizedBox(
                  width: 72,
                  height: 54,
                  child: l.exteriorFrames.isEmpty
                      ? const Icon(Icons.directions_car_outlined)
                      : Image(
                          image: spinImage(l.coverImage),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.directions_car_outlined),
                        ),
                ),
              ),
              AppSpacing.gapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.title, style: theme.textTheme.titleSmall),
                    Text(
                      '${Formatters.pkrShort(l.askingPrice)} · ${l.city}',
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      '$status · ${l.offerCount} '
                      '${l.offerCount == 1 ? 'offer' : 'offers'}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              TextButton(
                key: Key('take-down-${l.id}'),
                onPressed: busy || held ? null : () => _takeDown(context),
                child: const Text('Take down'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

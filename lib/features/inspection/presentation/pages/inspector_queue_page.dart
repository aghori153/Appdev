import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/widgets/account_button.dart';
import '../../../listings/data/datasources/listings_remote_data_source.dart';
import '../../../listings/data/demo_listings.dart';
import '../../../offers/data/datasources/offers_remote_data_source.dart';
import '../../../offers/domain/entities/offer.dart';
import '../../domain/entities/inspection_request.dart';
import '../../domain/usecases/inspection_usecases.dart';
import '../cubit/request_actions_cubits.dart';
import '../cubit/requests_cubit.dart';
import '../widgets/request_card.dart';

/// Whether inspectors see the "Load demo listings" button. On unless the
/// build turns it off.
const demoToolsEnabled = bool.fromEnvironment('DEMO_TOOLS', defaultValue: true);

/// Inspector's home: requests waiting for an inspector, oldest first.
class InspectorQueuePage extends StatelessWidget {
  const InspectorQueuePage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              RequestsCubit.queue(sl<WatchInspectionQueue>())..start(),
        ),
        BlocProvider(create: (_) => sl<ClaimCubit>()),
      ],
      child: const _QueueView(),
    );
  }
}

class _QueueView extends StatelessWidget {
  const _QueueView();

  /// Publishes the six bundled demo cars and their offers, so search,
  /// detail and bidding can be tried before real inspections exist.
  Future<void> _loadDemoListings(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final remote = sl<ListingsRemoteDataSource>();
      final offers = sl<OffersRemoteDataSource>();
      for (final listing in DemoListings.all) {
        await remote.put(listing);
        // The offers behind each demo car's top offer.
        final demo = DemoListings.offersFor(listing);
        for (var i = 0; i < demo.length; i++) {
          await offers.putOffer(
            Offer(
              id: 'demo-offer-$i',
              listingId: listing.id,
              buyerId: demo[i].buyerId,
              buyerName: demo[i].buyerName,
              amount: demo[i].amount,
              createdAt: demo[i].at,
            ),
          );
        }
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('${DemoListings.all.length} demo listings published'),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not publish demo listings: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthCubit>().state;
    final me = auth is Authenticated ? auth.user : null;
    final state = context.watch<RequestsCubit>().state;
    final claiming = context.watch<ClaimCubit>().state.claimingId;

    return BlocListener<ClaimCubit, ClaimState>(
      listener: (context, claim) {
        final claimed = claim.claimed;
        if (claimed != null) {
          context.read<ClaimCubit>().acknowledge();
          context.push(AppRoutes.inspect(claimed.id));
        } else if (claim.error != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(claim.error!)));
          context.read<ClaimCubit>().acknowledge();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Inspection queue'),
          actions: [
            // Shown in release builds too, so the demo works on a phone.
            // Build with --dart-define=DEMO_TOOLS=false to hide it.
            if (demoToolsEnabled)
              IconButton(
                key: const Key('load-demo-listings'),
                tooltip: 'Load demo listings',
                icon: const Icon(Icons.auto_awesome_motion_outlined),
                onPressed: () => _loadDemoListings(context),
              ),
            const AccountButton(),
          ],
        ),
        body: switch (state) {
          RequestsLoading() => const LoadingView(),
          RequestsFailure(:final message) => ErrorView(
            title: "Couldn't load the queue",
            message: message,
            onRetry: context.read<RequestsCubit>().start,
          ),
          RequestsLoaded(:final requests) when requests.isEmpty =>
            const EmptyView(
              icon: Icons.assignment_outlined,
              title: 'No pending requests',
              message: 'New inspection requests from members will appear here.',
            ),
          RequestsLoaded(:final requests) => ListView.separated(
            padding: AppSpacing.screen,
            itemCount: requests.length,
            separatorBuilder: (_, _) => AppSpacing.gapMd,
            itemBuilder: (context, i) => _QueueCard(
              request: requests[i],
              me: me,
              claiming: claiming == requests[i].id,
            ),
          ),
        },
      ),
    );
  }
}

class _QueueCard extends StatelessWidget {
  const _QueueCard({
    required this.request,
    required this.me,
    required this.claiming,
  });

  final InspectionRequest request;
  final AppUser? me;
  final bool claiming;

  @override
  Widget build(BuildContext context) {
    final mine = request.inspectorId != null && request.inspectorId == me?.uid;
    final taken = request.inspectorId != null && !mine;
    final assigned = request.status == InspectionStatus.pending;
    final car = request.car;
    return RequestCard(
      key: Key('queue-${request.id}'),
      request: request,
      // Still "pending" with an inspector's name: a manager assigned it and
      // the inspection hasn't started.
      statusText: switch ((mine, taken, assigned)) {
        (true, _, true) => 'Assigned to you',
        (true, _, false) => "You're inspecting",
        (_, true, true) =>
          'Assigned to ${request.inspectorName ?? 'someone else'}',
        (_, true, false) =>
          '${request.inspectorName ?? 'Someone'} is inspecting',
        _ => null,
      },
      details: [
        '${request.sellerName} · ${car.phone}',
        car.address,
        if (car.notes.isNotEmpty) '"${car.notes}"',
      ],
      action: taken
          ? null
          : FilledButton.tonal(
              key: Key('claim-${request.id}'),
              style: AppTheme.compactButton,
              onPressed: me == null || claiming
                  ? null
                  : () => context.read<ClaimCubit>().claim(
                      request: request,
                      inspector: me!,
                    ),
              child: claiming
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      mine && !assigned
                          ? 'Continue inspection'
                          : 'Start inspection',
                    ),
            ),
    );
  }
}

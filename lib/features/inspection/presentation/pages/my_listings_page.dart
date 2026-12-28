import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/inspection_request.dart';
import '../../domain/usecases/inspection_usecases.dart';
import '../cubit/requests_cubit.dart';
import '../widgets/request_card.dart';

/// "Post a listing" leads here: the member's own cars, from inspection
/// request to published listing.
class MyListingsPage extends StatelessWidget {
  const MyListingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthCubit>().state;
    final uid = auth is Authenticated ? auth.user.uid : '';
    return BlocProvider(
      create: (_) => RequestsCubit.mine(sl<WatchMyRequests>(), uid)..start(),
      child: const _MyListingsView(),
    );
  }
}

class _MyListingsView extends StatelessWidget {
  const _MyListingsView();

  void _request(BuildContext context) =>
      context.push(AppRoutes.requestInspection);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RequestsCubit>().state;
    final hasRequests = state is RequestsLoaded && state.requests.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('My listings')),
      floatingActionButton: hasRequests
          ? FloatingActionButton.extended(
              key: const Key('request-inspection-fab'),
              onPressed: () => _request(context),
              icon: const Icon(Icons.add),
              label: const Text('Request inspection'),
            )
          : null,
      body: switch (state) {
        RequestsLoading() => const LoadingView(),
        RequestsFailure(:final message) => ErrorView(
          title: "Couldn't load your listings",
          message: message,
          onRetry: context.read<RequestsCubit>().start,
        ),
        RequestsLoaded(:final requests) when requests.isEmpty => EmptyView(
          icon: Icons.fact_check_outlined,
          title: 'No listings yet',
          message:
              'Request an inspection and our inspector will photograph '
              'your car in 360° and publish it for buyers.',
          actionLabel: 'Request inspection',
          onAction: () => _request(context),
        ),
        RequestsLoaded(:final requests) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            96, // Room for the button.
          ),
          itemCount: requests.length,
          separatorBuilder: (_, _) => AppSpacing.gapMd,
          itemBuilder: (context, i) => _MemberRequestCard(request: requests[i]),
        ),
      },
    );
  }
}

class _MemberRequestCard extends StatelessWidget {
  const _MemberRequestCard({required this.request});

  final InspectionRequest request;

  @override
  Widget build(BuildContext context) {
    final published = request.status == InspectionStatus.published;
    return RequestCard(
      key: Key('request-${request.id}'),
      request: request,
      details: [
        switch (request.status) {
          InspectionStatus.pending =>
            'An inspector will call you on ${request.car.phone} to set a time.',
          InspectionStatus.inProgress =>
            '${request.inspectorName ?? 'An inspector'} is photographing '
                'your car.',
          InspectionStatus.published => 'Buyers can see your car. Tap to view.',
        },
      ],
      onTap: published
          ? () => context.push(AppRoutes.listing(request.listingId))
          : null,
    );
  }
}

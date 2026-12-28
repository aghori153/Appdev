import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/error_banner.dart';
import '../../../../core/widgets/one_time_tip.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../../listings/presentation/cubit/favourites_cubit.dart';
import '../../../listings/presentation/spin/spin_image.dart';
import '../../../listings/presentation/widgets/window_countdown.dart';
import '../../domain/bid_rules.dart';
import '../cubit/bidding_cubits.dart';
import '../cubit/group_builder_cubit.dart';

/// Pick 2 or 3 cars, drag them into the order you want them, hold one
/// deposit. Starts with the car the buyer came from; the others come from
/// their saved cars.
class GroupBuilderPage extends StatelessWidget {
  const GroupBuilderPage({super.key, required this.startId});

  final String startId;

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthCubit>().state;
    final uid = auth is Authenticated ? auth.user.uid : '';
    final favourites = context.read<FavouritesCubit>().state;
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<MyBidsCubit>()..start(uid)),
        BlocProvider(create: (_) => sl<GroupBuilderCubit>()),
      ],
      child: BlocListener<MyBidsCubit, MyBidsState>(
        // Load the choices once the buyer's bids are known, so cars
        // already in a bid are left out.
        listenWhen: (previous, current) => previous.loading && !current.loading,
        listener: (context, bids) => context.read<GroupBuilderCubit>().load(
          startId: startId,
          buyerId: uid,
          favouriteIds: favourites,
          activeBids: bids.active,
        ),
        child: const _GroupBuilderView(),
      ),
    );
  }
}

class _GroupBuilderView extends StatelessWidget {
  const _GroupBuilderView();

  Future<void> _create(BuildContext context, GroupBuilderState state) async {
    final bids = context.read<MyBidsCubit>();
    final navigator = Navigator.of(context);
    var ids = state.selected;
    if (ids.length == 1) {
      // One car isn't a group: offer to make it a single offer instead.
      final single = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.layers_outlined),
          title: const Text('Groups are for 2–3 cars'),
          content: const Text(
            'You picked one car. Make this a single offer instead? It works '
            'the same, with its own deposit.',
          ),
          actions: [
            TextButton(
              key: const Key('pick-more'),
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Pick more cars'),
            ),
            FilledButton(
              key: const Key('make-single'),
              style: AppTheme.compactButton,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Make a single offer'),
            ),
          ],
        ),
      );
      if (single != true) return;
      ids = [ids.single];
    }
    if (await bids.createBid(ids)) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bids = context.watch<MyBidsCubit>().state;
    final state = context.watch<GroupBuilderCubit>().state;
    final cubit = context.read<GroupBuilderCubit>();

    return BlocListener<GroupBuilderCubit, GroupBuilderState>(
      listenWhen: (p, c) => c.notice != null && p.notice != c.notice,
      listener: (context, s) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.notice!)));
        cubit.clearNotice();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Make a group')),
        body: state.loading
            ? const LoadingView()
            : ListView(
                padding: AppSpacing.screen,
                children: [
                  _Explainer(theme: theme),
                  const OneTimeTip(
                    id: 'group',
                    icon: Icons.drag_indicator_rounded,
                    text:
                        'Drag the handle on the right to put the car you want '
                        'most at the top.',
                    padding: EdgeInsets.only(top: AppSpacing.md),
                  ),
                  if (bids.error != null) ...[
                    AppSpacing.gapMd,
                    ErrorBanner(message: bids.error!),
                  ],
                  AppSpacing.gapLg,
                  Row(
                    children: [
                      Icon(
                        Icons.format_list_numbered_rounded,
                        color: theme.colorScheme.primary,
                      ),
                      AppSpacing.gapSm,
                      Expanded(
                        child: Text(
                          'Your order',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    state.selected.length > 1
                        ? 'Drag the handle to change which car you want most.'
                        : 'Tick 1 or 2 more cars below.',
                    style: theme.textTheme.bodySmall,
                  ),
                  AppSpacing.gapSm,
                  ReorderableListView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    onReorderItem: cubit.reorder,
                    children: [
                      for (final (i, car) in state.selectedCars.indexed)
                        _CarRow(
                          key: ValueKey('chosen-${car.id}'),
                          car: car,
                          leading: CircleAvatar(
                            radius: 14,
                            child: Text('${i + 1}'),
                          ),
                          trailing: ReorderableDragStartListener(
                            index: i,
                            child: const Padding(
                              padding: EdgeInsets.all(AppSpacing.sm),
                              child: Icon(Icons.drag_handle_rounded),
                            ),
                          ),
                          onTap: () => cubit.toggle(car.id),
                        ),
                    ],
                  ),
                  const Divider(height: AppSpacing.xxl),
                  Row(
                    children: [
                      Icon(
                        Icons.favorite_rounded,
                        color: theme.colorScheme.error,
                        size: 20,
                      ),
                      AppSpacing.gapSm,
                      Expanded(
                        child: Text(
                          'Add from your saved cars',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.gapSm,
                  if (state.candidates.every(
                    (c) => state.selected.contains(c.id),
                  ))
                    Text(
                      'Tap the heart on cars you like and they appear here.',
                      key: const Key('no-saved-cars'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  for (final car in state.candidates)
                    if (!state.selected.contains(car.id))
                      _CarRow(
                        key: Key('candidate-${car.id}'),
                        car: car,
                        leading: const Icon(Icons.add_circle_outline_rounded),
                        onTap: () => cubit.toggle(car.id),
                      ),
                ],
              ),
        bottomNavigationBar: state.loading
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${state.selected.length} of '
                              '${BidRules.maxGroupCars} cars',
                              style: theme.textTheme.labelSmall,
                            ),
                            Text(
                              'Deposit ${Formatters.pkr(state.deposit)}',
                              key: const Key('group-deposit'),
                              style: theme.textTheme.titleSmall,
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        key: const Key('create-group'),
                        style: AppTheme.compactButton,
                        onPressed: state.selected.isEmpty || bids.busy
                            ? null
                            : () => _create(context, state),
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Create group'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _Explainer extends StatelessWidget {
  const _Explainer({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: AppRadius.card,
      ),
      child: Row(
        children: [
          Icon(
            Icons.layers_rounded,
            size: 32,
            color: theme.colorScheme.primary,
          ),
          AppSpacing.gapMd,
          Expanded(
            child: Text(
              'Bid on up to 3 cars and you buy just one. Win more than one and '
              'you get the car highest on your list. One deposit covers them '
              'all.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// A car as a row: small cover photo, title, price and time left.
class _CarRow extends StatelessWidget {
  const _CarRow({
    super.key,
    required this.car,
    required this.leading,
    required this.onTap,
    this.trailing,
  });

  final Listing car;
  final Widget leading;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.card,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: [
              leading,
              AppSpacing.gapSm,
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox(
                  width: 64,
                  height: 40,
                  child: Image(
                    image: spinImage(car.coverImage),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ),
              ),
              AppSpacing.gapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      car.title,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      Formatters.pkrShort(car.currentPrice),
                      style: theme.textTheme.bodySmall,
                    ),
                    WindowCountdown(endsAt: car.windowEndsAt),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

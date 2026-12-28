import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_banner.dart';
import '../../../../core/widgets/illustration.dart';
import '../../../../core/widgets/info_button.dart';
import '../../../../core/widgets/one_time_tip.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../listings/domain/bidding_window.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../../listings/presentation/cubit/listing_detail_cubit.dart';
import '../../../listings/presentation/spin/spin_image.dart';
import '../../../listings/presentation/widgets/window_countdown.dart';
import '../../domain/bid_rules.dart';
import '../../domain/entities/bidding.dart';
import '../cubit/bidding_cubits.dart';

/// The buyer's side of BidCar: wallet, cars waiting for an answer, wins,
/// and every car they're bidding on. Opening it settles anything that
/// finished while they were away (expired choices, deposits to release).
class MyOffersPage extends StatelessWidget {
  const MyOffersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthCubit>().state;
    final uid = auth is Authenticated ? auth.user.uid : '';
    return BlocProvider(
      create: (_) => sl<MyBidsCubit>()..start(uid, settle: true),
      child: _MyOffersView(uid: uid),
    );
  }
}

class _MyOffersView extends StatelessWidget {
  const _MyOffersView({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MyBidsCubit>().state;
    final cubit = context.read<MyBidsCubit>();
    final now = appClock.now();
    final choosing = [
      for (final b in state.active)
        if (b.pendingChoice != null && b.statusAt(now) == BidStatus.active) b,
    ];
    final won = [
      for (final b in state.bids)
        if (b.statusAt(now) == BidStatus.won) b,
    ];
    final bidding = [
      for (final b in state.active)
        if (b.statusAt(now) == BidStatus.active) b,
    ]..sort((a, b) => a.isGroup == b.isGroup ? 0 : (a.isGroup ? -1 : 1));
    final past = [
      for (final b in state.bids)
        if (b.status == BidStatus.released ||
            b.status == BidStatus.completed ||
            b.status == BidStatus.forfeited)
          b,
    ];

    return BlocListener<MyBidsCubit, MyBidsState>(
      listenWhen: (p, c) => c.message != null && p.message != c.message,
      listener: (context, s) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.message!)));
        cubit.clearMessages();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My offers'),
          actions: const [
            InfoButton(title: Explain.depositTitle, points: Explain.deposit),
            InfoButton(
              title: Explain.groupTitle,
              points: Explain.group,
              icon: Icons.layers_outlined,
            ),
          ],
        ),
        body: state.loading
            ? const LoadingView()
            : ListView(
                padding: AppSpacing.screen,
                children: [
                  const OneTimeTip(
                    id: 'my-offers',
                    icon: Icons.account_balance_wallet_outlined,
                    text:
                        'Deposits are only held, not spent. They come back '
                        "if you don't win.",
                    padding: EdgeInsets.only(bottom: AppSpacing.md),
                  ),
                  _WalletCard(
                    wallet: state.wallet,
                    busy: state.busy,
                    onTopUp: cubit.topUp,
                  ),
                  if (state.error != null) ...[
                    AppSpacing.gapMd,
                    ErrorBanner(message: state.error!),
                  ],
                  for (final b in choosing) ...[
                    AppSpacing.gapLg,
                    _ChoiceCard(bid: b),
                  ],
                  for (final b in won) ...[
                    AppSpacing.gapLg,
                    _WonCard(bid: b, now: now),
                  ],
                  if (bidding.isEmpty && won.isEmpty) ...[
                    AppSpacing.gapXl,
                    EmptyView(
                      illustration: Illustration.emptyOffers,
                      title: 'No offers yet',
                      message:
                          'Find a car you like and make an offer. You can bid '
                          'on one car, or on 2–3 and buy just one.',
                      actionLabel: 'Find a car',
                      onAction: () => context.go(AppRoutes.listings),
                    ),
                  ],
                  for (final b in bidding) ...[
                    AppSpacing.gapLg,
                    _BidCard(bid: b, uid: uid),
                  ],
                  if (past.isNotEmpty) ...[
                    AppSpacing.gapLg,
                    ExpansionTile(
                      key: const Key('past-bids'),
                      leading: const Icon(Icons.history_rounded),
                      title: Text('Past bids (${past.length})'),
                      children: [for (final b in past) _PastBidTile(bid: b)],
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.wallet,
    required this.busy,
    required this.onTopUp,
  });

  final Wallet wallet;
  final bool busy;
  final VoidCallback onTopUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      key: const Key('wallet-card'),
      color: scheme.primary,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_rounded,
                  color: scheme.onPrimary,
                ),
                AppSpacing.gapSm,
                Text(
                  'BidCar wallet',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onPrimary,
                  ),
                ),
                const Spacer(),
                Tooltip(
                  message:
                      'Demo money for trying deposits. Real payments come '
                      'later.',
                  child: Icon(
                    Icons.info_outline_rounded,
                    color: scheme.onPrimary,
                    size: 20,
                  ),
                ),
              ],
            ),
            AppSpacing.gapMd,
            Text(
              Formatters.pkr(wallet.balance),
              key: const Key('wallet-available'),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: scheme.onPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'Available · ${Formatters.pkr(wallet.held)} held as deposits',
              key: const Key('wallet-held'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onPrimary.withValues(alpha: 0.85),
              ),
            ),
            AppSpacing.gapMd,
            FilledButton.tonalIcon(
              key: const Key('wallet-top-up'),
              style: AppTheme.compactButton,
              onPressed: busy ? null : onTopUp,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Rs 1 lakh (demo)'),
            ),
          ],
        ),
      ),
    );
  }
}

/// A seller accepted a car lower in the group: take it or keep waiting.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({required this.bid});

  final Bid bid;

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String action,
  }) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-choice'),
            style: AppTheme.compactButton,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return yes ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final choice = bid.pendingChoice!;
    final cubit = context.read<MyBidsCubit>();
    final busy = context.watch<MyBidsCubit>().state.busy;
    return _CarBuilder(
      listingId: choice.listingId,
      builder: (context, car) => Container(
        key: const Key('choice-card'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppPalette.of(context).warning.withValues(alpha: 0.14),
          borderRadius: AppRadius.card,
          border: Border.all(color: AppPalette.of(context).warning),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.hourglass_top_rounded,
                  color: AppPalette.of(context).warning,
                ),
                AppSpacing.gapSm,
                Expanded(
                  child: Text(
                    'The ${car?.title ?? 'car'} is yours if you want it',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            AppSpacing.gapSm,
            Text(
              'Its seller accepted your offer, but cars higher in your group '
              'are still open. Take this one now, or keep waiting for one you '
              "want more. If you don't answer, it's yours.",
              style: theme.textTheme.bodyMedium,
            ),
            AppSpacing.gapSm,
            WindowCountdown(endsAt: choice.deadline),
            AppSpacing.gapMd,
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('keep-waiting'),
                    onPressed: busy
                        ? null
                        : () async {
                            final ok = await _confirm(
                              context,
                              title: 'Keep waiting?',
                              body:
                                  'Your offer on the ${car?.title ?? 'car'} is '
                                  'withdrawn and it goes back to its seller. '
                                  'Your deposit stays for the rest of your '
                                  'group.',
                              action: 'Keep waiting',
                            );
                            if (ok) await cubit.keepWaiting(bid);
                          },
                    child: const Text('Keep waiting'),
                  ),
                ),
                AppSpacing.gapMd,
                Expanded(
                  child: FilledButton(
                    key: const Key('take-it'),
                    onPressed: busy
                        ? null
                        : () async {
                            final ok = await _confirm(
                              context,
                              title: 'Take the ${car?.title ?? 'car'}?',
                              body:
                                  'It becomes yours, and your offers on the '
                                  'other cars in your group are withdrawn.',
                              action: 'Take it',
                            );
                            if (ok) await cubit.take(bid);
                          },
                    child: const Text('Take it'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A car the buyer won: confirm the handover, or back out.
class _WonCard extends StatelessWidget {
  const _WonCard({required this.bid, required this.now});

  final Bid bid;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<MyBidsCubit>();
    final busy = context.watch<MyBidsCubit>().state.busy;
    final toSeller = (bid.deposit * BidRules.sellerShareOnForfeit).round();
    return _CarBuilder(
      listingId: bid.wonListingAt(now)!,
      builder: (context, car) => Container(
        key: const Key('won-card'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppPalette.of(context).success.withValues(alpha: 0.12),
          borderRadius: AppRadius.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.emoji_events_rounded,
                  color: AppPalette.of(context).success,
                ),
                AppSpacing.gapSm,
                Expanded(
                  child: Text(
                    'You won the ${car?.title ?? 'car'}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            AppSpacing.gapSm,
            Text(
              'BidCar will put you in touch with the seller. Your '
              '${Formatters.pkr(bid.deposit)} deposit counts toward the price.',
              style: theme.textTheme.bodyMedium,
            ),
            AppSpacing.gapMd,
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    key: const Key('back-out'),
                    onPressed: busy
                        ? null
                        : () async {
                            final yes = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                icon: const Icon(Icons.warning_amber_rounded),
                                title: const Text('Back out of this car?'),
                                content: Text(
                                  'You lose your ${Formatters.pkr(bid.deposit)} '
                                  'deposit: ${Formatters.pkr(toSeller)} goes to '
                                  'the seller for their time, the rest to '
                                  "BidCar. This can't be undone.",
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('Keep the car'),
                                  ),
                                  FilledButton(
                                    key: const Key('confirm-back-out'),
                                    style: AppTheme.compactButton,
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('Back out'),
                                  ),
                                ],
                              ),
                            );
                            if (yes ?? false) await cubit.backOut(bid);
                          },
                    child: const Text('Back out'),
                  ),
                ),
                AppSpacing.gapSm,
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('bought-it'),
                    style: AppTheme.compactButton,
                    onPressed: busy ? null : () => cubit.complete(bid),
                    icon: const Icon(Icons.key_rounded),
                    label: const Text("I've bought it"),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A single bid or the group, with how each car is going.
class _BidCard extends StatelessWidget {
  const _BidCard({required this.bid, required this.uid});

  final Bid bid;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: Key('bid-${bid.id}'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  bid.isGroup
                      ? Icons.layers_rounded
                      : Icons.directions_car_filled_outlined,
                  color: theme.colorScheme.primary,
                ),
                AppSpacing.gapSm,
                Expanded(
                  child: Text(
                    bid.isGroup
                        ? 'Your group · ${bid.listingIds.length} of '
                              '${BidRules.maxGroupCars}'
                        : 'Single offer',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Chip(
                  avatar: const Icon(Icons.lock_outline_rounded, size: 16),
                  label: Text(Formatters.pkrShort(bid.deposit)),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (bid.isGroup)
              Text(
                'You buy one car: the highest on this list that you win.',
                style: theme.textTheme.bodySmall,
              ),
            AppSpacing.gapSm,
            for (final id in bid.listingIds)
              _CarStatusRow(
                listingId: id,
                priority: bid.isGroup ? bid.priorityOf(id) : null,
                uid: uid,
              ),
          ],
        ),
      ),
    );
  }
}

class _CarStatusRow extends StatelessWidget {
  const _CarStatusRow({
    required this.listingId,
    required this.priority,
    required this.uid,
  });

  final String listingId;
  final int? priority;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    return _CarBuilder(
      listingId: listingId,
      builder: (context, car) {
        if (car == null) return const SizedBox(height: 56);
        final phase = BiddingWindow.phaseOf(car, appClock.now());
        final (icon, colour, text) = switch (phase) {
          ListingPhase.open when car.topBidderId == uid => (
            Icons.check_circle_rounded,
            palette.success,
            'Your offer leads',
          ),
          ListingPhase.open when car.highestBid != null => (
            Icons.trending_up_rounded,
            palette.warning,
            'Raise your offer to lead',
          ),
          ListingPhase.open => (
            Icons.local_offer_outlined,
            theme.colorScheme.primary,
            'No offers yet: make one',
          ),
          ListingPhase.deciding => (
            Icons.how_to_vote_outlined,
            theme.colorScheme.primary,
            'Seller is choosing',
          ),
          ListingPhase.reserved when car.reservedFor == uid => (
            Icons.hourglass_top_rounded,
            palette.warning,
            'Held for you',
          ),
          ListingPhase.reserved => (
            Icons.hourglass_top_rounded,
            theme.colorScheme.outline,
            'Held for another buyer',
          ),
          ListingPhase.sold => (
            Icons.block_rounded,
            theme.colorScheme.outline,
            'Sold to someone else',
          ),
          _ => (
            Icons.timer_off_outlined,
            theme.colorScheme.outline,
            'Bidding closed',
          ),
        };
        return InkWell(
          key: Key('bid-car-${car.id}'),
          onTap: () => context.push(AppRoutes.listing(car.id)),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                if (priority != null) ...[
                  CircleAvatar(radius: 12, child: Text('$priority')),
                  AppSpacing.gapSm,
                ],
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
                      Row(
                        children: [
                          Icon(icon, size: 14, color: colour),
                          AppSpacing.gapXs,
                          Flexible(
                            child: Text(
                              text,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colour,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (phase == ListingPhase.open)
                        WindowCountdown(endsAt: car.windowEndsAt),
                    ],
                  ),
                ),
                Text(
                  Formatters.pkrShort(car.currentPrice),
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PastBidTile extends StatelessWidget {
  const _PastBidTile({required this.bid});

  final Bid bid;

  @override
  Widget build(BuildContext context) {
    final (icon, text) = switch (bid.status) {
      BidStatus.completed => (Icons.key_rounded, 'Bought'),
      BidStatus.forfeited => (Icons.money_off_rounded, 'Backed out'),
      _ => (Icons.undo_rounded, 'Deposit returned'),
    };
    return ListTile(
      leading: Icon(icon),
      title: Text(
        bid.isGroup ? 'Group of ${bid.listingIds.length} cars' : 'Single offer',
      ),
      subtitle: Text(
        '$text · deposit ${Formatters.pkr(bid.deposit)} · '
        '${Formatters.date(bid.createdAt)}',
      ),
    );
  }
}

/// Follows one listing live and builds with it (null while loading).
class _CarBuilder extends StatelessWidget {
  const _CarBuilder({required this.listingId, required this.builder});

  final String listingId;
  final Widget Function(BuildContext context, Listing? car) builder;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ListingDetailCubit>()..watch(listingId),
      child: BlocBuilder<ListingDetailCubit, ListingDetailState>(
        builder: (context, state) => builder(
          context,
          state is ListingDetailLoaded ? state.listing : null,
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/error_banner.dart';
import '../../../../core/widgets/info_button.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../domain/bid_rules.dart';
import '../cubit/bidding_cubits.dart';

/// The first step of a first offer on a car: bid on it alone, add it to
/// your group, or start a group. Each option says what it costs, with an
/// icon to tell them apart at a glance.
class BidChoice extends StatelessWidget {
  const BidChoice({super.key, required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<MyBidsCubit>();
    final state = context.watch<MyBidsCubit>().state;
    final deposit = BidRules.depositFor(listing.askingPrice);
    final group = state.group;
    final groupFull =
        group != null && group.listingIds.length >= BidRules.maxGroupCars;
    final groupBusy = group?.pendingChoice != null;
    final groupDeposit = group == null
        ? 0
        : (group.deposit > deposit ? group.deposit : deposit);
    final short = state.wallet.balance < deposit;

    return Column(
      key: const Key('bid-choice'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'How do you want to bid?',
                style: theme.textTheme.titleLarge,
              ),
            ),
            const InfoButton(
              title: Explain.depositTitle,
              points: Explain.deposit,
            ),
          ],
        ),
        AppSpacing.gapXs,
        Text(
          'A small deposit shows sellers you mean it. It comes back if you '
          "don't win, and counts toward the price if you do.",
          style: theme.textTheme.bodyMedium,
        ),
        AppSpacing.gapMd,
        _WalletLine(
          balance: state.wallet.balance,
          short: short,
          busy: state.busy,
          onTopUp: cubit.topUp,
        ),
        if (state.error != null) ...[
          AppSpacing.gapMd,
          ErrorBanner(message: state.error!),
        ],
        AppSpacing.gapMd,
        _Option(
          key: const Key('bid-single'),
          icon: Icons.directions_car_filled_outlined,
          title: 'Just this car',
          subtitle: 'Its own deposit of ${Formatters.pkr(deposit)}.',
          enabled: !state.busy,
          onTap: () => cubit.createBid([listing.id]),
        ),
        AppSpacing.gapSm,
        if (group == null)
          _Option(
            key: const Key('bid-new-group'),
            icon: Icons.layers_outlined,
            title: 'Bid on 2–3 cars, win one',
            subtitle:
                'One deposit covers the group. Put the cars in the order you '
                'want them.',
            enabled: !state.busy,
            onTap: () async {
              await context.push(
                Uri(
                  path: AppRoutes.newGroup,
                  queryParameters: {'car': listing.id},
                ).toString(),
              );
            },
          )
        else if (groupFull || groupBusy)
          _Option(
            key: const Key('bid-group-full'),
            icon: Icons.layers_clear_outlined,
            title: groupFull ? 'Your group is full' : 'Your group is waiting',
            subtitle: groupFull
                ? 'A group holds 3 cars. Bid on this one alone instead.'
                : 'Answer the car waiting for you in My offers first.',
            enabled: false,
            onTap: () {},
          )
        else
          _Option(
            key: const Key('bid-add-group'),
            icon: Icons.playlist_add_rounded,
            title:
                'Add to my group (${group.listingIds.length} of '
                '${BidRules.maxGroupCars})',
            subtitle: groupDeposit == group.deposit
                ? 'Priority ${group.listingIds.length + 1}. The deposit stays '
                      '${Formatters.pkr(group.deposit)}.'
                : 'Priority ${group.listingIds.length + 1}. The deposit rises '
                      'to ${Formatters.pkr(groupDeposit)}.',
            enabled: !state.busy,
            onTap: () => cubit.addToGroup(group, listing.id),
          ),
      ],
    );
  }
}

class _WalletLine extends StatelessWidget {
  const _WalletLine({
    required this.balance,
    required this.short,
    required this.busy,
    required this.onTopUp,
  });

  final int balance;
  final bool short;
  final bool busy;
  final VoidCallback onTopUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A Wrap, so with large text the top-up button moves under the balance
    // instead of running off the screen.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              color: short
                  ? AppPalette.of(context).warning
                  : theme.colorScheme.primary,
            ),
            AppSpacing.gapSm,
            Flexible(
              child: Text(
                'Wallet: ${Formatters.pkr(balance)}',
                key: const Key('wallet-balance'),
                style: theme.textTheme.titleSmall,
              ),
            ),
          ],
        ),
        TextButton.icon(
          key: const Key('top-up'),
          onPressed: busy ? null : onTopUp,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add Rs 1 lakh (demo)'),
        ),
      ],
    );
  }
}

/// A big tappable choice: icon, title and what it means.
class _Option extends StatelessWidget {
  const _Option({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: enabled
          ? scheme.primaryContainer.withValues(alpha: 0.45)
          : scheme.surfaceContainerHighest,
      borderRadius: AppRadius.card,
      child: InkWell(
        borderRadius: AppRadius.card,
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: enabled ? scheme.primary : scheme.outline,
                foregroundColor: scheme.onPrimary,
                child: Icon(icon),
              ),
              AppSpacing.gapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}

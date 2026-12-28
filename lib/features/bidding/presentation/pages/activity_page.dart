import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/bidding.dart';
import '../cubit/bidding_cubits.dart';

String _uid(BuildContext context) {
  final auth = context.read<AuthCubit>().state;
  return auth is Authenticated ? auth.user.uid : '';
}

/// A bell with the number of unread notes, like every app's notification
/// icon. Opens the Activity inbox.
class ActivityBell extends StatelessWidget {
  const ActivityBell({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ActivityCubit>()..start(_uid(context)),
      child: BlocBuilder<ActivityCubit, ActivityState>(
        builder: (context, state) => IconButton(
          key: const Key('activity-bell'),
          tooltip: state.unread == 0
              ? 'Activity'
              : 'Activity, ${state.unread} new',
          onPressed: () => context.push(AppRoutes.activity),
          icon: Badge(
            isLabelVisible: state.unread > 0,
            label: Text('${state.unread}'),
            child: Icon(
              state.unread > 0
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_none_rounded,
            ),
          ),
        ),
      ),
    );
  }
}

/// Every note about offers, wins, choices and deposits, newest first.
class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ActivityCubit>()..start(_uid(context)),
      child: BlocBuilder<ActivityCubit, ActivityState>(
        builder: (context, state) => Scaffold(
          appBar: AppBar(
            title: const Text('Activity'),
            actions: [
              if (state.unread > 0)
                TextButton.icon(
                  key: const Key('mark-all-read'),
                  onPressed: context.read<ActivityCubit>().markAllRead,
                  icon: const Icon(Icons.done_all_rounded),
                  label: const Text('Mark all read'),
                ),
            ],
          ),
          body: state.loading
              ? const LoadingView()
              : state.items.isEmpty
              ? const EmptyView(
                  icon: Icons.notifications_none_rounded,
                  title: 'Nothing yet',
                  message:
                      'New offers, outbids, wins and deposits show up here.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  itemCount: state.items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) =>
                      _ActivityTile(item: state.items[i]),
                ),
        ),
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.item});

  final ActivityItem item;

  /// An icon and colour per kind of note, so the inbox reads at a glance.
  static (IconData, Color) look(BuildContext context, ActivityType type) {
    final scheme = Theme.of(context).colorScheme;
    final palette = AppPalette.of(context);
    return switch (type) {
      ActivityType.newOffer => (Icons.local_offer_outlined, palette.bid),
      ActivityType.outbid => (Icons.trending_up_rounded, scheme.error),
      ActivityType.won => (Icons.emoji_events_outlined, palette.success),
      ActivityType.chooseCar => (Icons.hourglass_top_rounded, palette.warning),
      ActivityType.buyerChose => (Icons.how_to_reg_outlined, scheme.primary),
      ActivityType.renewed => (Icons.autorenew_rounded, scheme.primary),
      ActivityType.depositReleased => (
        Icons.account_balance_wallet_outlined,
        palette.success,
      ),
      ActivityType.sold => (Icons.sell_outlined, scheme.primary),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, colour) = look(context, item.type);
    return ListTile(
      key: Key('activity-${item.id}'),
      leading: CircleAvatar(
        backgroundColor: colour.withValues(alpha: 0.15),
        foregroundColor: colour,
        child: Icon(icon),
      ),
      title: Text(
        item.title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: item.read ? FontWeight.w500 : FontWeight.w700,
        ),
      ),
      subtitle: Text('${item.body}\n${Formatters.dateTime(item.createdAt)}'),
      isThreeLine: true,
      trailing: item.read
          ? null
          : Container(
              key: const Key('unread-dot'),
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                shape: BoxShape.circle,
              ),
            ),
      onTap: () {
        context.read<ActivityCubit>().markRead(item);
        // Choices, wins and deposits live in My offers; everything else is
        // about a car.
        final goesToOffers = {
          ActivityType.chooseCar,
          ActivityType.won,
          ActivityType.depositReleased,
        }.contains(item.type);
        if (goesToOffers) {
          context.push(AppRoutes.myOffers);
        } else if (item.listingId != null) {
          context.push(AppRoutes.listing(item.listingId!));
        }
      },
    );
  }
}

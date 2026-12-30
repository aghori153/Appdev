import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/injection.dart';
import '../../features/auth/domain/entities/user_role.dart';
import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/bidding/presentation/cubit/bidding_cubits.dart';

/// The bottom bar around a member's five main screens. Each tab keeps its
/// own history and scroll position ([StatefulNavigationShell] keeps every
/// tab alive in an IndexedStack), like the bottom bars of Daraz or OLX.
/// Staff don't buy or sell, so they don't get this bar: inspectors work from
/// a single queue, and managers have their own tabs.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  /// Tab order, matching the branches in the router.
  static const tabs = ['Home', 'Search', 'My offers', 'Sell', 'Activity'];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthCubit>().state;
    if (auth is! Authenticated || auth.user.role != UserRole.user) {
      return shell;
    }
    return BlocProvider(
      create: (_) => sl<ActivityCubit>()..start(auth.user.uid),
      child: Scaffold(
        body: shell,
        bottomNavigationBar: BlocBuilder<ActivityCubit, ActivityState>(
          builder: (context, activity) => NavigationBar(
            key: const Key('bottom-nav'),
            selectedIndex: shell.currentIndex,
            // Tapping the tab you're on goes back to its first screen.
            onDestinationSelected: (i) =>
                shell.goBranch(i, initialLocation: i == shell.currentIndex),
            destinations: [
              const NavigationDestination(
                key: Key('tab-home'),
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              const NavigationDestination(
                key: Key('tab-search'),
                icon: Icon(Icons.search_rounded),
                label: 'Search',
              ),
              const NavigationDestination(
                key: Key('tab-offers'),
                icon: Icon(Icons.gavel_outlined),
                selectedIcon: Icon(Icons.gavel_rounded),
                label: 'My offers',
              ),
              const NavigationDestination(
                key: Key('tab-sell'),
                icon: Icon(Icons.sell_outlined),
                selectedIcon: Icon(Icons.sell_rounded),
                label: 'Sell',
              ),
              NavigationDestination(
                key: const Key('tab-activity'),
                tooltip: activity.unread == 0
                    ? 'Activity'
                    : 'Activity, ${activity.unread} new',
                icon: Badge(
                  isLabelVisible: activity.unread > 0,
                  label: Text('${activity.unread}'),
                  child: const Icon(Icons.notifications_none_rounded),
                ),
                selectedIcon: Badge(
                  isLabelVisible: activity.unread > 0,
                  label: Text('${activity.unread}'),
                  child: const Icon(Icons.notifications_rounded),
                ),
                label: 'Activity',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

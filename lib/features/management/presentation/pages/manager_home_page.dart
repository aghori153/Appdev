import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../../auth/presentation/widgets/account_button.dart';
import '../../../inspection/domain/usecases/inspection_usecases.dart';
import '../../../inspection/presentation/cubit/requests_cubit.dart';
import '../../../listings/presentation/bloc/listings_bloc.dart';
import '../../domain/usecases/management_usecases.dart';
import '../cubit/management_cubits.dart';
import '../widgets/inspections_tab.dart';
import '../widgets/manager_listings_tab.dart';
import '../widgets/people_tabs.dart';

/// The manager's office: inspections, inspectors, members and listings.
class ManagerHomePage extends StatefulWidget {
  const ManagerHomePage({super.key});

  @override
  State<ManagerHomePage> createState() => _ManagerHomePageState();
}

class _ManagerHomePageState extends State<ManagerHomePage> {
  static const _titles = ['Inspections', 'Inspectors', 'Members', 'Listings'];
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<ManagerActionsCubit>()),
        BlocProvider(
          create: (_) =>
              RequestsCubit.queue(sl<WatchInspectionQueue>())..start(),
        ),
        // The Inspections tab needs the inspectors too, to assign one.
        BlocProvider(
          create: (_) => PeopleCubit(
            watchPeople: sl<WatchPeople>(),
            role: UserRole.inspector,
          )..start(),
        ),
        BlocProvider(
          create: (_) => sl<ListingsBloc>()..add(const ListingsStarted()),
        ),
      ],
      child: BlocListener<ManagerActionsCubit, ManagerActionsState>(
        listenWhen: (_, state) => state.message != null,
        listener: (context, state) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.message!)));
          context.read<ManagerActionsCubit>().acknowledge();
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(_titles[_tab]),
            actions: const [AccountButton()],
          ),
          floatingActionButton: _tab == 1 ? const AddInspectorButton() : null,
          body: IndexedStack(
            index: _tab,
            children: const [
              InspectionsTab(),
              InspectorsTab(),
              MembersTab(),
              ManagerListingsTab(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            key: const Key('manager-nav'),
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment_rounded),
                label: 'Inspections',
              ),
              NavigationDestination(
                icon: Icon(Icons.badge_outlined),
                selectedIcon: Icon(Icons.badge_rounded),
                label: 'Inspectors',
              ),
              NavigationDestination(
                icon: Icon(Icons.group_outlined),
                selectedIcon: Icon(Icons.group_rounded),
                label: 'Members',
              ),
              NavigationDestination(
                icon: Icon(Icons.directions_car_outlined),
                selectedIcon: Icon(Icons.directions_car_rounded),
                label: 'Listings',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

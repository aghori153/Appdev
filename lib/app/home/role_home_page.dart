import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/widgets/loading_view.dart';
import '../../features/auth/domain/entities/user_role.dart';
import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/inspection/presentation/pages/inspector_queue_page.dart';
import '../../features/management/presentation/pages/manager_home_page.dart';
import 'home_page.dart';

/// The home route: members get search and selling, inspectors get their
/// inspection queue, managers their office.
class RoleHomePage extends StatelessWidget {
  const RoleHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AuthCubit>().state;
    if (state is! Authenticated) {
      // Briefly true while logging out, before the router moves on.
      return const Scaffold(body: LoadingView());
    }
    return switch (state.user.role) {
      UserRole.user => const HomePage(),
      UserRole.inspector => const InspectorQueuePage(),
      UserRole.manager => const ManagerHomePage(),
    };
  }
}

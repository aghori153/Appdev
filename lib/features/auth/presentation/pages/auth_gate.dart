import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../lockers/presentation/pages/lockers_page.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';
import 'login_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      buildWhen: (previous, current) =>
          current is AuthInitial ||
          current is Authenticated ||
          current is Unauthenticated,
      builder: (context, state) {
        return switch (state) {
          AuthInitial() => const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
          Authenticated(:final user) => LockersPage(user: user),
          _ => const LoginPage(),
        };
      },
    );
  }
}

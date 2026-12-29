import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/domain/usecases/sign_in.dart';
import 'features/auth/domain/usecases/sign_out.dart';
import 'features/auth/domain/usecases/sign_up.dart';
import 'features/auth/domain/usecases/watch_auth_state.dart';
import 'features/auth/presentation/cubit/auth_cubit.dart';
import 'features/auth/presentation/pages/auth_gate.dart';
import 'features/lockers/domain/repositories/locker_repository.dart';

class LockerApp extends StatelessWidget {
  const LockerApp({
    super.key,
    required this.authRepository,
    required this.lockerRepository,
  });

  final AuthRepository authRepository;
  final LockerRepository lockerRepository;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<LockerRepository>.value(value: lockerRepository),
      ],
      child: BlocProvider(
        create: (_) => AuthCubit(
          watchAuthState: WatchAuthState(authRepository),
          signIn: SignIn(authRepository),
          signUp: SignUp(authRepository),
          signOut: SignOut(authRepository),
        ),
        child: MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const AuthGate(),
        ),
      ),
    );
  }
}

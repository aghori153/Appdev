import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/domain/usecases/sign_in.dart';
import 'features/auth/domain/usecases/sign_out.dart';
import 'features/auth/domain/usecases/sign_up.dart';
import 'features/auth/domain/usecases/watch_auth_state.dart';
import 'features/auth/presentation/cubit/auth_cubit.dart';
import 'features/auth/presentation/pages/auth_gate.dart';
import 'features/posts/domain/repositories/post_repository.dart';

class LostFoundApp extends StatelessWidget {
  const LostFoundApp({
    super.key,
    required this.authRepository,
    required this.postRepository,
  });

  final AuthRepository authRepository;
  final PostRepository postRepository;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<PostRepository>.value(value: postRepository),
      ],
      child: BlocProvider(
        create: (_) => AuthCubit(
          watchAuthState: WatchAuthState(authRepository),
          signIn: SignIn(authRepository),
          signUp: SignUp(authRepository),
          signOut: SignOut(authRepository),
        ),
        child: MaterialApp(
          title: 'Campus Lost & Found',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const AuthGate(),
        ),
      ),
    );
  }
}

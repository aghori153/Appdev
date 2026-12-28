import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../features/auth/presentation/cubit/auth_cubit.dart';
import '../features/listings/presentation/cubit/favourites_cubit.dart';
import '../core/di/injection.dart';
import '../core/prefs/app_prefs.dart';
import 'router/app_router.dart';

/// Root widget: provides the app-wide Cubits, theme, dark mode and routing.
class BidCarApp extends StatefulWidget {
  const BidCarApp({
    super.key,
    required this.authCubit,
    required this.favouritesCubit,
    this.router,
  });

  final AuthCubit authCubit;
  final FavouritesCubit favouritesCubit;

  /// Lets tests start on a specific route. The app builds its own otherwise.
  final GoRouter? router;

  @override
  State<BidCarApp> createState() => _BidCarAppState();
}

class _BidCarAppState extends State<BidCarApp> {
  late final GoRouter _router =
      widget.router ??
      buildRouter(
        widget.authCubit,
        prefs: sl.isRegistered<AppPrefs>() ? sl<AppPrefs>() : null,
      );

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: widget.authCubit),
        BlocProvider.value(value: widget.favouritesCubit),
      ],
      // Favourites belong to whoever is logged in: follow them on login,
      // forget them on logout.
      child: BlocListener<AuthCubit, AuthState>(
        listener: (context, state) {
          final favourites = context.read<FavouritesCubit>();
          if (state is Authenticated) {
            favourites.start(state.user.uid);
          } else if (state is Unauthenticated) {
            favourites.stop();
          }
        },
        child: MaterialApp.router(
          title: 'BidCar',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.system,
          routerConfig: _router,
        ),
      ),
    );
  }
}

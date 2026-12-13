import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../features/auth/presentation/cubit/auth_cubit.dart';
import 'router/app_router.dart';

/// Root widget: provides the session, theme, dark mode and routing.
class BidCarApp extends StatefulWidget {
  const BidCarApp({super.key, required this.authCubit, this.router});

  final AuthCubit authCubit;

  /// Lets tests start on a specific route. The app builds its own otherwise.
  final GoRouter? router;

  @override
  State<BidCarApp> createState() => _BidCarAppState();
}

class _BidCarAppState extends State<BidCarApp> {
  late final GoRouter _router = widget.router ?? buildRouter(widget.authCubit);

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: widget.authCubit,
      child: MaterialApp.router(
        title: 'BidCar',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        routerConfig: _router,
      ),
    );
  }
}

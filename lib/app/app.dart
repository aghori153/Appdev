import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import 'router/app_router.dart';

/// Root widget: theme, dark mode and routing.
class BidCarApp extends StatefulWidget {
  const BidCarApp({super.key, this.router});

  /// Lets tests start on a specific route. The app builds its own otherwise.
  final GoRouter? router;

  @override
  State<BidCarApp> createState() => _BidCarAppState();
}

class _BidCarAppState extends State<BidCarApp> {
  late final GoRouter _router = widget.router ?? buildRouter();

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'BidCar',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: _router,
    );
  }
}

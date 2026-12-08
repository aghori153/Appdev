import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/error_view.dart';
import '../../features/listings/presentation/pages/listings_page.dart';

/// Route paths, so screens never hard-code a string.
abstract final class AppRoutes {
  static const listings = '/';
}

/// Builds the app's router. Auth-based redirects (splash, login, role
/// screens) are added with the auth feature.
GoRouter buildRouter({String initialLocation = AppRoutes.listings}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: AppRoutes.listings,
        name: 'listings',
        builder: (context, state) => const ListingsPage(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(),
      body: ErrorView(
        title: 'Page not found',
        message: "We couldn't open ${state.uri.path}.",
        onRetry: () => context.go(AppRoutes.listings),
      ),
    ),
  );
}

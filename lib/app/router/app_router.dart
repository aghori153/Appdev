import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/error_view.dart';
import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/sign_up_page.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/bidding/presentation/pages/activity_page.dart';
import '../../features/bidding/presentation/pages/group_builder_page.dart';
import '../../features/bidding/presentation/pages/my_offers_page.dart';
import '../../features/inspection/presentation/pages/inspection_capture_page.dart';
import '../../features/inspection/presentation/pages/my_listings_page.dart';
import '../../features/inspection/presentation/pages/request_inspection_page.dart';
import '../../features/listings/presentation/pages/listing_detail_page.dart';
import '../../features/listings/presentation/pages/listings_page.dart';
import '../../features/listings/presentation/pages/spin_preview_page.dart';
import '../../features/offers/presentation/pages/listing_offers_page.dart';
import '../home/role_home_page.dart';
import 'app_routes.dart';
import 'auth_redirect.dart';

export 'app_routes.dart';

/// Builds the app's router. It re-runs [authRedirect] every time the session
/// changes, so logging in or out moves the user automatically.
GoRouter buildRouter(AuthCubit authCubit, {String? initialLocation}) {
  return GoRouter(
    initialLocation: initialLocation ?? AppRoutes.splash,
    refreshListenable: StreamRefreshListenable(authCubit.stream),
    redirect: (context, state) =>
        authRedirect(authCubit.state, state.matchedLocation),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        builder: (context, state) => const SignUpPage(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const RoleHomePage(),
      ),
      GoRoute(
        path: AppRoutes.listings,
        builder: (context, state) =>
            ListingsPage(query: state.uri.queryParameters['q']),
        routes: [
          // Nested route: /listings/:id. The id comes from the path.
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                ListingDetailPage(listingId: state.pathParameters['id']!),
            routes: [
              GoRoute(
                path: 'offers',
                builder: (context, state) =>
                    ListingOffersPage(listingId: state.pathParameters['id']!),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.sell,
        builder: (context, state) => const MyListingsPage(),
        routes: [
          GoRoute(
            path: 'request',
            builder: (context, state) => const RequestInspectionPage(),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.myOffers,
        builder: (context, state) => const MyOffersPage(),
        routes: [
          GoRoute(
            path: 'new-group',
            builder: (context, state) => GroupBuilderPage(
              startId: state.uri.queryParameters['car'] ?? '',
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.activity,
        builder: (context, state) => const ActivityPage(),
      ),
      GoRoute(
        path: '/inspect/:id',
        builder: (context, state) =>
            InspectionCapturePage(requestId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.spinPreview,
        builder: (context, state) => const SpinPreviewPage(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(),
      body: ErrorView(
        title: 'Page not found',
        message: "We couldn't open ${state.uri.path}.",
        onRetry: () => context.go(AppRoutes.home),
      ),
    ),
  );
}

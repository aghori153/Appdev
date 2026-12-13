import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/auth/presentation/cubit/auth_cubit.dart';
import 'app_routes.dart';

/// Decides where the user may be, given the session and the requested path.
/// Returns the path to send them to, or null to let them stay.
///
/// Kept as a pure function so every rule is unit-tested without a router.
String? authRedirect(AuthState state, String location) {
  // Session not checked yet: wait on the splash screen.
  if (state is AuthInitial) {
    return location == AppRoutes.splash ? null : AppRoutes.splash;
  }

  final signedIn = state is Authenticated;
  final onPublicPage = AppRoutes.public.contains(location);

  if (!signedIn) {
    // Loading and error states stay on the login/sign-up form they came from.
    return onPublicPage ? null : AppRoutes.login;
  }

  // Signed in: leave the splash, login and sign-up screens.
  if (onPublicPage || location == AppRoutes.splash) return AppRoutes.home;
  return null;
}

/// Makes GoRouter re-check its redirect whenever [stream] emits.
class StreamRefreshListenable extends ChangeNotifier {
  StreamRefreshListenable(Stream<dynamic> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

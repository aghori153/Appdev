import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/auth/presentation/cubit/auth_cubit.dart';
import 'app_routes.dart';

/// Decides where the user may be, given the session and the requested path.
/// Returns the path to send them to, or null to let them stay.
///
/// Kept as a pure function so every rule is unit-tested without a router.
/// [seenIntro] is false on a phone that hasn't seen the three intro screens:
/// they come first, before login.
String? authRedirect(
  AuthState state,
  String location, {
  bool seenIntro = true,
}) {
  // Session not checked yet: wait on the splash screen.
  if (state is AuthInitial) {
    return location == AppRoutes.splash ? null : AppRoutes.splash;
  }

  // A new phone sees the intro once, whoever is signed in.
  if (!seenIntro) {
    return location == AppRoutes.welcome ? null : AppRoutes.welcome;
  }

  final signedIn = state is Authenticated;
  final onPublicPage = AppRoutes.public.contains(location);

  if (!signedIn) {
    // Loading and error states stay on the login/sign-up form they came from.
    return onPublicPage ? null : AppRoutes.login;
  }

  // A suspended account sees only why; a new inspector only the password
  // form. Suspension comes first: it applies to them too.
  final user = state.user;
  final held = user.suspended
      ? AppRoutes.suspended
      : user.mustChangePassword
      ? AppRoutes.setPassword
      : null;
  if (held != null) return location == held ? null : held;

  // Signed in: leave the splash, intro, login and sign-up screens, and the
  // two screens above once they no longer apply.
  const passing = {
    AppRoutes.splash,
    AppRoutes.setPassword,
    AppRoutes.suspended,
  };
  if (onPublicPage || passing.contains(location)) return AppRoutes.home;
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

import 'package:bidcar/app/router/app_routes.dart';
import 'package:bidcar/app/router/auth_redirect.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/mocks.dart';

void main() {
  group('before the session is known', () {
    test('every route waits on the splash screen', () {
      expect(
        authRedirect(const AuthInitial(), AppRoutes.home),
        AppRoutes.splash,
      );
      expect(
        authRedirect(const AuthInitial(), AppRoutes.login),
        AppRoutes.splash,
      );
      expect(authRedirect(const AuthInitial(), AppRoutes.splash), isNull);
    });
  });

  group('signed out', () {
    test('protected routes go to login', () {
      expect(
        authRedirect(const Unauthenticated(), AppRoutes.home),
        AppRoutes.login,
      );
      expect(
        authRedirect(const Unauthenticated(), AppRoutes.splash),
        AppRoutes.login,
      );
    });

    test(
      'login and sign-up stay put, even while loading or after an error',
      () {
        for (final state in [
          const Unauthenticated(),
          const AuthLoading(),
          const AuthError('Incorrect email or password.'),
        ]) {
          expect(
            authRedirect(state, AppRoutes.login),
            isNull,
            reason: '$state',
          );
          expect(
            authRedirect(state, AppRoutes.signUp),
            isNull,
            reason: '$state',
          );
        }
      },
    );
  });

  group('signed in', () {
    const state = Authenticated(TestUsers.member);

    test('leaves splash, login and sign-up for home', () {
      expect(authRedirect(state, AppRoutes.splash), AppRoutes.home);
      expect(authRedirect(state, AppRoutes.login), AppRoutes.home);
      expect(authRedirect(state, AppRoutes.signUp), AppRoutes.home);
    });

    test('stays on home', () {
      expect(authRedirect(state, AppRoutes.home), isNull);
    });
  });

  group('held accounts', () {
    test('a suspended account sees only the suspended page', () {
      const state = Authenticated(TestUsers.suspended);
      expect(authRedirect(state, AppRoutes.home), AppRoutes.suspended);
      expect(authRedirect(state, AppRoutes.myOffers), AppRoutes.suspended);
      expect(authRedirect(state, AppRoutes.suspended), isNull);
    });

    test('a new inspector must set a password first', () {
      const state = Authenticated(TestUsers.newInspector);
      expect(authRedirect(state, AppRoutes.login), AppRoutes.setPassword);
      expect(authRedirect(state, AppRoutes.home), AppRoutes.setPassword);
      expect(authRedirect(state, AppRoutes.setPassword), isNull);
    });

    test('both pages let go once they no longer apply', () {
      const state = Authenticated(TestUsers.inspector);
      expect(authRedirect(state, AppRoutes.setPassword), AppRoutes.home);
      expect(authRedirect(state, AppRoutes.suspended), AppRoutes.home);
    });
  });

  group('first launch', () {
    test('a new phone sees the intro first, signed in or not', () {
      expect(
        authRedirect(
          const Unauthenticated(),
          AppRoutes.login,
          seenIntro: false,
        ),
        AppRoutes.welcome,
      );
      expect(
        authRedirect(
          const Authenticated(TestUsers.member),
          AppRoutes.home,
          seenIntro: false,
        ),
        AppRoutes.welcome,
      );
    });

    test('stays on the intro while it is showing', () {
      expect(
        authRedirect(
          const Unauthenticated(),
          AppRoutes.welcome,
          seenIntro: false,
        ),
        isNull,
      );
    });

    test('still waits on the splash while the session is checked', () {
      expect(
        authRedirect(const AuthInitial(), AppRoutes.welcome, seenIntro: false),
        AppRoutes.splash,
      );
    });

    test('once seen, the intro sends signed-in members home', () {
      expect(
        authRedirect(const Authenticated(TestUsers.member), AppRoutes.welcome),
        AppRoutes.home,
      );
    });
  });
}

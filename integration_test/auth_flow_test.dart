// End-to-end auth flow on a real device against the Firebase Local Emulator
// Suite. Start the emulators first (`firebase emulators:start`), then run:
//
//   flutter test integration_test --dart-define=USE_EMULATOR=true
import 'package:bidcar/app/app.dart';
import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/prefs/app_prefs.dart';
import 'package:bidcar/core/firebase/firebase_setup.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/auth/presentation/pages/login_page.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    assert(useFirebaseEmulator, 'Run with --dart-define=USE_EMULATOR=true');
    await setUpFirebase();
    await configureDependencies();
    // The intro has its own widget tests; start these flows past it.
    await sl<AppPrefs>().markIntroSeen();
  });

  /// A fresh AuthCubit reading the stored session, like a cold app start.
  AuthCubit freshSession() =>
      AuthCubit(watchAuthState: sl(), signIn: sl(), signUp: sl(), signOut: sl())
        ..start();

  testWidgets('sign up, restart and stay logged in, then log out', (
    tester,
  ) async {
    final email = 'member${DateTime.now().millisecondsSinceEpoch}@bidcar.test';

    // 1. First launch: signed out, so the login screen shows.
    await tester.pumpWidget(
      BidCarApp(
        authCubit: freshSession(),
        favouritesCubit: sl<FavouritesCubit>(),
      ),
    );
    await tester.pumpUntilFound(find.byType(LoginPage));

    // 2. Create an account (everyone is a member who can buy and sell).
    await tester.tap(find.text("Don't have an account? Sign up"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('signup-name')), 'Test Member');
    await tester.enterText(find.byKey(const Key('signup-email')), email);
    await tester.enterText(
      find.byKey(const Key('signup-password')),
      'secret123',
    );
    await tester.tap(find.byKey(const Key('signup-submit')));
    await tester.pumpUntilFound(find.text('Find your next car'));

    // 3. "Restart": throw the app away and start again with a new session
    //    object. The stored Firebase session should log us straight in.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      BidCarApp(
        authCubit: freshSession(),
        favouritesCubit: sl<FavouritesCubit>(),
      ),
    );
    await tester.pumpUntilFound(find.text('Find your next car'));
    expect(find.byType(LoginPage), findsNothing);

    // 4. Log out from the account menu.
    await tester.tap(find.byKey(const Key('account-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpUntilFound(find.byType(LoginPage));
  });
}

extension on WidgetTester {
  /// Pumps frames until [finder] matches, for steps that wait on the network.
  Future<void> pumpUntilFound(
    Finder finder, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await pump(const Duration(milliseconds: 100));
      if (any(finder)) return;
    }
    throw TestFailure('Timed out waiting for $finder');
  }
}

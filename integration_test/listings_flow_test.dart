// End-to-end listings flow against the Firebase Local Emulator Suite, with
// the security rules on. Start the emulators first (see README), then run:
//
//   flutter test integration_test --dart-define=USE_EMULATOR=true
import 'package:bidcar/app/app.dart';
import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/prefs/app_prefs.dart';
import 'package:bidcar/core/firebase/firebase_setup.dart';
import 'package:bidcar/features/auth/domain/usecases/sign_up.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/listings/data/models/listing_model.dart';
import 'package:bidcar/features/listings/data/demo_listings.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'helpers/emulator_admin.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    assert(useFirebaseEmulator, 'Run with --dart-define=USE_EMULATOR=true');
    await setUpFirebase();
    await configureDependencies();
    // The intro has its own widget tests; start these flows past it.
    await sl<AppPrefs>().markIntroSeen();
  });

  testWidgets('a published car appears in search and its price updates live', (
    tester,
  ) async {
    // Published as if by an inspector: members can't create listings.
    final civic = DemoListings.all.first;
    await EmulatorAdmin.set('listings/${civic.id}', ListingModel.toMap(civic));

    final auth = sl<AuthCubit>()..start();
    await tester.pumpWidget(
      BidCarApp(authCubit: auth, favouritesCubit: sl<FavouritesCubit>()),
    );
    await auth.signUp(
      SignUpParams(
        name: 'Test Buyer',
        email: 'buyer${DateTime.now().millisecondsSinceEpoch}@bidcar.test',
        password: 'secret123',
      ),
    );
    await tester.pumpUntilFound(find.text('Find your next car'));

    // Search from the home screen.
    await tester.enterText(find.byKey(const Key('home-search')), 'civic');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpUntilFound(find.text('2019 Honda Civic Oriel'));

    // Change the price in Firestore: the card updates without a refresh.
    await EmulatorAdmin.update('listings/${civic.id}', {
      'askingPrice': 4900000,
    });
    await tester.pumpUntilFound(find.text('Rs 49 lakh'));
  });
}

extension on WidgetTester {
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

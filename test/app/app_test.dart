import 'package:bidcar/app/app.dart';
import 'package:bidcar/app/router/app_router.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/auth/presentation/pages/login_page.dart';
import 'package:bidcar/features/auth/presentation/pages/splash_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/mock_cubits.dart';
import '../helpers/mocks.dart';

Future<void> pumpApp(WidgetTester tester, AuthState state, {String? at}) async {
  final cubit = mockAuthCubit(state);
  await tester.pumpWidget(
    BidCarApp(
      authCubit: cubit,
      router: buildRouter(cubit, initialLocation: at),
    ),
  );
}

void main() {
  testWidgets('shows the splash screen while the session is checked', (
    tester,
  ) async {
    await pumpApp(tester, const AuthInitial());
    await tester.pump();

    expect(find.byType(SplashPage), findsOneWidget);
  });

  testWidgets('signed-out users land on the login screen', (tester) async {
    await pumpApp(tester, const Unauthenticated());
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
  });

  group('home depends on the role', () {
    testWidgets('buyer sees the listings', (tester) async {
      await pumpApp(tester, const Authenticated(TestUsers.buyer));
      await tester.pumpAndSettle();

      expect(find.text('No cars listed yet'), findsOneWidget);
    });

    testWidgets('seller sees their inspection requests', (tester) async {
      await pumpApp(tester, const Authenticated(TestUsers.seller));
      await tester.pumpAndSettle();

      expect(find.text('My cars'), findsOneWidget);
    });

    testWidgets('inspector sees the inspection queue', (tester) async {
      await pumpApp(tester, const Authenticated(TestUsers.inspector));
      await tester.pumpAndSettle();

      expect(find.text('Inspection queue'), findsOneWidget);
    });
  });

  testWidgets('account menu shows the user and logs out', (tester) async {
    final cubit = mockAuthCubit(const Authenticated(TestUsers.seller));
    await tester.pumpWidget(
      BidCarApp(authCubit: cubit, router: buildRouter(cubit)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('account-button')));
    await tester.pumpAndSettle();

    expect(find.text('Sara Ahmed'), findsOneWidget);
    expect(find.textContaining('Seller'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    verify(() => cubit.signOut()).called(1);
  });

  testWidgets('unknown route shows the error view and goes home on retry', (
    tester,
  ) async {
    await pumpApp(tester, const Authenticated(TestUsers.buyer), at: '/nowhere');
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('No cars listed yet'), findsOneWidget);
  });
}

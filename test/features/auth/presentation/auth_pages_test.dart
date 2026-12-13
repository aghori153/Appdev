import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/auth/domain/usecases/sign_up.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/auth/presentation/pages/login_page.dart';
import 'package:bidcar/features/auth/presentation/pages/sign_up_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mock_cubits.dart';

Future<void> pumpPage(WidgetTester tester, Widget page, AuthCubit cubit) {
  // Tall phone screen, so the whole form is visible without scrolling.
  tester.view.physicalSize = const Size(400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  return tester.pumpWidget(
    BlocProvider<AuthCubit>.value(
      value: cubit,
      child: MaterialApp(theme: AppTheme.light, home: page),
    ),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const SignUpParams(
        name: '',
        email: '',
        password: '',
        role: UserRole.buyer,
      ),
    );
  });

  group('LoginPage', () {
    testWidgets('shows validation messages and does not submit empty fields', (
      tester,
    ) async {
      final cubit = mockAuthCubit(const Unauthenticated());
      await pumpPage(tester, const LoginPage(), cubit);

      await tester.tap(find.byKey(const Key('login-submit')));
      await tester.pump();

      expect(find.text('Enter your email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      verifyNever(
        () => cubit.signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    testWidgets('rejects a malformed email', (tester) async {
      final cubit = mockAuthCubit(const Unauthenticated());
      await pumpPage(tester, const LoginPage(), cubit);

      await tester.enterText(find.byKey(const Key('login-email')), 'ali@');
      await tester.enterText(find.byKey(const Key('login-password')), 'x');
      await tester.tap(find.byKey(const Key('login-submit')));
      await tester.pump();

      expect(find.text('Enter a valid email address'), findsOneWidget);
    });

    testWidgets('submits valid input to the cubit', (tester) async {
      final cubit = mockAuthCubit(const Unauthenticated());
      await pumpPage(tester, const LoginPage(), cubit);

      await tester.enterText(
        find.byKey(const Key('login-email')),
        'ali@example.com',
      );
      await tester.enterText(find.byKey(const Key('login-password')), 'pw1234');
      await tester.tap(find.byKey(const Key('login-submit')));
      await tester.pump();

      verify(() => cubit.signIn(email: 'ali@example.com', password: 'pw1234'))
          .called(1);
    });

    testWidgets('shows the error banner on wrong password', (tester) async {
      final cubit = mockAuthCubit(
        const AuthError('Incorrect email or password.'),
      );
      await pumpPage(tester, const LoginPage(), cubit);

      expect(find.byKey(const Key('error-banner')), findsOneWidget);
      expect(find.text('Incorrect email or password.'), findsOneWidget);
    });

    testWidgets('shows a spinner and disables the button while loading', (
      tester,
    ) async {
      final cubit = mockAuthCubit(const AuthLoading());
      await pumpPage(tester, const LoginPage(), cubit);

      final button = tester.widget<FilledButton>(
        find.descendant(
          of: find.byKey(const Key('login-submit')),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('SignUpPage', () {
    testWidgets('offers only the buyer and seller roles', (tester) async {
      final cubit = mockAuthCubit(const Unauthenticated());
      await pumpPage(tester, const SignUpPage(), cubit);

      expect(find.text('Buy'), findsOneWidget);
      expect(find.text('Sell'), findsOneWidget);
      expect(find.text('Inspector'), findsNothing);
    });

    testWidgets('validates every field', (tester) async {
      final cubit = mockAuthCubit(const Unauthenticated());
      await pumpPage(tester, const SignUpPage(), cubit);

      await tester.enterText(find.byKey(const Key('signup-password')), '123');
      await tester.tap(find.byKey(const Key('signup-submit')));
      await tester.pump();

      expect(find.text('Enter your name'), findsOneWidget);
      expect(find.text('Enter your email'), findsOneWidget);
      expect(find.text('Use at least 6 characters'), findsOneWidget);
      verifyNever(() => cubit.signUp(any()));
    });

    testWidgets('submits the chosen role', (tester) async {
      final cubit = mockAuthCubit(const Unauthenticated());
      when(() => cubit.signUp(any())).thenAnswer((_) async {});
      await pumpPage(tester, const SignUpPage(), cubit);

      await tester.tap(find.text('Sell'));
      await tester.enterText(
        find.byKey(const Key('signup-name')),
        'Sara Ahmed',
      );
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'sara@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('signup-password')),
        'secret123',
      );
      await tester.tap(find.byKey(const Key('signup-submit')));
      await tester.pump();

      verify(
        () => cubit.signUp(
          const SignUpParams(
            name: 'Sara Ahmed',
            email: 'sara@example.com',
            password: 'secret123',
            role: UserRole.seller,
          ),
        ),
      ).called(1);
    });
  });
}

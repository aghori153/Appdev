import 'dart:async';

import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/auth/domain/usecases/session_usecases.dart';
import 'package:bidcar/features/auth/domain/usecases/sign_in.dart';
import 'package:bidcar/features/auth/domain/usecases/sign_up.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  late MockAuthRepository repository;
  late StreamController<AppUser?> session;

  setUpAll(() => registerFallbackValue(UserRole.buyer));

  setUp(() {
    repository = MockAuthRepository();
    session = StreamController<AppUser?>.broadcast();
    when(() => repository.watchAuthState()).thenAnswer((_) => session.stream);
  });

  tearDown(() => session.close());

  AuthCubit buildCubit() => AuthCubit(
    watchAuthState: WatchAuthState(repository),
    signIn: SignIn(repository),
    signUp: SignUp(repository),
    signOut: SignOut(repository),
  );

  void stubSignIn(Either<Failure, AppUser> result) {
    when(
      () => repository.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => result);
  }

  test('starts in AuthInitial', () {
    expect(buildCubit().state, const AuthInitial());
  });

  group('start', () {
    blocTest<AuthCubit, AuthState>(
      'restores a stored session',
      build: buildCubit,
      act: (cubit) {
        cubit.start();
        session.add(TestUsers.seller);
      },
      expect: () => [const Authenticated(TestUsers.seller)],
    );

    blocTest<AuthCubit, AuthState>(
      'reports signed out when there is no session',
      build: buildCubit,
      act: (cubit) {
        cubit.start();
        session.add(null);
      },
      expect: () => [const Unauthenticated()],
    );
  });

  group('signIn', () {
    blocTest<AuthCubit, AuthState>(
      'emits loading then authenticated',
      setUp: () => stubSignIn(const Right(TestUsers.buyer)),
      build: buildCubit,
      act: (cubit) =>
          cubit.signIn(email: 'ali@example.com', password: 'pw1234'),
      expect: () => [const AuthLoading(), const Authenticated(TestUsers.buyer)],
    );

    blocTest<AuthCubit, AuthState>(
      'emits loading then the error message on wrong password',
      setUp: () =>
          stubSignIn(const Left(AuthFailure('Incorrect email or password.'))),
      build: buildCubit,
      act: (cubit) =>
          cubit.signIn(email: 'ali@example.com', password: 'nope12'),
      expect: () => [
        const AuthLoading(),
        const AuthError('Incorrect email or password.'),
      ],
    );
  });

  group('signUp', () {
    const params = SignUpParams(
      name: 'Sara Ahmed',
      email: 'sara@example.com',
      password: 'secret123',
      role: UserRole.seller,
    );

    blocTest<AuthCubit, AuthState>(
      'ignores the brief "no profile yet" event while signing up',
      setUp: () {
        when(
          () => repository.signUp(
            name: any(named: 'name'),
            email: any(named: 'email'),
            password: any(named: 'password'),
            role: any(named: 'role'),
          ),
        ).thenAnswer((_) async {
          // Firebase reports the new account before the profile exists.
          session.add(null);
          await Future<void>.delayed(Duration.zero);
          return const Right(TestUsers.seller);
        });
      },
      build: buildCubit,
      act: (cubit) {
        cubit.start();
        return cubit.signUp(params);
      },
      expect: () => [
        const AuthLoading(),
        const Authenticated(TestUsers.seller),
      ],
    );

    blocTest<AuthCubit, AuthState>(
      'emits the validation error for the inspector role',
      build: buildCubit,
      act: (cubit) => cubit.signUp(
        const SignUpParams(
          name: 'Omar',
          email: 'omar@example.com',
          password: 'secret123',
          role: UserRole.inspector,
        ),
      ),
      expect: () => [
        const AuthLoading(),
        const AuthError('Inspector accounts are created by BidCar staff.'),
      ],
    );
  });

  group('signOut', () {
    blocTest<AuthCubit, AuthState>(
      'emits loading then unauthenticated',
      setUp: () =>
          when(() => repository.signOut())
              .thenAnswer((_) async => const Right(unit)),
      build: buildCubit,
      seed: () => const Authenticated(TestUsers.buyer),
      act: (cubit) => cubit.signOut(),
      expect: () => [const AuthLoading(), const Unauthenticated()],
    );
  });

  blocTest<AuthCubit, AuthState>(
    'clearError returns to unauthenticated',
    build: buildCubit,
    seed: () => const AuthError('Incorrect email or password.'),
    act: (cubit) => cubit.clearError(),
    expect: () => [const Unauthenticated()],
  );
}

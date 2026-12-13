import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/auth/domain/usecases/session_usecases.dart';
import 'package:bidcar/features/auth/domain/usecases/sign_in.dart';
import 'package:bidcar/features/auth/domain/usecases/sign_up.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  late MockAuthRepository repository;

  setUpAll(() => registerFallbackValue(UserRole.buyer));
  setUp(() => repository = MockAuthRepository());

  group('SignUp', () {
    late SignUp signUp;
    setUp(() => signUp = SignUp(repository));

    const valid = SignUpParams(
      name: '  Ali Khan ',
      email: ' ali@example.com ',
      password: 'secret123',
      role: UserRole.buyer,
    );

    test(
      'passes trimmed values to the repository and returns the user',
      () async {
        when(
          () => repository.signUp(
            name: any(named: 'name'),
            email: any(named: 'email'),
            password: any(named: 'password'),
            role: any(named: 'role'),
          ),
        ).thenAnswer((_) async => const Right(TestUsers.buyer));

        final result = await signUp(valid);

        expect(result, const Right(TestUsers.buyer));
        verify(
          () => repository.signUp(
            name: 'Ali Khan',
            email: 'ali@example.com',
            password: 'secret123',
            role: UserRole.buyer,
          ),
        ).called(1);
      },
    );

    test('refuses the inspector role without calling the repository', () async {
      final result = await signUp(
        const SignUpParams(
          name: 'Omar',
          email: 'omar@example.com',
          password: 'secret123',
          role: UserRole.inspector,
        ),
      );

      expect(result.getLeft().toNullable(), isA<ValidationFailure>());
      verifyZeroInteractions(repository);
    });

    test('refuses a short password without calling the repository', () async {
      final result = await signUp(
        const SignUpParams(
          name: 'Ali',
          email: 'ali@example.com',
          password: '123',
          role: UserRole.seller,
        ),
      );

      expect(
        result,
        const Left<Failure, Never>(
          ValidationFailure('Use at least 6 characters'),
        ),
      );
      verifyZeroInteractions(repository);
    });

    test('passes repository failures through', () async {
      when(
        () => repository.signUp(
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          role: any(named: 'role'),
        ),
      ).thenAnswer(
        (_) async => const Left(AuthFailure('Email already in use')),
      );

      expect(
        await signUp(valid),
        const Left<Failure, Never>(AuthFailure('Email already in use')),
      );
    });
  });

  group('SignIn', () {
    late SignIn signIn;
    setUp(() => signIn = SignIn(repository));

    test('returns the user from the repository', () async {
      when(
        () => repository.signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Right(TestUsers.seller));

      final result = await signIn(
        const SignInParams(email: ' sara@example.com', password: 'pw1234'),
      );

      expect(result, const Right(TestUsers.seller));
      verify(
        () => repository.signIn(email: 'sara@example.com', password: 'pw1234'),
      ).called(1);
    });

    test('refuses an empty password without calling the repository', () async {
      final result = await signIn(
        const SignInParams(email: 'sara@example.com', password: ''),
      );

      expect(result.isLeft(), isTrue);
      verifyZeroInteractions(repository);
    });
  });

  group('session use cases', () {
    test('SignOut delegates to the repository', () async {
      when(() => repository.signOut())
          .thenAnswer((_) async => const Right(unit));

      expect(await SignOut(repository)(), const Right(unit));
      verify(() => repository.signOut()).called(1);
    });

    test('GetCurrentUser returns the stored session', () async {
      when(() => repository.currentUser())
          .thenAnswer((_) async => const Right(TestUsers.buyer));

      expect(await GetCurrentUser(repository)(), const Right(TestUsers.buyer));
    });

    test('WatchAuthState forwards the repository stream', () {
      when(() => repository.watchAuthState())
          .thenAnswer((_) => Stream.fromIterable([null, TestUsers.buyer]));

      expect(
        WatchAuthState(repository)(),
        emitsInOrder([null, TestUsers.buyer, emitsDone]),
      );
    });
  });

  test('UserRole.fromName falls back to buyer for unknown values', () {
    expect(UserRole.fromName('seller'), UserRole.seller);
    expect(UserRole.fromName('admin'), UserRole.buyer);
    expect(UserRole.fromName(null), UserRole.buyer);
  });
}

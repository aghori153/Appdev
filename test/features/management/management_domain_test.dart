import 'dart:math';

import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/features/auth/domain/usecases/change_password.dart';
import 'package:bidcar/features/management/domain/password_generator.dart';
import 'package:bidcar/features/management/domain/usecases/management_usecases.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockManagementRepository repository;
  setUp(() => repository = MockManagementRepository());

  group('PasswordGenerator', () {
    test('has 12 characters, one of each kind, and no look-alikes', () {
      final make = PasswordGenerator();
      for (var i = 0; i < 500; i++) {
        final p = make();
        expect(p, hasLength(12));
        expect(p, matches(RegExp('[A-Z]')));
        expect(p, matches(RegExp('[a-z]')));
        expect(p, matches(RegExp('[0-9]')));
        expect(p, isNot(matches(RegExp('[0O1lI]'))));
      }
    });

    test("doesn't repeat itself", () {
      final make = PasswordGenerator();
      expect({for (var i = 0; i < 500; i++) make()}, hasLength(500));
    });

    test('the guaranteed characters are not always in front', () {
      final make = PasswordGenerator(Random(1));
      final firsts = {for (var i = 0; i < 100; i++) make()[0]};
      expect(firsts.any((c) => RegExp('[a-z0-9]').hasMatch(c)), isTrue);
    });
  });

  group('CreateInspector', () {
    test('returns the same password it created the account with', () async {
      when(
        () => repository.createInspector(
          managerId: any(named: 'managerId'),
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Right(unit));

      final result = await CreateInspector(repository, PasswordGenerator())(
        managerId: 'm',
        name: ' Bilal ',
        email: ' bilal@bidcar.pk ',
      );

      final login = result.getRight().toNullable()!;
      verify(
        () => repository.createInspector(
          managerId: 'm',
          name: 'Bilal',
          email: 'bilal@bidcar.pk',
          password: login.password,
        ),
      ).called(1);
      expect(login.toString(), isNot(contains(login.password)));
    });

    test('refuses a bad email before touching Firebase', () async {
      final result = await CreateInspector(repository, PasswordGenerator())(
        managerId: 'm',
        name: 'Bilal',
        email: 'bilal',
      );
      expect(result.getLeft().toNullable(), isA<ValidationFailure>());
      verifyZeroInteractions(repository);
    });
  });

  test('suspending a member needs a reason', () async {
    final result = await SetSuspended(repository)(
      user: TestUsers.member,
      suspended: true,
      reason: '  ',
    );
    expect(result.isLeft(), isTrue);
    verifyZeroInteractions(repository);
  });

  test('taking a car down needs a reason', () async {
    final result = await TakeDownListing(repository)(
      listingId: 'l1',
      reason: '',
    );
    expect(result.isLeft(), isTrue);
    verifyZeroInteractions(repository);
  });

  test('the new password must be longer and different', () {
    expect(ChangePassword.validate('short', 'x'), isNotNull);
    expect(ChangePassword.validate('sameagain', 'sameagain'), isNotNull);
    expect(ChangePassword.validate('my-own-secret', 'Temp1234'), isNull);
  });
}

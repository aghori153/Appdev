import 'package:bidcar/core/error/failures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('failures with the same type and message are equal', () {
    expect(
      const AuthFailure('Wrong password'),
      const AuthFailure('Wrong password'),
    );
    expect(const NetworkFailure(), const NetworkFailure());
  });

  test('failures with different messages are not equal', () {
    expect(
      const ValidationFailure('Bid too low'),
      isNot(const ValidationFailure('Car already sold')),
    );
  });

  test('default messages are user-facing', () {
    expect(const PermissionFailure().message, contains('permission'));
    expect(const NotFoundFailure().message, isNotEmpty);
  });
}

import 'package:bidcar/features/auth/domain/auth_validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('email', () {
    test('requires a value', () {
      expect(AuthValidators.email(''), 'Enter your email');
      expect(AuthValidators.email('   '), 'Enter your email');
      expect(AuthValidators.email(null), 'Enter your email');
    });

    test('rejects malformed addresses', () {
      for (final bad in [
        'ali',
        'ali@',
        'ali@example',
        '@example.com',
        'a b@x.com',
      ]) {
        expect(
          AuthValidators.email(bad),
          'Enter a valid email address',
          reason: bad,
        );
      }
    });

    test('accepts valid addresses, ignoring surrounding spaces', () {
      expect(AuthValidators.email('ali@example.com'), isNull);
      expect(AuthValidators.email('  sara.ahmed@iba.edu.pk '), isNull);
    });
  });

  group('password', () {
    test('requires a value', () {
      expect(AuthValidators.password(''), 'Enter your password');
    });

    test('requires at least six characters', () {
      expect(AuthValidators.password('12345'), 'Use at least 6 characters');
      expect(AuthValidators.password('123456'), isNull);
    });
  });

  group('name', () {
    test('requires at least two characters after trimming', () {
      expect(AuthValidators.name(''), 'Enter your name');
      expect(AuthValidators.name(' A '), 'Name is too short');
      expect(AuthValidators.name('Ali'), isNull);
    });
  });
}

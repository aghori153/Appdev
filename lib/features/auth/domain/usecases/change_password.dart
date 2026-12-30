import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../auth_validators.dart';
import '../repositories/auth_repository.dart';

/// Swaps the generated password for one only the inspector knows.
class ChangePassword {
  const ChangePassword(this._repository);

  final AuthRepository _repository;

  /// Longer than the sign-up minimum: this account publishes listings.
  static const minLength = 8;

  static String? validate(String? next, String current) {
    if (next == null || next.isEmpty) return 'Choose a password';
    if (next.length < minLength) return 'Use at least $minLength characters';
    if (next == current) return 'Choose a different one from the temporary one';
    return null;
  }

  Future<Either<Failure, Unit>> call({
    required String current,
    required String next,
  }) async {
    final error = AuthValidators.password(current) ?? validate(next, current);
    if (error != null) return Left(ValidationFailure(error));
    return _repository.changePassword(current: current, next: next);
  }
}

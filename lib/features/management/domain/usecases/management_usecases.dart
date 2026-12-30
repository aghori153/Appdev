import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../auth/domain/auth_validators.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../entities/new_inspector.dart';
import '../password_generator.dart';
import '../repositories/management_repository.dart';

/// A reason the person affected will read: needed, and short.
abstract final class ManagementRules {
  static const maxReason = 200;

  static String? reason(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Give a reason; they will see it';
    if (text.length > maxReason) return 'Keep it under $maxReason characters';
    return null;
  }
}

class WatchPeople {
  const WatchPeople(this._repository);

  final ManagementRepository _repository;

  Stream<Either<Failure, List<AppUser>>> call(UserRole role) =>
      _repository.watchPeople(role);
}

/// Creates an inspector with a generated password, and returns the login to
/// hand over. That return value is the only time the password is seen.
class CreateInspector {
  const CreateInspector(this._repository, this._generatePassword);

  final ManagementRepository _repository;
  final PasswordGenerator _generatePassword;

  Future<Either<Failure, NewInspector>> call({
    required String managerId,
    required String name,
    required String email,
  }) async {
    final error = AuthValidators.name(name) ?? AuthValidators.email(email);
    if (error != null) return Left(ValidationFailure(error));

    final login = NewInspector(
      name: name.trim(),
      email: email.trim(),
      password: _generatePassword(),
    );
    final result = await _repository.createInspector(
      managerId: managerId,
      name: login.name,
      email: login.email,
      password: login.password,
    );
    return result.map((_) => login);
  }
}

class SetSuspended {
  const SetSuspended(this._repository);

  final ManagementRepository _repository;

  /// Members get a [reason] when suspended; it's optional for staff.
  Future<Either<Failure, Unit>> call({
    required AppUser user,
    required bool suspended,
    String? reason,
  }) async {
    if (suspended && user.role == UserRole.user) {
      final error = ManagementRules.reason(reason);
      if (error != null) return Left(ValidationFailure(error));
    }
    return _repository.setSuspended(
      uid: user.uid,
      suspended: suspended,
      reason: reason?.trim(),
    );
  }
}

class AssignInspection {
  const AssignInspection(this._repository);

  final ManagementRepository _repository;

  Future<Either<Failure, Unit>> call({
    required String requestId,
    AppUser? inspector,
  }) => _repository.assign(requestId: requestId, inspector: inspector);
}

class TakeDownListing {
  const TakeDownListing(this._repository);

  final ManagementRepository _repository;

  Future<Either<Failure, Unit>> call({
    required String listingId,
    required String reason,
  }) async {
    final error = ManagementRules.reason(reason);
    if (error != null) return Left(ValidationFailure(error));
    return _repository.takeDown(listingId: listingId, reason: reason.trim());
  }
}

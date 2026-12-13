import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../auth_validators.dart';
import '../entities/app_user.dart';
import '../entities/user_role.dart';
import '../repositories/auth_repository.dart';

class SignUpParams extends Equatable {
  const SignUpParams({
    required this.name,
    required this.email,
    required this.password,
    required this.role,
  });

  final String name;
  final String email;
  final String password;
  final UserRole role;

  @override
  List<Object?> get props => [name, email, password, role];
}

/// Creates an account. Checks the inputs first, and refuses the inspector
/// role: inspectors are BidCar staff, set up by an admin.
class SignUp {
  const SignUp(this._repository);

  final AuthRepository _repository;

  Future<Either<Failure, AppUser>> call(SignUpParams params) async {
    final error =
        AuthValidators.name(params.name) ??
        AuthValidators.email(params.email) ??
        AuthValidators.password(params.password);
    if (error != null) return Left(ValidationFailure(error));

    if (!UserRole.selfService.contains(params.role)) {
      return const Left(
        ValidationFailure('Inspector accounts are created by BidCar staff.'),
      );
    }

    return _repository.signUp(
      name: params.name.trim(),
      email: params.email.trim(),
      password: params.password,
      role: params.role,
    );
  }
}

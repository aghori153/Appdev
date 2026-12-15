import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../auth_validators.dart';
import '../entities/app_user.dart';
import '../repositories/auth_repository.dart';

class SignUpParams extends Equatable {
  const SignUpParams({
    required this.name,
    required this.email,
    required this.password,
  });

  final String name;
  final String email;
  final String password;

  @override
  List<Object?> get props => [name, email, password];
}

/// Creates an account. Every new account is a general user who can both buy
/// and sell, so there is no role to choose. Inputs are checked first.
class SignUp {
  const SignUp(this._repository);

  final AuthRepository _repository;

  Future<Either<Failure, AppUser>> call(SignUpParams params) async {
    final error =
        AuthValidators.name(params.name) ??
        AuthValidators.email(params.email) ??
        AuthValidators.password(params.password);
    if (error != null) return Left(ValidationFailure(error));

    return _repository.signUp(
      name: params.name.trim(),
      email: params.email.trim(),
      password: params.password,
    );
  }
}

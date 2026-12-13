import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../auth_validators.dart';
import '../entities/app_user.dart';
import '../repositories/auth_repository.dart';

class SignInParams extends Equatable {
  const SignInParams({required this.email, required this.password});

  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

/// Logs in with email and password.
class SignIn {
  const SignIn(this._repository);

  final AuthRepository _repository;

  Future<Either<Failure, AppUser>> call(SignInParams params) async {
    final emailError = AuthValidators.email(params.email);
    if (emailError != null) return Left(ValidationFailure(emailError));
    if (params.password.isEmpty) {
      return const Left(ValidationFailure('Enter your password'));
    }

    return _repository.signIn(
      email: params.email.trim(),
      password: params.password,
    );
  }
}

import '../entities/app_user.dart';
import '../failures/auth_failure.dart';
import '../repositories/auth_repository.dart';

class SignUp {
  const SignUp(this._repository);

  final AuthRepository _repository;

  Future<AppUser> call({required String email, required String password}) {
    if (email.trim().isEmpty || password.isEmpty) {
      throw const AuthFailure('Enter your email and password.');
    }
    if (password.length < 6) {
      throw const AuthFailure('Password must be at least 6 characters.');
    }
    return _repository.signUp(email: email.trim(), password: password);
  }
}

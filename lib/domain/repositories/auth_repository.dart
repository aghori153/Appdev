import '../entities/app_user.dart';

abstract class AuthRepository {
  Stream<String?> watchUid();

  Stream<AppUser?> watchProfile(String uid);

  Future<void> signIn(String email, String password);

  Future<void> signUp(String name, String email, String password);

  Future<void> signOut();
}

class EmailDomain {
  static const String allowed = 'iba.edu.pk';

  static final RegExp _pattern = RegExp(
    r'^[^@\s]+@([a-z0-9-]+\.)*iba\.edu\.pk$',
  );

  static bool isAllowed(String email) =>
      _pattern.hasMatch(email.trim().toLowerCase());
}

class InvalidEmailDomainError implements Exception {
  const InvalidEmailDomainError();

  String get message => 'Use your university email (${EmailDomain.allowed}).';
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;
}

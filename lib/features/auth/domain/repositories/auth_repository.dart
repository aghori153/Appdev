import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/app_user.dart';

/// What the app needs from an auth backend. The domain depends only on this
/// interface; `AuthRepositoryImpl` implements it with Firebase.
abstract interface class AuthRepository {
  /// Emits the signed-in user, or null when signed out. Emits the stored
  /// session on start, so a restarted app stays logged in.
  Stream<AppUser?> watchAuthState();

  Future<Either<Failure, AppUser?>> currentUser();

  Future<Either<Failure, AppUser>> signIn({
    required String email,
    required String password,
  });

  /// Creates the Firebase account and a `users/{uid}` profile as a general
  /// user. Inspector accounts are never created here.
  Future<Either<Failure, AppUser>> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<Either<Failure, Unit>> signOut();

  /// Replaces the signed-in user's [current] password with [next].
  Future<Either<Failure, Unit>> changePassword({
    required String current,
    required String next,
  });
}

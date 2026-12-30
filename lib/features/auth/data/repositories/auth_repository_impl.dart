import 'package:firebase_auth/firebase_auth.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/firestore_errors.dart' as firestore;
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

/// Firebase implementation of [AuthRepository]. Its job is to call the data
/// source and turn every exception into a [Failure] with a message the user
/// can understand.
class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remote);

  final AuthRemoteDataSource _remote;

  @override
  Stream<AppUser?> watchAuthState() {
    return _remote
        .watchUser()
        .map((model) => model?.toEntity())
        .handleError((Object _) {});
  }

  @override
  Future<Either<Failure, AppUser?>> currentUser() {
    return _guard(() async => (await _remote.currentUser())?.toEntity());
  }

  @override
  Future<Either<Failure, AppUser>> signIn({
    required String email,
    required String password,
  }) {
    return _guard(
      () async =>
          (await _remote.signIn(email: email, password: password)).toEntity(),
    );
  }

  @override
  Future<Either<Failure, AppUser>> signUp({
    required String name,
    required String email,
    required String password,
  }) {
    return _guard(
      () async => (await _remote.signUp(
        name: name,
        email: email,
        password: password,
      )).toEntity(),
    );
  }

  @override
  Future<Either<Failure, Unit>> signOut() {
    return _guard(() async {
      await _remote.signOut();
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> changePassword({
    required String current,
    required String next,
  }) async {
    final result = await _guard(() async {
      await _remote.changePassword(current: current, next: next);
      return unit;
    });
    // "Incorrect email or password" makes no sense here: there's no email.
    return result.mapLeft(
      (f) => f == mapAuthError('wrong-password')
          ? const AuthFailure('The temporary password is not right.')
          : f,
    );
  }

  /// Runs [action] and maps any exception to a [Failure].
  Future<Either<Failure, T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Right(await action());
    } on FirebaseAuthException catch (e) {
      return Left(mapAuthError(e.code));
    } on FirebaseException catch (e) {
      return Left(mapFirestoreError(e.code));
    } on ProfileNotFoundException {
      return const Left(
        AuthFailure("We couldn't load your profile. Please sign up again."),
      );
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  /// Firebase Auth error codes to user-facing failures. Wrong email and
  /// wrong password share one message, so the app doesn't reveal which
  /// emails have accounts.
  static Failure mapAuthError(String code) {
    return switch (code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'invalid-email' => const AuthFailure('Incorrect email or password.'),
      'email-already-in-use' => const AuthFailure(
        'An account with this email already exists.',
      ),
      'weak-password' => const AuthFailure(
        'Choose a stronger password (at least 6 characters).',
      ),
      'user-disabled' => const AuthFailure('This account has been disabled.'),
      'too-many-requests' => const AuthFailure(
        'Too many attempts. Try again in a few minutes.',
      ),
      'network-request-failed' => const NetworkFailure(),
      _ => const AuthFailure('Something went wrong. Please try again.'),
    };
  }

  static Failure mapFirestoreError(String code) =>
      firestore.mapFirestoreError(code);
}

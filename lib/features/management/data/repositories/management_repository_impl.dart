import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/error/firestore_errors.dart';
import '../../../auth/data/repositories/auth_repository_impl.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../domain/repositories/management_repository.dart';
import '../datasources/management_remote_data_source.dart';

class ManagementRepositoryImpl implements ManagementRepository {
  const ManagementRepositoryImpl(this._remote);

  final ManagementRemoteDataSource _remote;

  @override
  Stream<Either<Failure, List<AppUser>>> watchPeople(UserRole role) => _remote
      .watchPeople(role)
      .transform(
        StreamTransformer.fromHandlers(
          handleData: (people, sink) => sink.add(Right(people)),
          handleError: (error, _, sink) => sink.add(
            Left(
              error is FirebaseException
                  ? mapFirestoreError(error.code)
                  : const ServerFailure(),
            ),
          ),
        ),
      );

  @override
  Future<Either<Failure, Unit>> createInspector({
    required String managerId,
    required String name,
    required String email,
    required String password,
  }) => _guard(
    () => _remote.createInspector(
      managerId: managerId,
      name: name,
      email: email,
      password: password,
    ),
  );

  @override
  Future<Either<Failure, Unit>> setSuspended({
    required String uid,
    required bool suspended,
    String? reason,
  }) => _guard(
    () => _remote.setSuspended(uid: uid, suspended: suspended, reason: reason),
  );

  @override
  Future<Either<Failure, Unit>> assign({
    required String requestId,
    AppUser? inspector,
  }) =>
      _guard(() => _remote.assign(requestId: requestId, inspector: inspector));

  @override
  Future<Either<Failure, Unit>> takeDown({
    required String listingId,
    required String reason,
  }) => _guard(() => _remote.takeDown(listingId: listingId, reason: reason));

  static Future<Either<Failure, Unit>> _guard(
    Future<void> Function() action,
  ) async {
    try {
      await action();
      return const Right(unit);
    } on ManagementRuleException catch (e) {
      return Left(ValidationFailure(e.message));
    } on FirebaseAuthException catch (e) {
      // "Incorrect email or password" is for logging in, not for this form.
      return Left(
        e.code == 'invalid-email'
            ? const AuthFailure('Enter a valid email address')
            : AuthRepositoryImpl.mapAuthError(e.code),
      );
    } on FirebaseException catch (e) {
      return Left(mapFirestoreError(e.code));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }
}

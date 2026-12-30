import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/domain/entities/user_role.dart';

/// What a manager can do. The security rules check every one of these
/// again, so a changed app gains nothing.
abstract interface class ManagementRepository {
  /// Everyone with [role], by name.
  Stream<Either<Failure, List<AppUser>>> watchPeople(UserRole role);

  /// Creates the login and the inspector's profile, together or not at all.
  Future<Either<Failure, Unit>> createInspector({
    required String managerId,
    required String name,
    required String email,
    required String password,
  });

  /// Suspending an inspector also puts their unfinished inspections back in
  /// the queue.
  Future<Either<Failure, Unit>> setSuspended({
    required String uid,
    required bool suspended,
    String? reason,
  });

  /// Gives a request to [inspector], or back to the queue when null.
  Future<Either<Failure, Unit>> assign({
    required String requestId,
    AppUser? inspector,
  });

  /// Takes a live listing off BidCar and tells its seller why.
  Future<Either<Failure, Unit>> takeDown({
    required String listingId,
    required String reason,
  });
}

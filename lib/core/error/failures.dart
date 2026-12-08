import 'package:equatable/equatable.dart';

/// Every use case returns `Either<Failure, T>`. The data layer turns
/// exceptions (Firebase, network) into one of these, so the domain and
/// presentation layers never see a FirebaseException.
sealed class Failure extends Equatable {
  const Failure(this.message);

  /// A message that is safe to show to the user.
  final String message;

  @override
  List<Object?> get props => [message];
}

/// No connection, or the request timed out.
final class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'No internet connection. Check your network and try again.',
  ]);
}

/// The backend returned an error.
final class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Something went wrong on our side.']);
}

/// Wrong credentials, expired session, email already in use, and so on.
final class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

/// Security rules refused the action (acting as someone else).
final class PermissionFailure extends Failure {
  const PermissionFailure([
    super.message = "You don't have permission to do that.",
  ]);
}

/// A business rule was broken, e.g. a bid lower than the highest bid.
final class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

/// The requested item does not exist (deleted listing, unknown user).
final class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = "We couldn't find that."]);
}

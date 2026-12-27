import 'failures.dart';

/// Firestore error codes to user-facing failures. Shared by every
/// repository that talks to Firestore.
Failure mapFirestoreError(String code) {
  return switch (code) {
    'permission-denied' => const PermissionFailure(),
    'unavailable' || 'deadline-exceeded' => const NetworkFailure(),
    'not-found' => const NotFoundFailure(),
    _ => const ServerFailure(),
  };
}

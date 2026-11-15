import '../domain/booking_errors.dart';
import '../domain/repositories/auth_repository.dart';

String errorText(Object error) {
  return switch (error) {
    final BookingError e => e.message,
    final InvalidEmailDomainError e => e.message,
    final AuthFailure e => e.message,
    _ => 'Something went wrong. Please try again.',
  };
}

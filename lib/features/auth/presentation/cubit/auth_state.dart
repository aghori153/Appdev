part of 'auth_cubit.dart';

/// The app's session. The router reads it to decide which screen to show.
sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

/// The stored session hasn't been checked yet (splash screen).
final class AuthInitial extends AuthState {
  const AuthInitial();
}

/// Signing in, signing up or signing out.
final class AuthLoading extends AuthState {
  const AuthLoading();
}

final class Authenticated extends AuthState {
  const Authenticated(this.user);

  final AppUser user;

  @override
  List<Object?> get props => [user];
}

final class Unauthenticated extends AuthState {
  const Unauthenticated();
}

/// The last action failed. The user is still signed out.
final class AuthError extends AuthState {
  const AuthError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

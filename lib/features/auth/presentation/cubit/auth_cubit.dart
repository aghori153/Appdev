import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/usecases/session_usecases.dart';
import '../../domain/usecases/sign_in.dart';
import '../../domain/usecases/sign_up.dart';

part 'auth_state.dart';

/// Holds the session for the whole app. It listens to Firebase's auth stream
/// (so a restarted app stays logged in) and runs sign in, sign up and sign out.
class AuthCubit extends Cubit<AuthState> {
  AuthCubit({
    required this._watchAuthState,
    required this._signIn,
    required this._signUp,
    required this._signOut,
  }) : super(const AuthInitial());

  final WatchAuthState _watchAuthState;
  final SignIn _signIn;
  final SignUp _signUp;
  final SignOut _signOut;
  StreamSubscription<AppUser?>? _subscription;

  /// Starts following the stored session. Call once at app start.
  void start() {
    _subscription ??= _watchAuthState().listen(_onAuthChanged);
  }

  void _onAuthChanged(AppUser? user) {
    if (user != null) {
      emit(Authenticated(user));
    } else if (state is! AuthLoading) {
      // While signing up, Firebase briefly reports "no profile yet"; the
      // sign-up result decides the state instead.
      emit(const Unauthenticated());
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    emit(const AuthLoading());
    final result = await _signIn(
      SignInParams(email: email, password: password),
    );
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (user) => emit(Authenticated(user)),
    );
  }

  Future<void> signUp(SignUpParams params) async {
    emit(const AuthLoading());
    final result = await _signUp(params);
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (user) => emit(Authenticated(user)),
    );
  }

  Future<void> signOut() async {
    emit(const AuthLoading());
    final result = await _signOut();
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (_) => emit(const Unauthenticated()),
    );
  }

  /// Clears an error banner, e.g. when the user starts typing again.
  void clearError() {
    if (state is AuthError) emit(const Unauthenticated());
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/failures/auth_failure.dart';
import '../../domain/usecases/sign_in.dart';
import '../../domain/usecases/sign_out.dart';
import '../../domain/usecases/sign_up.dart';
import '../../domain/usecases/watch_auth_state.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({
    required WatchAuthState watchAuthState,
    required SignIn signIn,
    required SignUp signUp,
    required SignOut signOut,
  })  : _signInUseCase = signIn,
        _signUpUseCase = signUp,
        _signOutUseCase = signOut,
        super(const AuthInitial()) {
    _subscription = watchAuthState().listen(_onUserChanged);
  }

  final SignIn _signInUseCase;
  final SignUp _signUpUseCase;
  final SignOut _signOutUseCase;
  late final StreamSubscription<AppUser?> _subscription;

  void _onUserChanged(AppUser? user) {
    emit(user == null ? const Unauthenticated() : Authenticated(user));
  }

  Future<void> signIn(String email, String password) {
    return _run(() => _signInUseCase(email: email, password: password));
  }

  Future<void> signUp(String email, String password) {
    return _run(() => _signUpUseCase(email: email, password: password));
  }

  Future<void> signOut() => _signOutUseCase();

  Future<void> _run(Future<AppUser> Function() action) async {
    emit(const AuthLoading());
    try {
      await action();
    } on AuthFailure catch (e) {
      emit(AuthError(e.message));
    } catch (_) {
      emit(const AuthError('Something went wrong. Please try again.'));
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}

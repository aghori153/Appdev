import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthCubit extends MockCubit<AuthState> implements AuthCubit {}

/// A mock AuthCubit fixed in [state]. Its actions (signIn, signOut, ...) do
/// nothing, so tests can verify they were called.
MockAuthCubit mockAuthCubit(AuthState state) {
  final cubit = MockAuthCubit();
  whenListen(cubit, const Stream<AuthState>.empty(), initialState: state);
  when(
    () => cubit.signIn(
      email: any(named: 'email'),
      password: any(named: 'password'),
    ),
  ).thenAnswer((_) async {});
  when(() => cubit.signOut()).thenAnswer((_) async {});
  when(() => cubit.clearError()).thenReturn(null);
  return cubit;
}

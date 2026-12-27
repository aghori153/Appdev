import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/listings/presentation/cubit/favourites_cubit.dart';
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

class MockFavouritesCubit extends MockCubit<Set<String>>
    implements FavouritesCubit {}

/// A mock FavouritesCubit holding [ids]; start/stop/toggle do nothing.
MockFavouritesCubit mockFavouritesCubit([Set<String> ids = const {}]) {
  final cubit = MockFavouritesCubit();
  whenListen(cubit, const Stream<Set<String>>.empty(), initialState: ids);
  when(() => cubit.start(any())).thenReturn(null);
  when(() => cubit.stop()).thenReturn(null);
  when(() => cubit.toggle(any())).thenAnswer((_) async {});
  return cubit;
}

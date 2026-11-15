import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import 'core_providers.dart';

final authUidProvider = StreamProvider<String?>(
  (ref) => ref.watch(authRepositoryProvider).watchUid(),
);

final currentUserProvider = StreamProvider<AppUser?>((ref) {
  final uid = ref.watch(authUidProvider).valueOrNull;
  if (uid == null) return Stream.value(null);
  return ref.watch(authRepositoryProvider).watchProfile(uid);
});

class AuthController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> signIn(String email, String password) async {
    if (!EmailDomain.isAllowed(email)) {
      state = AsyncError(const InvalidEmailDomainError(), StackTrace.current);
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).signIn(email, password),
    );
  }

  Future<void> signUp(String name, String email, String password) async {
    if (!EmailDomain.isAllowed(email)) {
      state = AsyncError(const InvalidEmailDomainError(), StackTrace.current);
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).signUp(name, email, password),
    );
  }

  Future<void> signOut() => ref.read(authRepositoryProvider).signOut();
}

final authControllerProvider = AsyncNotifierProvider<AuthController, void>(
  AuthController.new,
);

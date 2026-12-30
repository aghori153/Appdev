import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:bidcar/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

/// Runs the real data source and repository against in-memory fakes of
/// Firebase Auth and Firestore.
void main() {
  late MockFirebaseAuth auth;
  late FakeFirebaseFirestore firestore;
  late AuthRepositoryImpl repository;

  setUp(() {
    auth = MockFirebaseAuth();
    firestore = FakeFirebaseFirestore();
    repository = AuthRepositoryImpl(
      AuthRemoteDataSource(auth: auth, firestore: firestore),
    );
  });

  group('signUp', () {
    test('creates the account and a users/{uid} profile as a member', () async {
      final result = await repository.signUp(
        name: 'Sara Ahmed',
        email: 'sara@example.com',
        password: 'secret123',
      );

      final user = result.getRight().toNullable()!;
      expect(user.name, 'Sara Ahmed');
      expect(user.role, UserRole.user);

      final doc = await firestore.collection('users').doc(user.uid).get();
      expect(doc.data()?['role'], 'user');
      expect(doc.data()?['email'], 'sara@example.com');
      expect(doc.data()?['createdAt'], isNotNull);
      expect(auth.currentUser?.displayName, 'Sara Ahmed');
    });

    test('maps email-already-in-use to a clear message', () async {
      whenCalling(Invocation.method(#createUserWithEmailAndPassword, null))
          .on(auth)
          .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));

      final result = await repository.signUp(
        name: 'Sara',
        email: 'sara@example.com',
        password: 'secret123',
      );

      expect(
        result,
        const Left<Failure, AppUser>(
          AuthFailure('An account with this email already exists.'),
        ),
      );
    });
  });

  group('signIn', () {
    test('returns the stored profile and role', () async {
      await firestore.collection('users').doc('u1').set({
        'name': 'Omar',
        'email': 'omar@bidcar.pk',
        'role': 'inspector',
      });
      auth.mockUser = MockUser(uid: 'u1', email: 'omar@bidcar.pk');

      final result = await repository.signIn(
        email: 'omar@bidcar.pk',
        password: 'secret123',
      );

      expect(
        result,
        const Right<Failure, AppUser>(
          AppUser(
            uid: 'u1',
            email: 'omar@bidcar.pk',
            name: 'Omar',
            role: UserRole.inspector,
          ),
        ),
      );
    });

    test('treats an old seller account as a member', () async {
      await firestore.collection('users').doc('old').set({
        'name': 'Sara',
        'email': 'sara@example.com',
        'role': 'seller',
      });
      auth.mockUser = MockUser(uid: 'old', email: 'sara@example.com');

      final result = await repository.signIn(
        email: 'sara@example.com',
        password: 'secret123',
      );

      expect(result.getRight().toNullable()?.role, UserRole.user);
    });

    test('gives one message for wrong password and unknown email', () async {
      whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
          .on(auth)
          .thenThrow(FirebaseAuthException(code: 'invalid-credential'));

      final result = await repository.signIn(
        email: 'ali@example.com',
        password: 'wrong',
      );

      expect(
        result,
        const Left<Failure, AppUser>(
          AuthFailure('Incorrect email or password.'),
        ),
      );
    });

    test('fails clearly when the profile document is missing', () async {
      auth.mockUser = MockUser(uid: 'ghost', email: 'ghost@example.com');

      final result = await repository.signIn(
        email: 'ghost@example.com',
        password: 'secret123',
      );

      expect(result.getLeft().toNullable(), isA<AuthFailure>());
    });
  });

  group('session', () {
    test('watchAuthState emits null, then the user after sign-up', () async {
      final states = repository.watchAuthState();

      final expectation = expectLater(
        states,
        emitsThrough(
          isA<AppUser>().having((u) => u.role, 'role', UserRole.user),
        ),
      );

      await repository.signUp(
        name: 'Ali Khan',
        email: 'ali@example.com',
        password: 'secret123',
      );
      // Sign in again so the stream reports the user with the profile
      // already written.
      await repository.signOut();
      await repository.signIn(email: 'ali@example.com', password: 'secret123');
      await expectation;
    });

    test('a suspension reaches the app while it is open', () async {
      await repository.signUp(
        name: 'Ali Khan',
        email: 'ali@example.com',
        password: 'secret123',
      );
      final uid = auth.currentUser!.uid;
      final users = <AppUser?>[];
      final sub = repository.watchAuthState().listen(users.add);
      await pumpEventQueue();
      expect(users.last?.suspended, isFalse);

      await firestore.collection('users').doc(uid).update({
        'suspended': true,
        'suspendedReason': 'Fake offers',
      });
      await pumpEventQueue();
      expect(users.last?.suspended, isTrue);
      expect(users.last?.suspendedReason, 'Fake offers');

      // After logging out, the old profile can't come through any more.
      await repository.signOut();
      await pumpEventQueue();
      await firestore.collection('users').doc(uid).update({'name': 'X'});
      await pumpEventQueue();
      expect(users.last, isNull);
      await sub.cancel();
    });

    test('signOut clears the current user', () async {
      await repository.signUp(
        name: 'Ali Khan',
        email: 'ali@example.com',
        password: 'secret123',
      );

      expect(await repository.signOut(), const Right<Failure, Unit>(unit));
      expect(
        await repository.currentUser(),
        const Right<Failure, AppUser?>(null),
      );
    });
  });

  group('changePassword', () {
    setUp(() async {
      auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'i1', email: 'bilal@bidcar.pk'),
      );
      await firestore.collection('users').doc('i1').set({
        'name': 'Bilal',
        'email': 'bilal@bidcar.pk',
        'role': 'inspector',
        'mustChangePassword': true,
      });
      repository = AuthRepositoryImpl(
        AuthRemoteDataSource(auth: auth, firestore: firestore),
      );
    });

    Future<bool> flag() async =>
        (await firestore.collection('users').doc('i1').get())
                .data()!['mustChangePassword']
            as bool;

    test('changes it, then clears the flag', () async {
      final result = await repository.changePassword(
        current: 'Temp1234pass',
        next: 'my-own-secret',
      );
      expect(result.isRight(), isTrue);
      expect(await flag(), isFalse);
    });

    test('a wrong temporary password changes nothing', () async {
      whenCalling(Invocation.method(#reauthenticateWithCredential, null))
          .on(auth.currentUser!)
          .thenThrow(FirebaseAuthException(code: 'wrong-password'));
      final result = await repository.changePassword(
        current: 'nope-nope',
        next: 'my-own-secret',
      );
      expect(
        result.getLeft().toNullable()?.message,
        'The temporary password is not right.',
      );
      expect(await flag(), isTrue);
    });
  });

  group('error mapping', () {
    test('network errors become NetworkFailure', () {
      expect(
        AuthRepositoryImpl.mapAuthError('network-request-failed'),
        isA<NetworkFailure>(),
      );
      expect(
        AuthRepositoryImpl.mapFirestoreError('unavailable'),
        isA<NetworkFailure>(),
      );
    });

    test('permission-denied becomes PermissionFailure', () {
      expect(
        AuthRepositoryImpl.mapFirestoreError('permission-denied'),
        isA<PermissionFailure>(),
      );
    });
  });
}

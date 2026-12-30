import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/listings/data/models/listing_model.dart';
import 'package:bidcar/features/management/data/datasources/management_remote_data_source.dart';
import 'package:bidcar/features/management/data/repositories/management_repository_impl.dart';
import 'package:bidcar/features/management/data/services/staff_login_creator.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';
import '../../helpers/test_listings.dart';

/// The real creator on a fake second connection.
class _FakeLogins extends StaffLoginCreator {
  _FakeLogins(this.auth);

  final FirebaseAuth auth;
  int closed = 0;

  @override
  Future<(FirebaseAuth, Future<void> Function())> connect() async =>
      (auth, () async => closed++);
}

void main() {
  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth second;
  late _FakeLogins logins;
  late ManagementRepositoryImpl repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    second = MockFirebaseAuth();
    logins = _FakeLogins(second);
    repository = ManagementRepositoryImpl(
      ManagementRemoteDataSource(firestore: firestore, logins: logins),
    );
  });

  Future<Map<String, dynamic>> read(String path) async =>
      (await firestore.doc(path).get()).data()!;

  Future<void> request(String id, String status, [String? inspector]) =>
      firestore.doc('inspectionRequests/$id').set({
        'status': status,
        'inspectorId': inspector,
        'inspectorName': inspector,
      });

  Future<bool> create() async => (await repository.createInspector(
    managerId: 'm',
    name: 'Bilal',
    email: 'bilal@bidcar.pk',
    password: 'Temp2345pass',
  )).isRight();

  group('createInspector', () {
    test('writes the profile, never the password, and disconnects', () async {
      expect(await create(), isTrue);
      final docs = (await firestore.collection('users').get()).docs;
      expect(docs, hasLength(1));
      final data = docs.single.data();
      expect(data['role'], 'inspector');
      expect(data['mustChangePassword'], isTrue);
      expect(data['createdBy'], 'm');
      expect(data.toString(), isNot(contains('Temp2345pass')));
      expect(second.currentUser, isNull);
      expect(logins.closed, 1);
    });

    test('says so when the email is taken, and still disconnects', () async {
      whenCalling(Invocation.method(#createUserWithEmailAndPassword, null))
          .on(second)
          .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
      final result = await repository.createInspector(
        managerId: 'm',
        name: 'Bilal',
        email: 'bilal@bidcar.pk',
        password: 'Temp2345pass',
      );
      expect(
        result.getLeft().toNullable()?.message,
        'An account with this email already exists.',
      );
      expect(logins.closed, 1);
    });

    test('a failed profile leaves no login behind', () async {
      final user = _MockUser();
      final credential = _MockCredential();
      final broken = _MockAuth();
      when(() => user.uid).thenReturn('x');
      when(user.delete).thenAnswer((_) async {});
      when(() => credential.user).thenReturn(user);
      when(
        () => broken.createUserWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => credential);
      logins = _FakeLogins(broken);
      await expectLater(
        logins.create(
          email: 'a@b.co',
          password: 'Temp2345pass',
          saveProfile: (_) => throw StateError('refused'),
        ),
        throwsStateError,
      );
      verify(user.delete).called(1);
      expect(logins.closed, 1);
    });
  });

  test('members include accounts from before roles were merged', () async {
    for (final (id, role) in [
      ('a', 'user'),
      ('b', 'seller'),
      ('c', 'inspector'),
      ('d', 'manager'),
    ]) {
      await firestore.doc('users/$id').set({'name': id, 'role': role});
    }
    Future<List<String>> ids(UserRole role) async =>
        (await repository.watchPeople(role).first)
            .getRight()
            .toNullable()!
            .map((AppUser u) => u.uid)
            .toList();
    expect(await ids(UserRole.user), ['a', 'b']);
    expect(await ids(UserRole.inspector), ['c']);
  });

  test('deactivating an inspector frees only their unfinished cars', () async {
    await firestore.doc('users/i1').set({'name': 'I', 'role': 'inspector'});
    await request('mine', 'inProgress', 'i1');
    await request('done', 'published', 'i1');
    await request('other', 'inProgress', 'i2');

    await repository.setSuspended(uid: 'i1', suspended: true);

    expect((await read('users/i1'))['suspended'], isTrue);
    final mine = await read('inspectionRequests/mine');
    expect(mine['inspectorId'], isNull);
    expect(mine['status'], 'pending');
    expect((await read('inspectionRequests/done'))['inspectorId'], 'i1');
    expect((await read('inspectionRequests/other'))['inspectorId'], 'i2');
  });

  test('restoring clears the reason', () async {
    await firestore.doc('users/u').set({
      'suspended': true,
      'suspendedReason': 'x',
    });
    await repository.setSuspended(uid: 'u', suspended: false);
    final u = await read('users/u');
    expect(u['suspended'], isFalse);
    expect(u['suspendedReason'], isNull);
  });

  group('assign', () {
    test('gives a car to an inspector, or back to the queue', () async {
      await request('r', 'pending');
      await repository.assign(requestId: 'r', inspector: TestUsers.inspector);
      expect(
        (await read('inspectionRequests/r'))['inspectorId'],
        TestUsers.inspector.uid,
      );
      await repository.assign(requestId: 'r');
      expect((await read('inspectionRequests/r'))['inspectorId'], isNull);
    });

    test('refuses a car that was just published', () async {
      await request('r', 'published', 'i1');
      final result = await repository.assign(requestId: 'r');
      expect(
        result.getLeft().toNullable()?.message,
        'This car is already published.',
      );
    });
  });

  group('takeDown', () {
    Future<void> put(Map<String, dynamic> extra) => firestore
        .doc('listings/l1')
        .set({...ListingModel.toMap(testListing()), ...extra});

    test('withdraws the car and tells the seller why', () async {
      await put({});
      await repository.takeDown(listingId: 'l1', reason: 'Wrong papers');
      final l = await read('listings/l1');
      expect(l['status'], 'withdrawn');
      expect(l['takenDownReason'], 'Wrong papers');
      final notes = await firestore
          .collection('users/seller-l1/activity')
          .get();
      expect(notes.docs.single.data()['type'], 'takenDown');
      expect(notes.docs.single.data()['body'], contains('Wrong papers'));
    });

    test('refuses a sold car', () async {
      await put({'status': 'sold'});
      final r = await repository.takeDown(listingId: 'l1', reason: 'x');
      expect(r.isLeft(), isTrue);
      expect((await read('listings/l1'))['status'], 'sold');
    });

    test('refuses a car held for a buyer', () async {
      await put({'reservedFor': 'b', 'reservedUntil': DateTime(2099)});
      final r = await repository.takeDown(listingId: 'l1', reason: 'x');
      expect(r.getLeft().toNullable()?.message, contains('24 hours'));
    });
  });
}

class _MockAuth extends Mock implements FirebaseAuth {}

class _MockCredential extends Mock implements UserCredential {}

class _MockUser extends Mock implements User {}

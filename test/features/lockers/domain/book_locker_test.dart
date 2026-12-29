import 'package:flutter_test/flutter_test.dart';
import 'package:locker_booking/features/lockers/domain/failures/locker_failure.dart';
import 'package:locker_booking/features/lockers/domain/usecases/book_locker.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/test_lockers.dart';

void main() {
  late MockLockerRepository repository;
  late BookLocker bookLocker;

  setUp(() {
    repository = MockLockerRepository();
    bookLocker = BookLocker(repository);
  });

  test('books an available locker', () async {
    when(() => repository.bookLocker(lockerId: '1', userId: 'bob'))
        .thenAnswer((_) async {});

    await bookLocker(
      locker: availableLocker,
      allLockers: [availableLocker, takenLocker],
      userId: 'bob',
    );

    verify(() => repository.bookLocker(lockerId: '1', userId: 'bob')).called(1);
  });

  test('rejects a locker that is already taken', () async {
    await expectLater(
      bookLocker(
        locker: takenLocker,
        allLockers: [availableLocker, takenLocker],
        userId: 'bob',
      ),
      throwsA(isA<LockerTaken>()),
    );
    verifyZeroInteractions(repository);
  });

  test('rejects a student who already holds a locker', () async {
    await expectLater(
      bookLocker(
        locker: availableLocker,
        allLockers: [availableLocker, myLocker],
        userId: 'bob',
      ),
      throwsA(isA<AlreadyHolding>()),
    );
    verifyZeroInteractions(repository);
  });

  test('rejects when another student books it first', () async {
    when(() => repository.bookLocker(lockerId: '1', userId: 'bob'))
        .thenAnswer((_) async => throw const LockerTaken());

    await expectLater(
      bookLocker(
        locker: availableLocker,
        allLockers: [availableLocker],
        userId: 'bob',
      ),
      throwsA(isA<LockerTaken>()),
    );
  });
}
